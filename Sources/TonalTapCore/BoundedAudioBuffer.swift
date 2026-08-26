import Foundation

public struct BoundedAudioBuffer: Sendable {
    public let capacity: Int
    public private(set) var sampleRate: Double
    private var storage: [Float]
    private var writeIndex = 0
    private var count = 0

    public init(capacity: Int, sampleRate: Double) {
        precondition(capacity > 0)
        self.capacity = capacity
        self.sampleRate = sampleRate
        storage = Array(repeating: 0, count: capacity)
    }

    public var sampleCount: Int { count }
    public var isFull: Bool { count == capacity }

    public mutating func append(_ frame: AudioFrame) {
        guard frame.sampleRate > 0 else { return }
        if frame.sampleRate != sampleRate {
            sampleRate = frame.sampleRate
            removeAll()
        }
        for sample in frame.samples {
            storage[writeIndex] = sample
            writeIndex = (writeIndex + 1) % capacity
            count = min(count + 1, capacity)
        }
    }

    public func window() -> AudioWindow {
        guard count > 0 else { return AudioWindow(samples: [], sampleRate: sampleRate) }
        let start = (writeIndex - count + capacity) % capacity
        let ordered = (0..<count).map { storage[(start + $0) % capacity] }
        return AudioWindow(samples: ordered, sampleRate: sampleRate)
    }

    public mutating func removeAll() {
        storage = Array(repeating: 0, count: capacity)
        writeIndex = 0
        count = 0
    }
}
