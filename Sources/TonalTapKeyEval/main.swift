import AVFoundation
import Foundation
import TonalTapAnalysis
import TonalTapCore

struct ExpectedKey: Codable, Equatable {
    let pitchClass: PitchClass
    let mode: MusicalMode

    var name: String { "\(pitchClass.displayName) \(mode.rawValue)" }
}

struct EvaluationCase {
    let id: String
    let source: String
    let expected: ExpectedKey
    let audio: AudioWindow
}

struct CaseResult: Codable {
    let id: String
    let source: String
    let expected: String
    let predicted: String?
    let confidence: Double?
    let relationship: String
    let mirexScore: Double
    let exact: Bool
}

struct EvaluationReport: Codable {
    let schemaVersion: Int
    let generatedAt: String
    let analyzer: String
    let caseCount: Int
    let exactAccuracy: Double
    let mirexScore: Double
    let sourceSummaries: [SourceSummary]
    let thresholds: Thresholds
    let passed: Bool
    let results: [CaseResult]
}

struct SourceSummary: Codable {
    let source: String
    let caseCount: Int
    let exactAccuracy: Double
    let mirexScore: Double
}

struct Thresholds: Codable {
    let exactAccuracy: Double
    let mirexScore: Double
    let generatedExactAccuracy: Double
    let officialSongExactAccuracy: Double
}

struct Manifest: Decodable {
    let fixtures: [Fixture]
}

struct Fixture: Decodable {
    let id: String
    let file: String
    let expectedPitchClass: Int
    let expectedMode: MusicalMode
    let windows: [FixtureWindow]
}

struct FixtureWindow: Decodable {
    let startSeconds: Double
    let durationSeconds: Double
}

enum EvaluationError: Error, CustomStringConvertible {
    case message(String)

    var description: String {
        switch self { case let .message(value): value }
    }
}

func relationship(expected: ExpectedKey, predicted: KeyEstimate?) -> (String, Double) {
    guard let predicted else { return ("none", 0) }
    if predicted.pitchClass == expected.pitchClass, predicted.mode == expected.mode { return ("exact", 1) }
    let interval = (predicted.pitchClass.rawValue - expected.pitchClass.rawValue + 12) % 12
    if predicted.mode == expected.mode, interval == 5 || interval == 7 { return ("fifth", 0.5) }
    let isRelative = expected.mode == .major
        ? predicted.mode == .minor && interval == 9
        : predicted.mode == .major && interval == 3
    if isRelative { return ("relative", 0.3) }
    if predicted.pitchClass == expected.pitchClass, predicted.mode != expected.mode { return ("parallel", 0.2) }
    return ("other", 0)
}

func midiFrequency(_ note: Int, detuneCents: Double = 0) -> Double {
    440 * pow(2, (Double(note - 69) + detuneCents / 100) / 12)
}

