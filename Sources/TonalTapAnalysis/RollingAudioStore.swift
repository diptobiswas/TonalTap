import Foundation
import TonalTapCore

public final class RollingAudioStore: @unchecked Sendable {
    private let lock = NSLock()
    private let maximumDuration: TimeInterval
    private var frames: [AudioFrame] = []
    private var sampleCount = 0
    private var appendedSampleCount = 0
    private var sampleRate = 48_000.0
    private var resetGeneration = 0

    public init(maximumDuration: TimeInterval = 18) {
        self.maximumDuration = maximumDuration
    }

    public func append(_ frame: AudioFrame) {
        guard frame.sampleRate > 0, !frame.samples.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        if abs(frame.sampleRate - sampleRate) > 0.01 {
            frames.removeAll(keepingCapacity: true)
            sampleCount = 0
            appendedSampleCount = 0
            sampleRate = frame.sampleRate
            resetGeneration += 1
        }
        frames.append(frame)
        sampleCount += frame.samples.count
        appendedSampleCount += frame.samples.count
        let limit = Int(sampleRate * maximumDuration)
        while frames.count > 1, sampleCount - frames[0].samples.count >= limit {
            sampleCount -= frames.removeFirst().samples.count
        }
    }

    public func window(maximumDuration: TimeInterval) -> AudioWindow {
        lock.lock()
        defer { lock.unlock() }
        let wanted = min(sampleCount, Int(sampleRate * maximumDuration))
        guard wanted > 0 else { return AudioWindow(samples: [], sampleRate: sampleRate) }
        var samples = Array(repeating: Float.zero, count: wanted)
        samples.withUnsafeMutableBufferPointer { destination in
            var cursor = wanted
            for frame in frames.reversed() {
                let copiedCount = min(cursor, frame.samples.count)
                guard copiedCount > 0 else { break }
                cursor -= copiedCount
                frame.samples.withUnsafeBufferPointer { source in
                    destination.baseAddress?.advanced(by: cursor).update(
                        from: source.baseAddress!.advanced(by: frame.samples.count - copiedCount),
                        count: copiedCount
                    )
                }
            }
        }
        return AudioWindow(samples: samples, sampleRate: sampleRate)
    }

    public var totalSampleCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return appendedSampleCount
    }

    public var generation: Int {
        lock.lock()
        defer { lock.unlock() }
        return resetGeneration
    }

    public func reset() {
        lock.lock()
        frames.removeAll(keepingCapacity: true)
        sampleCount = 0
        appendedSampleCount = 0
        resetGeneration += 1
        lock.unlock()
    }
}
