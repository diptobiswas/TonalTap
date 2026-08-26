import AVFoundation
import Foundation
import TonalTapAnalysis
import TonalTapCore

enum CheckFailure: Error, CustomStringConvertible {
    case failed(String)
    var description: String {
        switch self { case let .failed(message): message }
    }
}

func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    guard condition() else { throw CheckFailure.failed(message) }
}

func clickTrack(bpm: Double, seconds: Double, sampleRate: Double = 44_100) -> AudioWindow {
    let count = Int(seconds * sampleRate)
    let period = Int((60 / bpm) * sampleRate)
    var samples = Array(repeating: Float.zero, count: count)
    for start in Swift.stride(from: 0, to: count, by: period) {
        for offset in 0..<min(320, count - start) {
            samples[start + offset] = Float(sin(2 * .pi * 1_500 * Double(offset) / sampleRate) * exp(-Double(offset) / 55))
        }
    }
    return AudioWindow(samples: samples, sampleRate: sampleRate)
}

func audioWindow(at path: String) throws -> AudioWindow {
    let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
    let format = file.processingFormat
    let capacity = AVAudioFrameCount(file.length)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
        throw CheckFailure.failed("could not allocate audio buffer")
    }
    try file.read(into: buffer)
    guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else {
        throw CheckFailure.failed("audio file did not decode to Float32 PCM")
    }
    let channelCount = Int(format.channelCount)
    let samples = (0..<Int(buffer.frameLength)).map { frame in
        (0..<channelCount).reduce(Float.zero) { $0 + channels[$1][frame] } / Float(channelCount)
    }
    return AudioWindow(samples: samples, sampleRate: format.sampleRate)
}

@main
struct TonalTapChecks {
    static func main() async {
        do {
            if let argumentIndex = CommandLine.arguments.firstIndex(of: "--key-file"),
               CommandLine.arguments.indices.contains(argumentIndex + 1) {
                let path = CommandLine.arguments[argumentIndex + 1]
                let window = try audioWindow(at: path)
                let detector = try SKeyDetector()
                let estimate = try await detector.detect(window)
                print("key-file=\(path) duration=\(String(format: "%.1f", window.duration)) result=\(estimate?.standardName ?? "none") camelot=\(estimate?.camelot ?? "none") confidence=\(String(format: "%.3f", estimate?.confidence ?? 0))")
                return
            }

            var buffer = BoundedAudioBuffer(capacity: 5, sampleRate: 10)
            buffer.append(AudioFrame(samples: [1, 2, 3], sampleRate: 10))
            buffer.append(AudioFrame(samples: [4, 5, 6, 7], sampleRate: 10))
            try expect(buffer.window().samples == [3, 4, 5, 6, 7], "ring buffer ordering")

            let silence = AudioWindow(samples: Array(repeating: 0, count: 44_100 * 6), sampleRate: 44_100)
            try expect(OnsetAutocorrelationTempoAnalyzer().analyze(silence) == nil, "tempo silence gate")

            let tempoAnalyzer = OnsetAutocorrelationTempoAnalyzer()
            for bpm in [90.0, 120.0, 128.0, 150.0] {
                let estimate = tempoAnalyzer.analyze(clickTrack(bpm: bpm, seconds: 12))
                try expect(abs((estimate?.bpm ?? 0) - bpm) <= 2.5, "tempo fixture \(bpm), got \(estimate?.bpm ?? 0)")
            }

            try expect(CamelotNotation.value(for: .c, mode: .major) == "8B", "C major Camelot")
            try expect(CamelotNotation.value(for: .a, mode: .minor) == "8A", "A minor Camelot")

            var stabilizer = ResultStabilizer()
            let tempo = TempoEstimate(bpm: 128, confidence: 0.8)
            let key = KeyEstimate(pitchClass: .a, mode: .minor, camelot: "8A", confidence: 0.7)
            try expect(stabilizer.stabilize(tempo: tempo, key: key, signalLevel: 0.2).tempo == nil, "stabilizer first result")
            try expect(stabilizer.stabilize(tempo: tempo, key: key, signalLevel: 0.2).key == nil, "stabilizer second result")
            let stable = stabilizer.stabilize(tempo: tempo, key: key, signalLevel: 0.2)
            try expect(stable.tempo != nil && stable.key != nil && stable.stability > 0.9, "stabilizer agreement")

            print("TonalTapChecks passed: buffer, silence, 4 tempos, Camelot, stabilization")
        } catch {
            fputs("TonalTapChecks failed: \(error)\n", stderr)
            exit(EXIT_FAILURE)
        }
    }
}
