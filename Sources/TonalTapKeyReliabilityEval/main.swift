import AVFoundation
import Foundation
import TonalTapAnalysis
import TonalTapCore

private struct ReliabilityManifest: Decodable {
    let schemaVersion: Int
    let dataset: String
    let datasetURL: String
    let selection: String
    let evaluationSplit: String
    let fixtureCount: Int
    let fixtures: [Fixture]
}

private struct Fixture: Decodable {
    let id: String
    let file: String
    let expectedPitchClass: Int
    let expectedMode: MusicalMode
    let split: String
    let windows: [Double]
}

private struct CandidateReport: Codable {
    let key: String
    let pitchClass: Int
    let mode: MusicalMode
    let probability: Double
}

private struct PredictionReport: Codable {
    let predicted: String?
    let relationship: String
    let exact: Bool
    let top2Exact: Bool
    let mirexScore: Double
    let confidence: Double
    let margin: Double
    let candidates: [CandidateReport]
}

private struct WindowReport: Codable {
    let startSeconds: Double
    let durationSeconds: Double
    let prediction: PredictionReport
}

private struct SkippedWindowReport: Codable {
    let startSeconds: Double
    let requestedDurationSeconds: Double
    let reason: String
}

private struct TrackStrategies: Codable {
    let lastWindow: PredictionReport
    let majorityVote: PredictionReport
    let arithmeticMeanPosterior: PredictionReport
    let geometricMeanPosterior: PredictionReport
    let runtimeEvidenceTracker: RuntimeTrackerReport
}

private struct RuntimeTrackerReport: Codable {
    let phase: KeyTrackingPhase
    let observationCount: Int
    let prediction: PredictionReport
}

private struct TrackReport: Codable {
    let id: String
    let file: String
    let expected: String
    let split: String
    let windows: [WindowReport]
    let skippedWindows: [SkippedWindowReport]
    let strategies: TrackStrategies
}

private struct ConfidentWrongRate: Codable {
    let threshold: Double
    let confidentCount: Int
    let wrongCount: Int
    let rateAmongAllCases: Double
    let rateAmongConfidentCases: Double?
}

private struct ConfidenceDiagnostics: Codable {
    let meanConfidenceCorrect: Double?
    let meanConfidenceWrong: Double?
    let meanMarginCorrect: Double?
    let meanMarginWrong: Double?
    let confidentWrongRates: [ConfidentWrongRate]
}

private struct StrategySummary: Codable {
    let strategy: String
    let unit: String
    let caseCount: Int
    let exactCount: Int
    let exactAccuracy: Double
    let top2ExactCount: Int
    let top2ExactAccuracy: Double
    let mirexScore: Double
    let confidence: ConfidenceDiagnostics
}

private struct RuntimePolicySummary: Codable {
    let trackCount: Int
    let phaseCounts: [String: Int]
    let stableCoverage: Double
    let stableExactAccuracy: Double?
}

private struct ReliabilityReport: Codable {
    let schemaVersion: Int
    let generatedAt: String
    let analyzer: String
    let dataset: String
    let datasetURL: String
    let selection: String
    let evaluationSplit: String
    let fixtureCount: Int
    let requestedWindowCount: Int
    let evaluatedWindowCount: Int
    let skippedWindowCount: Int
    let summaries: [StrategySummary]
    let runtimePolicy: RuntimePolicySummary
    let runtimePolicyBySplit: [String: RuntimePolicySummary]
    let tracks: [TrackReport]
}

private struct Options {
    var manifest = "Tests/KeyReliability/giantsteps-balanced.json"
    var fixtureDirectory = ".fixtures/key-reliability"
    var report = "artifacts/key-reliability/report.json"
}

private enum EvaluationError: Error, CustomStringConvertible {
    case message(String)

    var description: String {
        switch self {
        case let .message(message): message
        }
    }
}

private struct Prediction {
    let candidates: [KeyProbability]

