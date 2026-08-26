import Foundation
import TonalTapAnalysis
import TonalTapCore

enum AnalysisTick: Sendable {
    case warmingUp(progress: Double)
    case silence
    case result(tempo: TempoEstimate?, key: KeyEstimate, signalLevel: Float)
}

actor AudioAnalysisEngine {
    private let store: RollingAudioStore
    private let detector: SKeyDetector
    private let tempoAnalyzer = OnsetAutocorrelationTempoAnalyzer()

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
        async let key = detector.detect(window)
        let tempo = tempoAnalyzer.analyze(window)
        guard let detectedKey = try await key else { return .silence }
        return .result(tempo: tempo, key: detectedKey, signalLevel: level)
    }
}
