import Foundation

public struct ResultStabilizer: Sendable {
    private var tempoHistory: [TempoEstimate] = []
    private var keyHistory: [KeyEstimate] = []
    private let historyLimit: Int

    public init(historyLimit: Int = 5) {
        self.historyLimit = max(3, historyLimit)
    }

    public mutating func stabilize(tempo: TempoEstimate?, key: KeyEstimate?, signalLevel: Float) -> AnalysisSnapshot {
        if let tempo { tempoHistory = appending(tempo, to: tempoHistory) }
        if let key { keyHistory = appending(key, to: keyHistory) }

        let stableTempo = stabilizedTempo()
        let stableKey = stabilizedKey()
        let available = (stableTempo == nil ? 0 : 1) + (stableKey == nil ? 0 : 1)
        let agreement = [tempoAgreement(), keyAgreement()].reduce(0, +) / 2
        return AnalysisSnapshot(tempo: stableTempo, key: stableKey, signalLevel: signalLevel, stability: agreement * Double(available) / 2)
    }

    public mutating func reset() {
        tempoHistory.removeAll()
        keyHistory.removeAll()
    }

    private func appending<T>(_ value: T, to history: [T]) -> [T] {
        let appended = history + [value]
        return Array(appended.suffix(historyLimit))
    }

    private func stabilizedTempo() -> TempoEstimate? {
        guard tempoHistory.count >= 3 else { return nil }
        let bpms = tempoHistory.map(\.bpm).sorted()
        let median = bpms[bpms.count / 2]
        let matching = tempoHistory.filter { abs($0.bpm - median) <= 3 }
        guard matching.count >= 3 else { return nil }
        return TempoEstimate(
            bpm: matching.map(\.bpm).reduce(0, +) / Double(matching.count),
            confidence: matching.map(\.confidence).reduce(0, +) / Double(matching.count)
        )
    }

    private func stabilizedKey() -> KeyEstimate? {
        guard keyHistory.count >= 3 else { return nil }
        let groups = Dictionary(grouping: keyHistory) { "\($0.pitchClass.rawValue)-\($0.mode.rawValue)" }
        guard let winner = groups.values.max(by: { $0.count < $1.count }), winner.count >= 3 else { return nil }
        let first = winner[0]
        return KeyEstimate(
            pitchClass: first.pitchClass,
            mode: first.mode,
            camelot: first.camelot,
            confidence: winner.map(\.confidence).reduce(0, +) / Double(winner.count)
        )
    }

    private func tempoAgreement() -> Double {
        guard tempoHistory.count >= 2 else { return 0 }
        let mean = tempoHistory.map(\.bpm).reduce(0, +) / Double(tempoHistory.count)
        let deviation = tempoHistory.map { abs($0.bpm - mean) }.reduce(0, +) / Double(tempoHistory.count)
        return max(0, 1 - deviation / 6)
    }

    private func keyAgreement() -> Double {
        guard !keyHistory.isEmpty else { return 0 }
        let groups = Dictionary(grouping: keyHistory) { "\($0.pitchClass.rawValue)-\($0.mode.rawValue)" }
        return Double(groups.values.map(\.count).max() ?? 0) / Double(keyHistory.count)
    }
}
