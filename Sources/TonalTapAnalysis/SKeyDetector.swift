@preconcurrency import AVFoundation
import CoreML
import CryptoKit
import Foundation
import TonalTapCore

public enum SKeyDetectorError: LocalizedError, Sendable {
    case modelNotFound
    case modelCompilationFailed(String)
    case invalidModelOutput
    case resamplingFailed(String)

    public var errorDescription: String? {
        switch self {
        case .modelNotFound:
            "The bundled S-KEY model could not be found."
        case let .modelCompilationFailed(message):
            "The S-KEY model could not be loaded: \(message)"
        case .invalidModelOutput:
            "The S-KEY model returned an invalid result."
        case let .resamplingFailed(message):
            "Audio preprocessing failed: \(message)"
        }
    }
}

public enum SKeyModelLocation {
    public static func bundledPackageURL(bundle: Bundle = .main) -> URL? {
        if let override = ProcessInfo.processInfo.environment["TONALTAP_SKEY_MODEL_PATH"], !override.isEmpty {
            return URL(fileURLWithPath: override)
        }
        if let bundled = bundle.url(forResource: "SKey15s", withExtension: "mlpackage", subdirectory: "Models") {
            return bundled
        }
        let development = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
            .appendingPathComponent("Resources/Models/SKey15s.mlpackage", isDirectory: true)
        return FileManager.default.fileExists(atPath: development.path) ? development : nil
    }
}

public actor SKeyDetector {
    public static let sampleRate = 22_050.0
    public static let windowDuration = 15.0
    public static let sampleCount = 330_750

    private let modelPackageURL: URL
    private var model: MLModel?

    public init(modelPackageURL: URL) {
        self.modelPackageURL = modelPackageURL
    }

    public init() throws {
        guard let url = SKeyModelLocation.bundledPackageURL() else {
            throw SKeyDetectorError.modelNotFound
        }
        modelPackageURL = url
    }

    public func detect(_ window: AudioWindow) throws -> KeyEstimate? {
        guard let evidence = try evidence(window), let best = evidence.best else { return nil }
        return KeyEstimate(
            pitchClass: best.key.pitchClass,
            mode: best.key.mode,
            camelot: CamelotNotation.value(for: best.key.pitchClass, mode: best.key.mode),
            confidence: best.probability
        )
    }

    public func evidence(_ window: AudioWindow) throws -> KeyEvidence? {
        guard let prepared = try SKeyAudioPreprocessor.prepare(window) else { return nil }
        let model = try loadedModel()
        let input = try MLMultiArray(
            shape: [1, NSNumber(value: Self.sampleCount)],
            dataType: .float16
        )
        for (index, sample) in prepared.enumerated() {
            input[index] = NSNumber(value: sample)
        }
        let provider = try MLDictionaryFeatureProvider(dictionary: ["audio": MLFeatureValue(multiArray: input)])
        let prediction = try model.prediction(from: provider)
        guard let scores = prediction.featureValue(for: "x")?.multiArrayValue,
              scores.count == SKeyOutputMapping.count else {
            throw SKeyDetectorError.invalidModelOutput
        }
        var candidates: [KeyProbability] = []
        candidates.reserveCapacity(scores.count)
        for index in 0..<scores.count {
            let score = Double(truncating: scores[index])
            guard score.isFinite, let key = SKeyOutputMapping.key(at: index) else {
                throw SKeyDetectorError.invalidModelOutput
            }
            candidates.append(KeyProbability(
                key: MusicalKey(pitchClass: key.pitchClass, mode: key.mode),
                probability: min(1, max(0, score))
            ))
        }
        return KeyEvidence(candidates: candidates)
    }

    private func loadedModel() throws -> MLModel {
        if let model { return model }
        do {
            let compiledURL = try compiledModelURL()
            let configuration = MLModelConfiguration()
            configuration.computeUnits = .all
            let loaded = try MLModel(contentsOf: compiledURL, configuration: configuration)
            model = loaded
            return loaded
        } catch {
            throw SKeyDetectorError.modelCompilationFailed(error.localizedDescription)
        }
    }

    private func compiledModelURL() throws -> URL {
        if modelPackageURL.pathExtension == "mlmodelc" { return modelPackageURL }
        let cacheRoot = try FileManager.default.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ).appendingPathComponent("TonalTap/Models", isDirectory: true)
        let identity = try SKeyModelCacheIdentity.identity(for: modelPackageURL)
        let cached = cacheRoot.appendingPathComponent("SKey15s-\(identity).mlmodelc", isDirectory: true)
        if FileManager.default.fileExists(atPath: cached.path) { return cached }

        try FileManager.default.createDirectory(at: cacheRoot, withIntermediateDirectories: true)
        let compiled = try MLModel.compileModel(at: modelPackageURL)
        let staged = cacheRoot.appendingPathComponent(".SKey15s-\(UUID().uuidString).mlmodelc", isDirectory: true)
        try FileManager.default.copyItem(at: compiled, to: staged)
        do {
            try FileManager.default.moveItem(at: staged, to: cached)
        } catch {
            try? FileManager.default.removeItem(at: staged)
            guard FileManager.default.fileExists(atPath: cached.path) else { throw error }
        }
        return cached
    }
}

