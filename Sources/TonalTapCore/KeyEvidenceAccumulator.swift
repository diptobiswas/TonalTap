import Foundation

public struct KeyEvidenceAccumulator: Sendable {
    private let stableEvidenceThreshold: Double
    private let historyLimit: Int
    private var history: [KeyEvidence] = []
    private var stableKey: MusicalKey?
    private var stableProbability: Double = 0
    private var conflictKey: MusicalKey?
    private var conflictHistory: [KeyEvidence] = []

    public init(stableEvidenceThreshold: Double = 0.825, historyLimit: Int = 8) {
        self.stableEvidenceThreshold = stableEvidenceThreshold
        self.historyLimit = max(2, historyLimit)
    }

    public mutating func ingest(_ evidence: KeyEvidence) -> TrackedKey? {
        guard let current = evidence.best else { return nil }

        if let stableKey {
            if current.key == stableKey {
                conflictKey = nil
                conflictHistory.removeAll(keepingCapacity: true)
                history = appending(evidence, to: history)
                let aggregate = aggregatedEvidence()
                let primary = probability(for: stableKey, in: aggregate) ?? current
                stableProbability = primary.probability
                let phase: KeyTrackingPhase = primary.probability >= stableEvidenceThreshold
                    ? .stable
                    : .ambiguous
                if phase != .stable { self.stableKey = nil }
                return tracked(from: aggregate, primary: primary, phase: phase)
            }

            if conflictKey == current.key {
                conflictHistory.append(evidence)
            } else {
                conflictKey = current.key
                conflictHistory = [evidence]
            }

            if conflictHistory.count >= 2 {
                history = Array(conflictHistory.suffix(historyLimit))
                let aggregate = aggregatedEvidence()
                let replacement = aggregate.best ?? current
                stableProbability = replacement.probability
                conflictKey = nil
                conflictHistory.removeAll(keepingCapacity: true)
                let phase: KeyTrackingPhase = replacement.probability >= stableEvidenceThreshold
                    ? .stable
                    : .ambiguous
                self.stableKey = phase == .stable ? replacement.key : nil
                return tracked(from: aggregate, primary: replacement, phase: phase)
            }

            let previous = KeyProbability(key: stableKey, probability: stableProbability)
            return TrackedKey(
                primary: previous,
                alternative: current,
                phase: .changing,
                observationCount: history.count + conflictHistory.count
            )
        }

        history = appending(evidence, to: history)
        let aggregate = aggregatedEvidence()
        guard let primary = aggregate.best else { return nil }
        let recentAgreement = history.suffix(2).allSatisfy { $0.best?.key == primary.key }

        if history.count >= 2, recentAgreement, primary.probability >= stableEvidenceThreshold {
            stableKey = primary.key
            stableProbability = primary.probability
            return tracked(from: aggregate, primary: primary, phase: .stable)
        }

        let phase: KeyTrackingPhase = history.count == 1 ? .developing : .ambiguous
        return tracked(from: aggregate, primary: primary, phase: phase)
    }

    public mutating func reset() {
        history.removeAll(keepingCapacity: true)
        stableKey = nil
        stableProbability = 0
        conflictKey = nil
        conflictHistory.removeAll(keepingCapacity: true)
    }

    private func appending(_ evidence: KeyEvidence, to values: [KeyEvidence]) -> [KeyEvidence] {
        Array((values + [evidence]).suffix(historyLimit))
    }

    private func aggregatedEvidence() -> KeyEvidence {
        guard !history.isEmpty else { return KeyEvidence(candidates: []) }
        var totals: [MusicalKey: Double] = [:]
        for evidence in history {
            for candidate in evidence.candidates {
                totals[candidate.key, default: 0] += candidate.probability
            }
        }
        return KeyEvidence(candidates: totals.map { key, total in
            KeyProbability(key: key, probability: total / Double(history.count))
        })
    }

    private func probability(for key: MusicalKey, in evidence: KeyEvidence) -> KeyProbability? {
        evidence.candidates.first { $0.key == key }
    }

    private func tracked(
        from evidence: KeyEvidence,
        primary: KeyProbability,
        phase: KeyTrackingPhase
    ) -> TrackedKey {
        TrackedKey(
            primary: primary,
            alternative: evidence.candidates.first { $0.key != primary.key },
            phase: phase,
            observationCount: history.count
        )
    }
}

public struct KeyObservationSchedule: Sendable {
    private let windowDuration: TimeInterval
    private var lastObservationSampleCount = 0

    public init(windowDuration: TimeInterval = 15) {
        self.windowDuration = windowDuration
    }

    public mutating func isDue(totalSampleCount: Int, sampleRate: Double) -> Bool {
        guard totalSampleCount >= 0, sampleRate > 0 else { return false }
        if totalSampleCount < lastObservationSampleCount {
            lastObservationSampleCount = 0
        }
        let interval = Int((windowDuration * sampleRate).rounded())
        guard totalSampleCount >= lastObservationSampleCount + interval else { return false }
        lastObservationSampleCount = totalSampleCount
        return true
    }

    public mutating func reset() {
        lastObservationSampleCount = 0
    }
}
