import Foundation

public struct AudioFrame: Sendable, Equatable {
    public let samples: [Float]
    public let sampleRate: Double

    public init(samples: [Float], sampleRate: Double) {
        self.samples = samples
        self.sampleRate = sampleRate
    }
}

public struct AudioWindow: Sendable, Equatable {
    public let samples: [Float]
    public let sampleRate: Double

    public init(samples: [Float], sampleRate: Double) {
        self.samples = samples
        self.sampleRate = sampleRate
    }

    public var duration: TimeInterval {
        guard sampleRate > 0 else { return 0 }
        return Double(samples.count) / sampleRate
    }

    public var rootMeanSquare: Float {
        guard !samples.isEmpty else { return 0 }
        let energy = samples.reduce(0.0) { $0 + Double($1 * $1) }
        return Float(sqrt(energy / Double(samples.count)))
    }
}

public enum PitchClass: Int, CaseIterable, Sendable, Codable {
    case c, cSharp, d, eFlat, e, f, fSharp, g, aFlat, a, bFlat, b

    public var displayName: String {
        ["C", "C♯", "D", "E♭", "E", "F", "F♯", "G", "A♭", "A", "B♭", "B"][rawValue]
    }
}

public enum MusicalMode: String, Sendable, Codable {
    case major
    case minor
}

public struct MusicalKey: Sendable, Hashable, Codable {
    public let pitchClass: PitchClass
    public let mode: MusicalMode

    public init(pitchClass: PitchClass, mode: MusicalMode) {
        self.pitchClass = pitchClass
        self.mode = mode
    }

    public var standardName: String {
        "\(pitchClass.displayName) \(mode.rawValue)"
    }
}

public struct KeyProbability: Sendable, Equatable {
    public let key: MusicalKey
    public let probability: Double

    public init(key: MusicalKey, probability: Double) {
        self.key = key
        self.probability = probability
    }
}

public struct KeyEvidence: Sendable, Equatable {
    public let candidates: [KeyProbability]

    public init(candidates: [KeyProbability]) {
        self.candidates = candidates.sorted { $0.probability > $1.probability }
    }

    public var best: KeyProbability? { candidates.first }

    public var margin: Double {
        guard candidates.count >= 2 else { return candidates.first?.probability ?? 0 }
        return candidates[0].probability - candidates[1].probability
    }
}

public enum KeyTrackingPhase: String, Sendable, Equatable, Codable {
    case developing
    case stable
    case ambiguous
    case changing
}

public struct TrackedKey: Sendable, Equatable {
    public let primary: KeyProbability
    public let alternative: KeyProbability?
    public let phase: KeyTrackingPhase
    public let observationCount: Int

    public init(
        primary: KeyProbability,
        alternative: KeyProbability?,
        phase: KeyTrackingPhase,
        observationCount: Int
    ) {
        self.primary = primary
        self.alternative = alternative
        self.phase = phase
        self.observationCount = observationCount
    }

    public var camelot: String {
        CamelotNotation.value(for: primary.key.pitchClass, mode: primary.key.mode)
    }

    public var alternativeCamelot: String? {
        alternative.map { CamelotNotation.value(for: $0.key.pitchClass, mode: $0.key.mode) }
    }
}

public struct TempoEstimate: Sendable, Equatable {
    public let bpm: Double
    public let confidence: Double

    public init(bpm: Double, confidence: Double) {
        self.bpm = bpm
        self.confidence = confidence
    }
}

public struct KeyEstimate: Sendable, Equatable {
    public let pitchClass: PitchClass
    public let mode: MusicalMode
    public let camelot: String
    public let confidence: Double

    public init(pitchClass: PitchClass, mode: MusicalMode, camelot: String, confidence: Double) {
        self.pitchClass = pitchClass
        self.mode = mode
        self.camelot = camelot
        self.confidence = confidence
    }

    public var standardName: String {
        "\(pitchClass.displayName) \(mode.rawValue)"
    }

    public var key: MusicalKey {
        MusicalKey(pitchClass: pitchClass, mode: mode)
    }
}

public struct AnalysisSnapshot: Sendable, Equatable {
    public let tempo: TempoEstimate?
    public let key: KeyEstimate?
    public let trackedKey: TrackedKey?
    public let signalLevel: Float
    public let stability: Double

    public init(
        tempo: TempoEstimate?,
        key: KeyEstimate?,
        trackedKey: TrackedKey? = nil,
        signalLevel: Float,
        stability: Double
    ) {
        self.tempo = tempo
        self.key = key
        self.trackedKey = trackedKey
        self.signalLevel = signalLevel
        self.stability = stability
    }
}

public enum AnalysisState: Sendable, Equatable {
    case idle
    case starting
    case warmingUp(progress: Double)
    case listening(AnalysisSnapshot)
    case silence
    case permissionRequired
    case failed(message: String)
}