enum SKeyModelCacheIdentity {
    private static let modelFiles = [
        "Manifest.json",
        "Data/com.apple.CoreML/model.mlmodel",
        "Data/com.apple.CoreML/weights/weight.bin",
    ]

    static func identity(for packageURL: URL) throws -> String {
        var hasher = SHA256()
        for relativePath in modelFiles {
            hasher.update(data: Data(relativePath.utf8))
            hasher.update(data: try Data(contentsOf: packageURL.appendingPathComponent(relativePath)))
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

struct SKeyAudioPreprocessor {
    static func prepare(_ window: AudioWindow) throws -> [Float]? {
        guard window.sampleRate > 0, !window.samples.isEmpty else { return nil }
        let resampled = try resample(window.samples, from: window.sampleRate, to: SKeyDetector.sampleRate)
        var fixed = Array(resampled.suffix(SKeyDetector.sampleCount))
        if fixed.count < SKeyDetector.sampleCount {
            fixed.append(contentsOf: repeatElement(0, count: SKeyDetector.sampleCount - fixed.count))
        }
        let peak = fixed.lazy.map { abs($0) }.max() ?? 0
        guard peak > 0.000_01 else { return nil }
        let scale = 1 / peak
        for index in fixed.indices { fixed[index] *= scale }
        return fixed
    }

    private static func resample(_ samples: [Float], from sourceRate: Double, to targetRate: Double) throws -> [Float] {
        if abs(sourceRate - targetRate) < 0.01 { return samples }
        guard let inputFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sourceRate,
            channels: 1,
            interleaved: false
        ), let outputFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetRate,
            channels: 1,
            interleaved: false
        ), let converter = AVAudioConverter(from: inputFormat, to: outputFormat) else {
            throw SKeyDetectorError.resamplingFailed("unsupported sample rate")
        }
        let inputCapacity = AVAudioFrameCount(samples.count)
        guard let input = AVAudioPCMBuffer(pcmFormat: inputFormat, frameCapacity: inputCapacity),
              let inputChannel = input.floatChannelData?[0] else {
            throw SKeyDetectorError.resamplingFailed("could not allocate the input buffer")
        }
        input.frameLength = inputCapacity
        inputChannel.update(from: samples, count: samples.count)

        let ratio = targetRate / sourceRate
        let outputCapacity = AVAudioFrameCount(ceil(Double(samples.count) * ratio)) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: outputCapacity) else {
            throw SKeyDetectorError.resamplingFailed("could not allocate the output buffer")
        }
        let feeder = ConverterInputFeeder(buffer: input)
        var conversionError: NSError?
        let status = converter.convert(to: output, error: &conversionError) { _, inputStatus in
            feeder.next(status: inputStatus)
        }
        guard status != .error, conversionError == nil, let channel = output.floatChannelData?[0] else {
            throw SKeyDetectorError.resamplingFailed(conversionError?.localizedDescription ?? "conversion failed")
        }
        return Array(UnsafeBufferPointer(start: channel, count: Int(output.frameLength)))
    }
}

private final class ConverterInputFeeder: @unchecked Sendable {
    private let buffer: AVAudioPCMBuffer
    private var supplied = false

    init(buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }

    func next(status: UnsafeMutablePointer<AVAudioConverterInputStatus>) -> AVAudioBuffer? {
        if supplied {
            status.pointee = .endOfStream
            return nil
        }
        supplied = true
        status.pointee = .haveData
        return buffer
    }
}

enum SKeyOutputMapping {
    static let count = 24

    static func key(at index: Int) -> (pitchClass: PitchClass, mode: MusicalMode)? {
        let major: [PitchClass] = [.a, .bFlat, .b, .c, .cSharp, .d, .eFlat, .e, .f, .fSharp, .g, .aFlat]
        let minor: [PitchClass] = [.b, .c, .cSharp, .d, .eFlat, .e, .f, .fSharp, .g, .aFlat, .a, .bFlat]
        if major.indices.contains(index) { return (major[index], .major) }
        let minorIndex = index - major.count
        if minor.indices.contains(minorIndex) { return (minor[minorIndex], .minor) }
        return nil
    }
}