    var confidence: Double { candidates.first?.probability ?? 0 }

    var margin: Double {
        guard candidates.count >= 2 else { return candidates.first?.probability ?? 0 }
        return candidates[0].probability - candidates[1].probability
    }
}

private struct EvaluatedPrediction {
    let prediction: Prediction
    let report: PredictionReport
}

private func parseOptions() throws -> Options {
    var options = Options()
    var index = 1
    while index < CommandLine.arguments.count {
        let argument = CommandLine.arguments[index]
        guard index + 1 < CommandLine.arguments.count else {
            throw EvaluationError.message("missing value for \(argument)")
        }
        let value = CommandLine.arguments[index + 1]
        switch argument {
        case "--manifest": options.manifest = value
        case "--fixtures": options.fixtureDirectory = value
        case "--report": options.report = value
        default: throw EvaluationError.message("unknown argument \(argument)")
        }
        index += 2
    }
    return options
}

private func repositoryRoot() -> URL {
    URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
}

private func musicalKey(for fixture: Fixture) throws -> MusicalKey {
    guard let pitchClass = PitchClass(rawValue: fixture.expectedPitchClass) else {
        throw EvaluationError.message("invalid pitch class for \(fixture.id): \(fixture.expectedPitchClass)")
    }
    return MusicalKey(pitchClass: pitchClass, mode: fixture.expectedMode)
}

private func decodeWindow(fileURL: URL, startSeconds: Double, durationSeconds: Double) throws -> AudioWindow {
    let file = try AVAudioFile(forReading: fileURL)
    let format = file.processingFormat
    let startFrame = AVAudioFramePosition((startSeconds * format.sampleRate).rounded())
    guard startFrame >= 0, startFrame < file.length else {
        throw EvaluationError.message("window at \(startSeconds)s starts outside \(fileURL.lastPathComponent)")
    }
    file.framePosition = startFrame
    let requestedFrames = AVAudioFrameCount((durationSeconds * format.sampleRate).rounded())
    let availableFrames = file.length - startFrame
    let minimumUsableFrames = AVAudioFramePosition((14.95 * format.sampleRate).rounded())
    guard availableFrames >= minimumUsableFrames else {
        let availableDuration = Double(max(0, availableFrames)) / format.sampleRate
        throw EvaluationError.message(
            "only \(String(format: "%.2f", availableDuration))s available at \(startSeconds)s"
        )
    }
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: requestedFrames) else {
        throw EvaluationError.message("could not allocate a decode buffer for \(fileURL.lastPathComponent)")
    }
    try file.read(into: buffer, frameCount: requestedFrames)
    guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else {
        throw EvaluationError.message("could not decode \(fileURL.lastPathComponent) at \(startSeconds)s")
    }
    let channelCount = Int(format.channelCount)
    let samples = (0..<Int(buffer.frameLength)).map { frame in
        (0..<channelCount).reduce(Float.zero) { sum, channel in
            sum + channels[channel][frame]
        } / Float(channelCount)
    }
    return AudioWindow(samples: samples, sampleRate: format.sampleRate)
}

private func keyOrder(_ key: MusicalKey) -> Int {
    key.pitchClass.rawValue * 2 + (key.mode == .major ? 0 : 1)
}

private func rankedPrediction(
    scores: [MusicalKey: Double],
    tieBreakScores: [MusicalKey: Double] = [:]
) -> Prediction {
    let total = scores.values.reduce(0, +)
    let normalized = scores.map { key, score in
        KeyProbability(key: key, probability: total > 0 ? score / total : 0)
    }
    let ranked = normalized.sorted { lhs, rhs in
        if abs(lhs.probability - rhs.probability) > 1e-12 {
            return lhs.probability > rhs.probability
        }
        let lhsTieBreak = tieBreakScores[lhs.key] ?? 0
        let rhsTieBreak = tieBreakScores[rhs.key] ?? 0
        if abs(lhsTieBreak - rhsTieBreak) > 1e-12 {
            return lhsTieBreak > rhsTieBreak
        }
        return keyOrder(lhs.key) < keyOrder(rhs.key)
    }
    return Prediction(candidates: ranked)
}

