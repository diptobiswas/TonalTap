import Foundation
import Testing
@testable import TonalTapCore

@Suite("TonalTap core")
struct TonalTapCoreTests {
    @Test func ringBufferKeepsNewestSamplesInOrder() {
        var buffer = BoundedAudioBuffer(capacity: 5, sampleRate: 10)
        buffer.append(AudioFrame(samples: [1, 2, 3], sampleRate: 10))
        buffer.append(AudioFrame(samples: [4, 5, 6, 7], sampleRate: 10))
        #expect(buffer.window().samples == [3, 4, 5, 6, 7])
        #expect(buffer.isFull)
    }

    @Test func ringBufferResetsWhenSampleRateChanges() {
        var buffer = BoundedAudioBuffer(capacity: 5, sampleRate: 10)
        buffer.append(AudioFrame(samples: [1, 2], sampleRate: 10))
        buffer.append(AudioFrame(samples: [9], sampleRate: 20))
        #expect(buffer.window() == AudioWindow(samples: [9], sampleRate: 20))
    }

    @Test func silenceReturnsNoTempoEstimate() {
        let window = AudioWindow(samples: Array(repeating: 0, count: 44_100 * 6), sampleRate: 44_100)
        #expect(OnsetAutocorrelationTempoAnalyzer().analyze(window) == nil)
    }

    @Test func clickTracksAtSeveralTempos() {
        let analyzer = OnsetAutocorrelationTempoAnalyzer()
        for bpm in [90.0, 120.0, 128.0, 150.0] {
            let estimate = analyzer.analyze(clickTrack(bpm: bpm, seconds: 12))
            #expect(estimate != nil, "No estimate for \(bpm) BPM")
            #expect(abs((estimate?.bpm ?? 0) - bpm) <= 2.5)
        }
    }

    @Test func camelotMapping() {
        #expect(CamelotNotation.value(for: .c, mode: .major) == "8B")
        #expect(CamelotNotation.value(for: .a, mode: .minor) == "8A")
        #expect(CamelotNotation.value(for: .fSharp, mode: .minor) == "11A")
        #expect(CamelotNotation.value(for: .eFlat, mode: .major) == "5B")
    }

    @Test func keyEvidenceSortsCandidatesAndReportsMargin() throws {
        let cMajor = MusicalKey(pitchClass: .c, mode: .major)
        let aMinor = MusicalKey(pitchClass: .a, mode: .minor)
        let evidence = KeyEvidence(candidates: [
            KeyProbability(key: aMinor, probability: 0.31),
            KeyProbability(key: cMajor, probability: 0.56),
        ])
        #expect(evidence.best?.key == cMajor)
        #expect(abs(evidence.margin - 0.25) < 0.000_1)
    }

    @Test func keyTrackerRequiresIndependentAgreementBeforeStable() throws {
        var tracker = KeyEvidenceAccumulator()
        let firstResult = tracker.ingest(evidence(.a, .minor, 0.90, alternative: (.e, .minor, 0.04)))
        let first = try #require(firstResult)
        #expect(first.phase == .developing)
        #expect(first.primary.key == MusicalKey(pitchClass: .a, mode: .minor))
        let secondResult = tracker.ingest(evidence(.a, .minor, 0.88, alternative: (.e, .minor, 0.05)))
        let second = try #require(secondResult)
        #expect(second.phase == .stable)
        #expect(second.observationCount == 2)
    }

    @Test func keyTrackerSurfacesAmbiguityAndConfirmedChange() throws {
        var tracker = KeyEvidenceAccumulator()
        _ = tracker.ingest(evidence(.a, .minor, 0.40, alternative: (.e, .minor, 0.36)))
        let closeResult = tracker.ingest(evidence(.a, .minor, 0.39, alternative: (.e, .minor, 0.37)))
        let close = try #require(closeResult)
        #expect(close.phase == .ambiguous)

        tracker.reset()
        _ = tracker.ingest(evidence(.a, .minor, 0.90, alternative: (.e, .minor, 0.04)))
        _ = tracker.ingest(evidence(.a, .minor, 0.88, alternative: (.e, .minor, 0.05)))
        let changingResult = tracker.ingest(evidence(.e, .minor, 0.90, alternative: (.a, .minor, 0.04)))
        let changing = try #require(changingResult)
        #expect(changing.phase == .changing)
        #expect(changing.primary.key == MusicalKey(pitchClass: .a, mode: .minor))
        #expect(changing.alternative?.key == MusicalKey(pitchClass: .e, mode: .minor))
        let changedResult = tracker.ingest(evidence(.e, .minor, 0.88, alternative: (.a, .minor, 0.05)))
        let changed = try #require(changedResult)
        #expect(changed.phase == .stable)
        #expect(changed.primary.key == MusicalKey(pitchClass: .e, mode: .minor))
        #expect(changed.observationCount == 2)
    }

