import Foundation

public struct OnsetAutocorrelationTempoAnalyzer: TempoAnalyzing {
    public let minimumBPM: Double
    public let maximumBPM: Double
    public let hopSize: Int

    public init(minimumBPM: Double = 60, maximumBPM: Double = 200, hopSize: Int = 512) {
        self.minimumBPM = minimumBPM
        self.maximumBPM = maximumBPM
        self.hopSize = hopSize
    }

    public func analyze(_ window: AudioWindow) -> TempoEstimate? {
        guard window.samples.count >= hopSize * 16, window.sampleRate > 0, window.rootMeanSquare > 0.0005 else { return nil }
        var energies: [Double] = []
        energies.reserveCapacity(window.samples.count / hopSize)
        var offset = 0
        while offset + hopSize <= window.samples.count {
            let slice = window.samples[offset..<(offset + hopSize)]
            energies.append(slice.reduce(0.0) { $0 + Double($1 * $1) } / Double(hopSize))
            offset += hopSize
        }
        guard energies.count > 12 else { return nil }

        var novelty = Array(repeating: 0.0, count: energies.count)
        for index in 1..<energies.count {
            let localStart = max(0, index - 8)
            let baseline = energies[localStart..<index].reduce(0, +) / Double(index - localStart)
            novelty[index] = max(0, energies[index] - max(energies[index - 1], baseline))
        }
        let mean = novelty.reduce(0, +) / Double(novelty.count)
        novelty = novelty.map { max(0, $0 - mean * 0.5) }
        let noveltyEnergy = novelty.reduce(0) { $0 + $1 * $1 }
        guard noveltyEnergy > 1e-12 else { return nil }

        let envelopeRate = window.sampleRate / Double(hopSize)
        let minimumLag = max(1, Int((60 * envelopeRate / maximumBPM).rounded()))
        let maximumLag = min(novelty.count - 2, Int((60 * envelopeRate / minimumBPM).rounded()))
        guard minimumLag < maximumLag else { return nil }

        var scores: [(lag: Int, value: Double)] = []
        for lag in minimumLag...maximumLag {
            var dot = 0.0
            var lhs = 0.0
            var rhs = 0.0
            for index in lag..<novelty.count {
                dot += novelty[index] * novelty[index - lag]
                lhs += novelty[index] * novelty[index]
                rhs += novelty[index - lag] * novelty[index - lag]
            }
            let normalized = dot / max(sqrt(lhs * rhs), 1e-12)
            scores.append((lag, normalized))
        }
        guard let best = scores.max(by: { $0.value < $1.value }), best.value > 0.08 else { return nil }
        let second = scores.filter { abs($0.lag - best.lag) > 2 }.map(\.value).max() ?? 0
        var bpm = 60 * envelopeRate / Double(best.lag)
        while bpm < 80 { bpm *= 2 }
        while bpm > 180 { bpm /= 2 }
        let separation = max(0, best.value - second)
        let confidence = min(1, max(0, best.value * 0.72 + separation * 0.8))
        return TempoEstimate(bpm: bpm, confidence: confidence)
    }
}