func generatedFixture(root: PitchClass, mode: MusicalMode, variant: Int) -> AudioWindow {
    let sampleRate = 22_050.0
    let seconds = 15.0
    let count = Int(sampleRate * seconds)
    let scale = mode == .major ? [0, 2, 4, 5, 7, 9, 11] : [0, 2, 3, 5, 7, 8, 10]
    let progression = mode == .major ? [0, 3, 4, 0, 5] : [0, 3, 4, 0, 6]
    let chordThird = mode == .major ? 4 : 3
    let rootMidi = 48 + root.rawValue
    var samples = Array(repeating: Float.zero, count: count)

    for index in 0..<count {
        let time = Double(index) / sampleRate
        let segment = min(progression.count - 1, Int(time / 3))
        let degree = progression[segment]
        let chordRoot = rootMidi + scale[degree]
        let localThird = degree == 4 && mode == .minor ? 4 : chordThird
        let notes = [chordRoot, chordRoot + localThird, chordRoot + 7]
        var value = 0.0
        for (noteIndex, note) in notes.enumerated() {
            let cents = variant == 2 ? Double(noteIndex - 1) * 18 : 0
            let amplitude: Double
            if variant == 1 {
                amplitude = noteIndex == 1 ? 0.9 : (noteIndex == 0 ? 0.22 : 0.35)
            } else {
                amplitude = [0.58, 0.42, 0.34][noteIndex]
            }
            let frequency = midiFrequency(note + 12, detuneCents: cents)
            value += amplitude * sin(2 * .pi * frequency * time)
            value += amplitude * 0.22 * sin(2 * .pi * frequency * 2 * time)
        }
        let bassNote = variant == 1 ? chordRoot + localThird - 12 : chordRoot - 12
        let bassLevel = variant == 1 ? 1.0 : 0.5
        value += bassLevel * sin(2 * .pi * midiFrequency(bassNote) * time)

        let beatPhase = time.truncatingRemainder(dividingBy: 0.5)
        if beatPhase < 0.025 {
            value += 0.12 * sin(2 * .pi * 1_400 * beatPhase) * exp(-beatPhase * 90)
        }
        let fade = min(1, time / 0.08, (seconds - time) / 0.08)
        let level = variant == 2 && segment == 4 ? 0.42 : 0.24
        samples[index] = Float(tanh(value * level) * fade)
    }
    return AudioWindow(samples: samples, sampleRate: sampleRate)
}

func generatedCases() -> [EvaluationCase] {
    PitchClass.allCases.flatMap { root in
        [MusicalMode.major, .minor].flatMap { mode in
            (0..<3).map { variant in
                EvaluationCase(
                    id: "generated-\(root.rawValue)-\(mode.rawValue)-v\(variant)",
                    source: "generated",
                    expected: ExpectedKey(pitchClass: root, mode: mode),
                    audio: generatedFixture(root: root, mode: mode, variant: variant)
                )
            }
        }
    }
}

func decodeFixture(path: URL, window: FixtureWindow) throws -> AudioWindow {
    let file = try AVAudioFile(forReading: path)
    let format = file.processingFormat
    file.framePosition = AVAudioFramePosition(window.startSeconds * format.sampleRate)
    let requested = AVAudioFrameCount(window.durationSeconds * format.sampleRate)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: requested) else {
        throw EvaluationError.message("could not allocate audio buffer for \(path.lastPathComponent)")
    }
    try file.read(into: buffer, frameCount: requested)
    guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else {
        throw EvaluationError.message("could not decode \(path.lastPathComponent)")
    }
    let channelCount = Int(format.channelCount)
    let samples = (0..<Int(buffer.frameLength)).map { frame in
        (0..<channelCount).reduce(Float.zero) { $0 + channels[$1][frame] } / Float(channelCount)
    }
    return AudioWindow(samples: samples, sampleRate: format.sampleRate)
}

func realCases(root: URL) throws -> [EvaluationCase] {
    let manifestURL = root.appendingPathComponent("Tests/KeyEvaluation/fixtures.json")
    let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: manifestURL))
    let fixtureRoot = root.appendingPathComponent(".fixtures/key-evaluation")
    return try manifest.fixtures.flatMap { fixture in
        guard let pitchClass = PitchClass(rawValue: fixture.expectedPitchClass) else {
            throw EvaluationError.message("invalid pitch class in fixture \(fixture.id)")
        }
        let file = fixtureRoot.appendingPathComponent(fixture.file)
        guard FileManager.default.fileExists(atPath: file.path) else {
            throw EvaluationError.message("missing fixture \(file.path); run scripts/fetch-key-fixtures.py")
        }
        return try fixture.windows.enumerated().map { index, window in
            EvaluationCase(
                id: "\(fixture.id)-w\(index)",
                source: fixture.id.hasPrefix("skey-") ? "pinned-official-song" : "pinned-cc0-loop",
                expected: ExpectedKey(pitchClass: pitchClass, mode: fixture.expectedMode),
                audio: try decodeFixture(path: file, window: window)
            )
        }
    }
}

func repositoryRoot() -> URL {
    URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
}