    @Test func keyTrackerKeepsModerateAgreementAmbiguous() throws {
        var tracker = KeyEvidenceAccumulator()
        _ = tracker.ingest(evidence(.a, .minor, 0.62, alternative: (.e, .minor, 0.20)))
        let result = tracker.ingest(evidence(.a, .minor, 0.58, alternative: (.e, .minor, 0.21)))
        let tracked = try #require(result)
        #expect(tracked.phase == .ambiguous)
        #expect(tracked.alternative?.key == MusicalKey(pitchClass: .e, mode: .minor))
    }

    @Test func keyObservationScheduleUsesFreshWindowsAndDetectsReset() {
        var schedule = KeyObservationSchedule(windowDuration: 15)
        let beforeFirst = schedule.isDue(totalSampleCount: 149, sampleRate: 10)
        let first = schedule.isDue(totalSampleCount: 150, sampleRate: 10)
        let beforeSecond = schedule.isDue(totalSampleCount: 299, sampleRate: 10)
        let second = schedule.isDue(totalSampleCount: 300, sampleRate: 10)
        let afterReset = schedule.isDue(totalSampleCount: 10, sampleRate: 10)
        let firstAfterReset = schedule.isDue(totalSampleCount: 150, sampleRate: 10)
        #expect(!beforeFirst)
        #expect(first)
        #expect(!beforeSecond)
        #expect(second)
        #expect(!afterReset)
        #expect(firstAfterReset)
    }

    @Test func stabilizerWithholdsUntilThreeAgreeingResults() {
        var stabilizer = ResultStabilizer()
        let tempo = TempoEstimate(bpm: 128, confidence: 0.8)
        let key = KeyEstimate(pitchClass: .a, mode: .minor, camelot: "8A", confidence: 0.7)
        #expect(stabilizer.stabilize(tempo: tempo, key: key, signalLevel: 0.2).tempo == nil)
        #expect(stabilizer.stabilize(tempo: tempo, key: key, signalLevel: 0.2).key == nil)
        let stable = stabilizer.stabilize(tempo: tempo, key: key, signalLevel: 0.2)
        #expect(stable.tempo?.bpm == 128)
        #expect(stable.key?.camelot == "8A")
        #expect(stable.stability > 0.9)
    }

    @Test func stabilizerResetClearsPriorTrackResults() {
        var stabilizer = ResultStabilizer()
        let key = KeyEstimate(pitchClass: .a, mode: .minor, camelot: "8A", confidence: 0.9)
        for _ in 0..<3 { _ = stabilizer.stabilize(tempo: nil, key: key, signalLevel: 0.2) }
        stabilizer.reset()
        let firstNewResult = stabilizer.stabilize(
            tempo: nil,
            key: KeyEstimate(pitchClass: .c, mode: .major, camelot: "8B", confidence: 0.9),
            signalLevel: 0.2
        )
        #expect(firstNewResult.key == nil)
    }

    private func clickTrack(bpm: Double, seconds: Double, sampleRate: Double = 44_100) -> AudioWindow {
        let count = Int(seconds * sampleRate)
        let period = Int((60 / bpm) * sampleRate)
        var samples = Array(repeating: Float.zero, count: count)
        for start in Swift.stride(from: 0, to: count, by: period) {
            for offset in 0..<min(320, count - start) {
                let decay = exp(-Double(offset) / 55)
                samples[start + offset] = Float(sin(2 * .pi * 1_500 * Double(offset) / sampleRate) * decay)
            }
        }
        return AudioWindow(samples: samples, sampleRate: sampleRate)
    }

    private func evidence(
        _ pitchClass: PitchClass,
        _ mode: MusicalMode,
        _ probability: Double,
        alternative: (PitchClass, MusicalMode, Double)
    ) -> KeyEvidence {
        KeyEvidence(candidates: [
            KeyProbability(
                key: MusicalKey(pitchClass: pitchClass, mode: mode),
                probability: probability
            ),
            KeyProbability(
                key: MusicalKey(pitchClass: alternative.0, mode: alternative.1),
                probability: alternative.2
            ),
        ])
    }

}