private func evidencePrediction(_ evidence: KeyEvidence) -> Prediction {
    Prediction(candidates: evidence.candidates)
}

private func arithmeticMeanPrediction(_ windows: [Prediction]) -> Prediction {
    var scores: [MusicalKey: Double] = [:]
    for window in windows {
        for candidate in window.candidates {
            scores[candidate.key, default: 0] += candidate.probability
        }
    }
    guard !windows.isEmpty else { return Prediction(candidates: []) }
    return rankedPrediction(scores: scores.mapValues { $0 / Double(windows.count) })
}

private func majorityVotePrediction(_ windows: [Prediction], tieBreak: Prediction) -> Prediction {
    var votes: [MusicalKey: Double] = [:]
    for window in windows {
        if let winner = window.candidates.first {
            votes[winner.key, default: 0] += 1
        }
    }
    let tieBreakScores = Dictionary(uniqueKeysWithValues: tieBreak.candidates.map { ($0.key, $0.probability) })
    return rankedPrediction(scores: votes, tieBreakScores: tieBreakScores)
}

private func geometricMeanPrediction(_ windows: [Prediction]) -> Prediction {
    guard !windows.isEmpty else { return Prediction(candidates: []) }
    let epsilon = 1e-12
    var logScores: [MusicalKey: Double] = [:]
    for window in windows {
        for candidate in window.candidates {
            logScores[candidate.key, default: 0] += log(max(epsilon, candidate.probability))
        }
    }
    let means = logScores.mapValues { $0 / Double(windows.count) }
    let maximum = means.values.max() ?? 0
    return rankedPrediction(scores: means.mapValues { exp($0 - maximum) })
}

private func trackerPrediction(_ tracked: TrackedKey) -> Prediction {
    Prediction(candidates: [tracked.primary] + (tracked.alternative.map { [$0] } ?? []))
}

private func relationship(expected: MusicalKey, predicted: MusicalKey?) -> (name: String, score: Double) {
    guard let predicted else { return ("none", 0) }
    if predicted == expected { return ("exact", 1) }
    let interval = (predicted.pitchClass.rawValue - expected.pitchClass.rawValue + 12) % 12
    if predicted.mode == expected.mode, interval == 5 || interval == 7 { return ("fifth", 0.5) }
    let isRelative = expected.mode == .major
        ? predicted.mode == .minor && interval == 9
        : predicted.mode == .major && interval == 3
    if isRelative { return ("relative", 0.3) }
    if predicted.pitchClass == expected.pitchClass, predicted.mode != expected.mode {
        return ("parallel", 0.2)
    }
    return ("other", 0)
}

private func evaluate(_ prediction: Prediction, expected: MusicalKey) -> EvaluatedPrediction {
    let predicted = prediction.candidates.first?.key
    let result = relationship(expected: expected, predicted: predicted)
    let top2Exact = prediction.candidates.prefix(2).contains { $0.key == expected }
    let candidates = prediction.candidates.map {
        CandidateReport(
            key: $0.key.standardName,
            pitchClass: $0.key.pitchClass.rawValue,
            mode: $0.key.mode,
            probability: $0.probability
        )
    }
    return EvaluatedPrediction(
        prediction: prediction,
        report: PredictionReport(
            predicted: predicted?.standardName,
            relationship: result.name,
            exact: result.name == "exact",
            top2Exact: top2Exact,
            mirexScore: result.score,
            confidence: prediction.confidence,
            margin: prediction.margin,
            candidates: candidates
        )
    )
}

private func mean(_ values: [Double]) -> Double? {
    guard !values.isEmpty else { return nil }
    return values.reduce(0, +) / Double(values.count)
}

