import AppKit
import Foundation
import TonalTapAnalysis
import TonalTapCore

@available(macOS 14.2, *)
@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var state: AnalysisState = .idle

    let launchAtLogin = LaunchAtLoginController()
    private let capture = SystemAudioCapture()
    private let audioStore = RollingAudioStore()
    private var analysisEngine: AudioAnalysisEngine?
    private var stabilizer = ResultStabilizer()
    private var analysisTask: Task<Void, Never>?
    private var sessionID = UUID()

    init(autoStart: Bool = true) {
        guard autoStart else { return }
        Task { @MainActor [weak self] in
            self?.start()
        }
    }

    var isRunning: Bool {
        switch state {
        case .starting, .warmingUp, .listening, .silence: true
        default: false
        }
    }

    var menuTitle: String? {
        guard case let .listening(snapshot) = state,
              snapshot.stability >= 0.45,
              let tempo = snapshot.tempo,
              let key = snapshot.key else { return nil }
        return "\(Int(tempo.bpm.rounded())) · \(key.camelot)"
    }

    func start() {
        guard !isRunning else { return }
        state = .starting
        sessionID = UUID()
        let activeSession = sessionID
        stabilizer.reset()
        audioStore.reset()

        do {
            guard let modelURL = SKeyModelLocation.bundledPackageURL() else {
                throw SKeyDetectorError.modelNotFound
            }
            let engine = AudioAnalysisEngine(
                store: audioStore,
                detector: SKeyDetector(modelPackageURL: modelURL)
            )
            analysisEngine = engine
            try capture.start { [audioStore] frame in
                audioStore.append(frame)
            }
            state = .warmingUp(progress: 0)
            analysisTask = Task.detached(priority: .userInitiated) { [weak self] in
                while !Task.isCancelled {
                    do {
                        let tick = try await engine.analyze()
                        await self?.apply(tick, sessionID: activeSession)
                        let delay: Duration = if case .result = tick { .seconds(2) } else { .milliseconds(500) }
                        try await Task.sleep(for: delay)
                    } catch is CancellationError {
                        return
                    } catch {
                        await self?.failAnalysis(error, sessionID: activeSession)
                        return
                    }
                }
            }
        } catch CaptureError.permissionDenied {
            analysisEngine = nil
            state = .permissionRequired
        } catch {
            analysisEngine = nil
            state = .failed(message: error.localizedDescription)
        }
    }

    func stop() {
        sessionID = UUID()
        analysisTask?.cancel()
        analysisTask = nil
        capture.stop()
        audioStore.reset()
        analysisEngine = nil
        stabilizer.reset()
        state = .idle
    }

    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    private func apply(_ tick: AnalysisTick, sessionID: UUID) {
        guard sessionID == self.sessionID, isRunning else { return }
        switch tick {
        case let .warmingUp(progress):
            stabilizer.reset()
            state = .warmingUp(progress: progress)
        case .silence:
            stabilizer.reset()
            state = .silence
        case let .result(tempo, key, signalLevel):
            let snapshot = stabilizer.stabilize(tempo: tempo, key: key, signalLevel: signalLevel)
            state = .listening(snapshot)
        }
    }

    private func failAnalysis(_ error: Error, sessionID: UUID) {
        guard sessionID == self.sessionID else { return }
        analysisTask?.cancel()
        analysisTask = nil
        capture.stop()
        audioStore.reset()
        analysisEngine = nil
        stabilizer.reset()
        state = .failed(message: error.localizedDescription)
    }
}
