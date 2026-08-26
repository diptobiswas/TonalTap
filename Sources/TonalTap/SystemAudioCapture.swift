import CoreAudio
import Foundation
import TonalTapCore

enum CaptureError: LocalizedError {
    case permissionDenied
    case coreAudio(operation: String, status: OSStatus)
    case invalidFormat

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            "System audio recording permission is required."
        case let .coreAudio(operation, status):
            "\(operation) failed (\(Self.fourCC(status)))."
        case .invalidFormat:
            "The system audio tap returned an unsupported format."
        }
    }

    private static func fourCC(_ status: OSStatus) -> String {
        let value = UInt32(bitPattern: status)
        let bytes = [24, 16, 8, 0].map { Character(UnicodeScalar((value >> UInt32($0)) & 0xff) ?? "?") }
        let text = String(bytes)
        return text.allSatisfy(\.isASCII) ? "'\(text)'" : String(status)
    }
}

@available(macOS 14.2, *)
final class SystemAudioCapture: @unchecked Sendable {
    typealias FrameHandler = @Sendable (AudioFrame) -> Void

    private let queue = DispatchQueue(label: "com.tonaltap.capture", qos: .userInitiated)
    private let lock = NSLock()
    private var tapID = kAudioObjectUnknown
    private var aggregateID = kAudioObjectUnknown
    private var ioProcID: AudioDeviceIOProcID?
    private var sampleRate = 48_000.0

    func start(handler: @escaping FrameHandler) throws {
        stop()

        let excluded = ownAudioProcessID().map { [$0] } ?? []
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: excluded)
        description.name = "TonalTap System Audio"
        description.uuid = UUID()
        description.isPrivate = true
        description.muteBehavior = .unmuted

        var newTapID = kAudioObjectUnknown
        var status = AudioHardwareCreateProcessTap(description, &newTapID)
        guard status == noErr else {
            if status == kAudioDevicePermissionsError { throw CaptureError.permissionDenied }
            throw CaptureError.coreAudio(operation: "Creating the system audio tap", status: status)
        }
        tapID = newTapID

        do {
            sampleRate = try readTapFormat(tapID).mSampleRate
            let aggregateUID = "com.tonaltap.aggregate.\(UUID().uuidString)"
            let tapEntry: [String: Any] = [kAudioSubTapUIDKey: description.uuid.uuidString]
            let aggregateDescription: [String: Any] = [
                kAudioAggregateDeviceNameKey: "TonalTap Capture",
                kAudioAggregateDeviceUIDKey: aggregateUID,
                kAudioAggregateDeviceTapListKey: [tapEntry],
                kAudioAggregateDeviceTapAutoStartKey: true,
                kAudioAggregateDeviceIsPrivateKey: true,
            ]
            var newAggregateID = kAudioObjectUnknown
            status = AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &newAggregateID)
            guard status == noErr else {
                throw CaptureError.coreAudio(operation: "Creating the private capture device", status: status)
            }
            aggregateID = newAggregateID

            var newIOProcID: AudioDeviceIOProcID?
            status = AudioDeviceCreateIOProcIDWithBlock(&newIOProcID, aggregateID, queue) { [weak self] _, inputData, _, _, _ in
                guard let self else { return }
                let bufferList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inputData))
                guard !bufferList.isEmpty else { return }
                let frameCount = bufferList.map { Int($0.mDataByteSize) / MemoryLayout<Float>.size / max(Int($0.mNumberChannels), 1) }.min() ?? 0
                guard frameCount > 0 else { return }
                var mono = Array(repeating: Float.zero, count: frameCount)
                var contributingChannels = 0
                for buffer in bufferList {
                    guard let data = buffer.mData else { continue }
                    let channels = max(Int(buffer.mNumberChannels), 1)
                    let values = data.assumingMemoryBound(to: Float.self)
                    for channel in 0..<channels {
                        for frame in 0..<frameCount {
                            mono[frame] += values[frame * channels + channel]
                        }
                        contributingChannels += 1
                    }
                }
                guard contributingChannels > 0 else { return }
                let scale = 1 / Float(contributingChannels)
                for index in mono.indices { mono[index] *= scale }
                handler(AudioFrame(samples: mono, sampleRate: self.sampleRate))
            }
            guard status == noErr, let newIOProcID else {
                throw CaptureError.coreAudio(operation: "Installing the capture callback", status: status)
            }
            ioProcID = newIOProcID
            status = AudioDeviceStart(aggregateID, newIOProcID)
            guard status == noErr else {
                throw CaptureError.coreAudio(operation: "Starting system audio capture", status: status)
            }
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        lock.lock()
        defer { lock.unlock() }
        if aggregateID != kAudioObjectUnknown, let ioProcID {
            AudioDeviceStop(aggregateID, ioProcID)
            AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
        }
        ioProcID = nil
        if aggregateID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = kAudioObjectUnknown
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = kAudioObjectUnknown
        }
    }

    deinit { stop() }

    private func ownAudioProcessID() -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var pid = getpid()
        var processID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = withUnsafePointer(to: &pid) { pointer in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject),
                &address,
                UInt32(MemoryLayout<pid_t>.size),
                pointer,
                &size,
                &processID
            )
        }
        return status == noErr && processID != kAudioObjectUnknown ? processID : nil
    }

    private func readTapFormat(_ tapID: AudioObjectID) throws -> AudioStreamBasicDescription {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        let status = AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &format)
        guard status == noErr, format.mSampleRate > 0, format.mFormatID == kAudioFormatLinearPCM else {
            throw status == noErr ? CaptureError.invalidFormat : CaptureError.coreAudio(operation: "Reading the tap format", status: status)
        }
        return format
    }
}