private func summarize(strategy: String, unit: String, predictions: [PredictionReport]) -> StrategySummary {
    let correct = predictions.filter(\.exact)
    let wrong = predictions.filter { !$0.exact }
    let count = predictions.count
    let exactCount = correct.count
    let top2Count = predictions.filter(\.top2Exact).count
    let thresholds = [0.5, 0.6, 0.7]
    let confidentWrongRates = thresholds.map { threshold in
        let confident = predictions.filter { $0.confidence >= threshold }
        let confidentWrong = confident.filter { !$0.exact }
        return ConfidentWrongRate(
            threshold: threshold,
            confidentCount: confident.count,
            wrongCount: confidentWrong.count,
            rateAmongAllCases: count > 0 ? Double(confidentWrong.count) / Double(count) : 0,
            rateAmongConfidentCases: confident.isEmpty
                ? nil
                : Double(confidentWrong.count) / Double(confident.count)
        )
    }
    return StrategySummary(
        strategy: strategy,
        unit: unit,
        caseCount: count,
        exactCount: exactCount,
        exactAccuracy: count > 0 ? Double(exactCount) / Double(count) : 0,
        top2ExactCount: top2Count,
        top2ExactAccuracy: count > 0 ? Double(top2Count) / Double(count) : 0,
        mirexScore: count > 0 ? predictions.map(\.mirexScore).reduce(0, +) / Double(count) : 0,
        confidence: ConfidenceDiagnostics(
            meanConfidenceCorrect: mean(correct.map(\.confidence)),
            meanConfidenceWrong: mean(wrong.map(\.confidence)),
            meanMarginCorrect: mean(correct.map(\.margin)),
            meanMarginWrong: mean(wrong.map(\.margin)),
            confidentWrongRates: confidentWrongRates
        )
    )
}

private func percentage(_ value: Double) -> String {
    String(format: "%.1f%%", value * 100)
}

private func printSummary(_ summary: StrategySummary) {
    let wrongAtThresholds = summary.confidence.confidentWrongRates.map {
        "\(String(format: "%.1f", $0.threshold))=\(percentage($0.rateAmongAllCases))"
    }.joined(separator: ",")
    print(
        "\(summary.strategy): n=\(summary.caseCount) "
            + "top1=\(percentage(summary.exactAccuracy)) "
            + "top2=\(percentage(summary.top2ExactAccuracy)) "
            + "MIREX=\(String(format: "%.3f", summary.mirexScore)) "
            + "confident-wrong[\(wrongAtThresholds)]"
    )
}

private func summarizeRuntime(_ reports: [RuntimeTrackerReport]) -> RuntimePolicySummary {
    let stable = reports.filter { $0.phase == .stable }
    let stableCorrect = stable.filter { $0.prediction.exact }
    return RuntimePolicySummary(
        trackCount: reports.count,
        phaseCounts: Dictionary(grouping: reports, by: { $0.phase.rawValue }).mapValues(\.count),
        stableCoverage: reports.isEmpty ? 0 : Double(stable.count) / Double(reports.count),
        stableExactAccuracy: stable.isEmpty ? nil : Double(stableCorrect.count) / Double(stable.count)
    )
}