@main
struct TonalTapKeyEvaluation {
    static func main() async {
        do {
            let root = repositoryRoot()
            let noGate = CommandLine.arguments.contains("--no-gate")
            let reportPath = CommandLine.arguments.drop(while: { $0 != "--report" }).dropFirst().first
                ?? "artifacts/key-evaluation/report.json"
            let thresholds = Thresholds(
                exactAccuracy: 0.95,
                mirexScore: 0.97,
                generatedExactAccuracy: 1,
                officialSongExactAccuracy: 1
            )
            let modelURL = root.appendingPathComponent("Resources/Models/SKey15s.mlpackage", isDirectory: true)
            let analyzer = SKeyDetector(modelPackageURL: modelURL)
            let cases = generatedCases() + (try realCases(root: root))
            var results: [CaseResult] = []
            results.reserveCapacity(cases.count)
            for item in cases {
                let estimate = try await analyzer.detect(item.audio)
                let relation = relationship(expected: item.expected, predicted: estimate)
                results.append(CaseResult(
                    id: item.id,
                    source: item.source,
                    expected: item.expected.name,
                    predicted: estimate?.standardName,
                    confidence: estimate?.confidence,
                    relationship: relation.0,
                    mirexScore: relation.1,
                    exact: relation.0 == "exact"
                ))
            }
            let exact = Double(results.filter(\.exact).count) / Double(results.count)
            let mirex = results.map(\.mirexScore).reduce(0, +) / Double(results.count)
            let groupedResults: [String: [CaseResult]] = Dictionary(grouping: results, by: { $0.source })
            var sourceSummaries: [SourceSummary] = []
            for (source, sourceResults) in groupedResults {
                let caseCount = Double(sourceResults.count)
                let sourceExact = Double(sourceResults.filter { $0.exact }.count) / caseCount
                let sourceMirex = sourceResults.reduce(0.0) { $0 + $1.mirexScore } / caseCount
                sourceSummaries.append(SourceSummary(
                    source: source,
                    caseCount: sourceResults.count,
                    exactAccuracy: sourceExact,
                    mirexScore: sourceMirex
                ))
            }
            sourceSummaries.sort { $0.source < $1.source }
            let generatedAccuracy = sourceSummaries.first { $0.source == "generated" }?.exactAccuracy ?? 0
            let officialSongAccuracy = sourceSummaries.first { $0.source == "pinned-official-song" }?.exactAccuracy ?? 0
            let passed = exact >= thresholds.exactAccuracy
                && mirex >= thresholds.mirexScore
                && generatedAccuracy >= thresholds.generatedExactAccuracy
                && officialSongAccuracy >= thresholds.officialSongExactAccuracy
            let formatter = ISO8601DateFormatter()
            let report = EvaluationReport(
                schemaVersion: 2,
                generatedAt: formatter.string(from: Date()),
                analyzer: "SKeyDetector/CoreML",
                caseCount: results.count,
                exactAccuracy: exact,
                mirexScore: mirex,
                sourceSummaries: sourceSummaries,
                thresholds: thresholds,
                passed: passed,
                results: results
            )
            let failed = results.filter { !$0.exact }
            print("Key evaluation: \(results.count) cases, exact \(String(format: "%.1f", exact * 100))%, MIREX \(String(format: "%.3f", mirex))")
            for summary in sourceSummaries {
                print("  \(summary.source): \(summary.caseCount) cases, exact \(String(format: "%.1f", summary.exactAccuracy * 100))%, MIREX \(String(format: "%.3f", summary.mirexScore))")
            }
            for result in failed.prefix(20) {
                print("FAIL \(result.id): expected \(result.expected), got \(result.predicted ?? "none") [\(result.relationship)]")
            }
            if failed.count > 20 { print("... \(failed.count - 20) more exact-key failures") }
            let output = root.appendingPathComponent(reportPath)
            try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(report).write(to: output)
            print("Report: \(output.path)")
            if !passed && !noGate { exit(EXIT_FAILURE) }
        } catch {
            fputs("Key evaluation failed: \(error)\n", stderr)
            exit(EXIT_FAILURE)
        }
    }
}
