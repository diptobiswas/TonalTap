import Foundation
import TonalTapAnalysis
import TonalTapCore

enum AnalysisTick: Sendable {
    case warmingUp(progress: Double)
    case silence
    case result(tempo: TempoEstimate?, keyEvidence: KeyEvidence?, signalLevel: Float)
}

actor AudioAnalysisEngine {
    private let store: RollingAudioStore
    private let detector: SKeyDetector
    private let tempoAnalyzer = OnsetAutocorrelationTempoAnalyzer()
    private var keySchedule = KeyObservationSchedule(windowDuration: SKeyDetector.windowDuration)
    private var observedStoreGeneration: Int?

    init(store: RollingAudioStore, detector: SKeyDetector) {
        self.store = store
        self.detector = detector
    }

    func analyze() async throws -> AnalysisTick {
        let window = store.window(maximumDuration: SKeyDetector.windowDuration)
        guard window.duration >= SKeyDetector.windowDuration - 0.05 else {
            return .warmingUp(progress: min(1, window.duration / SKeyDetector.windowDuration))
        }
        let recentSampleCount = min(window.samples.count, Int(window.sampleRate * 1.5))
        let recentWindow = AudioWindow(
            samples: Array(window.samples.suffix(recentSampleCount)),
            sampleRate: window.sampleRate
        )
        let level = recentWindow.rootMeanSquare
        guard level > 0.001 else { return .silence }
        let tempo = tempoAnalyzer.analyze(window)
        let storeGeneration = store.generation
        if observedStoreGeneration != storeGeneration {
            keySchedule.reset()
            observedStoreGeneration = storeGeneration
        }
        let shouldObserveKey = keySchedule.isDue(
            totalSampleCount: store.totalSampleCount,
            sampleRate: window.sampleRate
        )
        let evidence: KeyEvidence? = if shouldObserveKey { try await detector.evidence(window) } else { nil }
        return .result(tempo: tempo, keyEvidence: evidence, signalLevel: level)
    }
}