@main
private struct TonalTapKeyReliabilityEvaluation {
    static func main() async {
        do {
            let root = repositoryRoot()
            let options = try parseOptions()
            let manifestURL = root.appendingPathComponent(options.manifest)
            let fixtureDirectory = root.appendingPathComponent(options.fixtureDirectory, isDirectory: true)
            let reportURL = root.appendingPathComponent(options.report)
            let manifest = try JSONDecoder().decode(
                ReliabilityManifest.self,
                from: Data(contentsOf: manifestURL)
            )
            guard manifest.fixtureCount == manifest.fixtures.count else {
                throw EvaluationError.message(
                    "manifest fixtureCount is \(manifest.fixtureCount), but it contains \(manifest.fixtures.count) fixtures"
                )
            }

            let missing = manifest.fixtures.filter {
                !FileManager.default.fileExists(atPath: fixtureDirectory.appendingPathComponent($0.file).path)
            }
            guard missing.isEmpty else {
                throw EvaluationError.message(
                    "missing \(missing.count) reliability fixtures; run scripts/fetch-key-reliability-fixtures.py"
                )
            }

            let modelURL = root.appendingPathComponent("Resources/Models/SKey15s.mlpackage", isDirectory: true)
            let detector = SKeyDetector(modelPackageURL: modelURL)
            var tracks: [TrackReport] = []
            var allWindows: [PredictionReport] = []
            var lastWindows: [PredictionReport] = []
            var majorities: [PredictionReport] = []
            var arithmeticMeans: [PredictionReport] = []
            var geometricMeans: [PredictionReport] = []
            var runtimeReports: [RuntimeTrackerReport] = []
            var runtimeReportsBySplit: [String: [RuntimeTrackerReport]] = [:]
            var skippedWindowCount = 0

            for (trackIndex, fixture) in manifest.fixtures.enumerated() {
                let expected = try musicalKey(for: fixture)
                guard fixture.split == "development" || fixture.split == "holdout" else {
                    throw EvaluationError.message("invalid split for \(fixture.id): \(fixture.split)")
                }
                let fileURL = fixtureDirectory.appendingPathComponent(fixture.file)
                var windowPredictions: [Prediction] = []
                var windowReports: [WindowReport] = []
                var skippedWindows: [SkippedWindowReport] = []
                var runtimeTracker = KeyEvidenceAccumulator()
                var lastTrackedKey: TrackedKey?
                for startSeconds in fixture.windows {
                    let audio: AudioWindow
                    do {
                        audio = try decodeWindow(
                            fileURL: fileURL,
                            startSeconds: startSeconds,
                            durationSeconds: SKeyDetector.windowDuration
                        )
                    } catch {
                        skippedWindowCount += 1
                        skippedWindows.append(SkippedWindowReport(
                            startSeconds: startSeconds,
                            requestedDurationSeconds: SKeyDetector.windowDuration,
                            reason: String(describing: error)
                        ))
                        continue
                    }
                    guard let evidence = try await detector.evidence(audio) else {
                        throw EvaluationError.message(
                            "detector returned no evidence for \(fixture.id) at \(startSeconds)s"
                        )
                    }
                    let evaluated = evaluate(evidencePrediction(evidence), expected: expected)
                    lastTrackedKey = runtimeTracker.ingest(evidence)
                    windowPredictions.append(evaluated.prediction)
                    allWindows.append(evaluated.report)
                    windowReports.append(WindowReport(
                        startSeconds: startSeconds,
                        durationSeconds: audio.duration,
                        prediction: evaluated.report
                    ))
                }

                guard let lastPrediction = windowPredictions.last else {
                    throw EvaluationError.message("fixture \(fixture.id) has no windows")
                }
                guard let trackedKey = lastTrackedKey else {
                    throw EvaluationError.message("runtime tracker returned no key for \(fixture.id)")
                }
                let arithmeticPrediction = arithmeticMeanPrediction(windowPredictions)
                let evaluatedLast = evaluate(lastPrediction, expected: expected).report
                let evaluatedMajority = evaluate(
                    majorityVotePrediction(windowPredictions, tieBreak: arithmeticPrediction),
                    expected: expected
                ).report
                let evaluatedArithmetic = evaluate(arithmeticPrediction, expected: expected).report
                let evaluatedGeometric = evaluate(
                    geometricMeanPrediction(windowPredictions),
                    expected: expected
                ).report
                let runtimeReport = RuntimeTrackerReport(
                    phase: trackedKey.phase,
                    observationCount: trackedKey.observationCount,
                    prediction: evaluate(trackerPrediction(trackedKey), expected: expected).report
                )
                lastWindows.append(evaluatedLast)
                majorities.append(evaluatedMajority)
                arithmeticMeans.append(evaluatedArithmetic)
                geometricMeans.append(evaluatedGeometric)
                runtimeReports.append(runtimeReport)
                runtimeReportsBySplit[fixture.split, default: []].append(runtimeReport)
                tracks.append(TrackReport(
                    id: fixture.id,
                    file: fixture.file,
                    expected: expected.standardName,
                    split: fixture.split,
                    windows: windowReports,
                    skippedWindows: skippedWindows,
                    strategies: TrackStrategies(
                        lastWindow: evaluatedLast,
                        majorityVote: evaluatedMajority,
                        arithmeticMeanPosterior: evaluatedArithmetic,
                        geometricMeanPosterior: evaluatedGeometric,
                        runtimeEvidenceTracker: runtimeReport
                    )
                ))
                if (trackIndex + 1).isMultiple(of: 10) || trackIndex + 1 == manifest.fixtures.count {
                    fputs("Evaluated \(trackIndex + 1)/\(manifest.fixtures.count) tracks\n", stderr)
                }
            }

            let summaries = [
                summarize(strategy: "per-window-top1", unit: "window", predictions: allWindows),
                summarize(strategy: "last-window", unit: "track", predictions: lastWindows),
                summarize(strategy: "majority-window-top1", unit: "track", predictions: majorities),
                summarize(strategy: "arithmetic-mean-posterior", unit: "track", predictions: arithmeticMeans),
                summarize(strategy: "geometric-mean-posterior", unit: "track", predictions: geometricMeans),
                summarize(
                    strategy: "runtime-evidence-tracker",
                    unit: "track",
                    predictions: runtimeReports.map(\.prediction)
                ),
            ]
            let runtimePolicy = summarizeRuntime(runtimeReports)
            let splitPolicies = runtimeReportsBySplit.mapValues(summarizeRuntime)
            let report = ReliabilityReport(
                schemaVersion: 1,
                generatedAt: ISO8601DateFormatter().string(from: Date()),
                analyzer: "SKeyDetector/CoreML full-posterior evidence",
                dataset: manifest.dataset,
                datasetURL: manifest.datasetURL,
                selection: manifest.selection,
                evaluationSplit: manifest.evaluationSplit,
                fixtureCount: manifest.fixtureCount,
                requestedWindowCount: manifest.fixtures.reduce(0) { $0 + $1.windows.count },
                evaluatedWindowCount: allWindows.count,
                skippedWindowCount: skippedWindowCount,
                summaries: summaries,
                runtimePolicy: runtimePolicy,
                runtimePolicyBySplit: splitPolicies,
                tracks: tracks
            )
            try FileManager.default.createDirectory(
                at: reportURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(report).write(to: reportURL, options: .atomic)

            print(
                "Key reliability: \(manifest.fixtureCount) tracks, \(allWindows.count) full windows"
                    + " (\(skippedWindowCount) incomplete windows skipped)"
            )
            summaries.forEach(printSummary)
            let stableAccuracy = runtimePolicy.stableExactAccuracy.map(percentage) ?? "n/a"
            print(
                "runtime-policy: stable-coverage=\(percentage(runtimePolicy.stableCoverage)) "
                    + "stable-accuracy=\(stableAccuracy) "
                    + "phases=\(runtimePolicy.phaseCounts)"
            )
            for split in splitPolicies.keys.sorted() {
                guard let policy = splitPolicies[split] else { continue }
                let accuracy = policy.stableExactAccuracy.map(percentage) ?? "n/a"
                print(
                    "runtime-policy-\(split): stable-coverage=\(percentage(policy.stableCoverage)) "
                        + "stable-accuracy=\(accuracy) phases=\(policy.phaseCounts)"
                )
            }
            print("Report: \(reportURL.path)")
        } catch {
            fputs("Key reliability evaluation failed: \(error)\n", stderr)
            exit(EXIT_FAILURE)
        }
    }
}
