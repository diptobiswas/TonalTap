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
}

public struct AnalysisSnapshot: Sendable, Equatable {
    public let tempo: TempoEstimate?
    public let key: KeyEstimate?
    public let signalLevel: Float
    public let stability: Double

    public init(tempo: TempoEstimate?, key: KeyEstimate?, signalLevel: Float, stability: Double) {
        self.tempo = tempo
        self.key = key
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
