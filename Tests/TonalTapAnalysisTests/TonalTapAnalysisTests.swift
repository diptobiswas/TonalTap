import Foundation
import Testing
@testable import TonalTapAnalysis
import TonalTapCore

@Suite("S-KEY analysis boundary")
struct TonalTapAnalysisTests {
    @Test func outputMappingMatchesPublishedSKeyOrder() {
        let expectedMajor: [PitchClass] = [.a, .bFlat, .b, .c, .cSharp, .d, .eFlat, .e, .f, .fSharp, .g, .aFlat]
        let expectedMinor: [PitchClass] = [.b, .c, .cSharp, .d, .eFlat, .e, .f, .fSharp, .g, .aFlat, .a, .bFlat]
        for (index, pitchClass) in expectedMajor.enumerated() {
            #expect(SKeyOutputMapping.key(at: index)?.pitchClass == pitchClass)
            #expect(SKeyOutputMapping.key(at: index)?.mode == .major)
        }
        for (offset, pitchClass) in expectedMinor.enumerated() {
            #expect(SKeyOutputMapping.key(at: offset + 12)?.pitchClass == pitchClass)
            #expect(SKeyOutputMapping.key(at: offset + 12)?.mode == .minor)
        }
        #expect(SKeyOutputMapping.key(at: -1) == nil)
        #expect(SKeyOutputMapping.key(at: 24) == nil)
    }

    @Test func preprocessingResamplesNormalizesAndPadsToModelWindow() throws {
        let sampleRate = 44_100.0
        let input = (0..<Int(sampleRate)).map { index in
            Float(0.25 * sin(2 * .pi * 440 * Double(index) / sampleRate))
        }
        let maybePrepared = try SKeyAudioPreprocessor.prepare(AudioWindow(samples: input, sampleRate: sampleRate))
        let prepared = try #require(maybePrepared)
        #expect(prepared.count == SKeyDetector.sampleCount)
        #expect(abs((prepared.map { abs($0) }.max() ?? 0) - 1) < 0.001)
        #expect(prepared.suffix(100).allSatisfy { $0 == 0 })
    }

    @Test func preprocessingRejectsSilence() throws {
        let silence = AudioWindow(samples: Array(repeating: 0, count: 22_050), sampleRate: 22_050)
        #expect(try SKeyAudioPreprocessor.prepare(silence) == nil)
    }

    @Test func rollingStoreResetsAndAcceptsConcurrentCaptureFrames() async {
        let store = RollingAudioStore(maximumDuration: 20)
        await withTaskGroup(of: Void.self) { group in
            for value in 0..<8 {
                group.addTask {
                    for _ in 0..<100 {
                        store.append(AudioFrame(samples: Array(repeating: Float(value), count: 10), sampleRate: 1_000))
                    }
                }
            }
        }
        #expect(store.window(maximumDuration: 20).samples.count == 8_000)
        #expect(store.totalSampleCount == 8_000)
        let generation = store.generation
        store.reset()
        #expect(store.window(maximumDuration: 20).samples.isEmpty)
        #expect(store.totalSampleCount == 0)
        #expect(store.generation == generation + 1)
    }

    @Test func rollingStoreCountsFreshSamplesBeyondRetainedWindow() {
        let store = RollingAudioStore(maximumDuration: 2)
        for _ in 0..<5 {
            store.append(AudioFrame(samples: Array(repeating: 1, count: 10), sampleRate: 10))
        }
        #expect(store.window(maximumDuration: 2).samples.count <= 30)
        #expect(store.totalSampleCount == 50)
    }

    @Test func compiledModelCacheIdentityChangesWithModelBytes() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("tonaltap-model-identity-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let weights = root.appendingPathComponent("Data/com.apple.CoreML/weights", isDirectory: true)
        try FileManager.default.createDirectory(at: weights, withIntermediateDirectories: true)
        try Data("manifest".utf8).write(to: root.appendingPathComponent("Manifest.json"))
        try Data("model".utf8).write(to: root.appendingPathComponent("Data/com.apple.CoreML/model.mlmodel"))
        let weightFile = weights.appendingPathComponent("weight.bin")
        try Data("weights-v1".utf8).write(to: weightFile)
        let first = try SKeyModelCacheIdentity.identity(for: root)
        try Data("weights-v2".utf8).write(to: weightFile)
        let second = try SKeyModelCacheIdentity.identity(for: root)
        #expect(first != second)
        #expect(first.count == 64)
        #expect(second.count == 64)
    }
}
