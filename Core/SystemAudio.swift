import CoreAudio
import Foundation
import Synchronization

/// Only the selected source is started. Creating this object never opens an audio device.
@MainActor
final class SystemAudio: AudioSource {
    let name = "Áudio do Mac"
    private let tap = SystemTap()
    private var updates: Task<Void, Never>?

    func start(speech: SpeechBuffer?, _ handler: @escaping AudioHandler) async throws {
        let output = try await tap.start(speech: speech)
        updates = Task {
            while !Task.isCancelled {
                if let event = output.take() { handler(event) }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }

    func stop() async {
        updates?.cancel()
        updates = nil
        await tap.stop()
    }
}

/// The audio thread never waits for UI work. Keep only the most recent measurement.
final class TapOutput: Sendable {
    // Only the serial HAL queue touches the meter. Polling the latest reading
    // must never contend with the part of consume that forwards PCM to speech.
    private let meter = Mutex(AudioMeter())
    private let pending = Mutex<MeterReading?>(nil)
    private let invalid = Atomic<Bool>(false)
    private let rate: Double

    private let speech: SpeechBuffer?

    init(rate: Double, speech: SpeechBuffer? = nil) {
        self.rate = rate
        self.speech = speech
    }

    func consume(_ input: UnsafePointer<AudioBufferList>, sampleTime: Double, now: TimeInterval) {
        let list = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let first = list.first, first.mDataByteSize > 0, !invalid.load(ordering: .relaxed) else { return }
        meter.withLock { meter in
            do {
                if let value = try meter.consume(list, rate: rate, time: sampleTime / rate, now: now, speech: speech) {
                    pending.withLockIfAvailable { $0 = value }
                }
            } catch {
                invalid.store(true, ordering: .releasing)
            }
        }
    }

    func take() -> AudioEvent? {
        if invalid.load(ordering: .acquiring) { return .failed(.format) }
        return pending.withLock { value in
            defer { value = nil }
            return value.map(AudioEvent.level)
        }
    }
}

/// Keep potentially blocking HAL setup and teardown off the main actor.
private actor SystemTap {
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProc: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "local.hearly.system-audio", qos: .userInitiated)

    func start(speech: SpeechBuffer?) throws -> TapOutput {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.name = "Hearly"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        do {
            try check(AudioHardwareCreateProcessTap(description, &tapID))
            var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat,
                                                     mScope: kAudioObjectPropertyScopeGlobal,
                                                     mElement: kAudioObjectPropertyElementMain)
            var format = AudioStreamBasicDescription()
            var bytes = UInt32(MemoryLayout.size(ofValue: format))
            try check(AudioObjectGetPropertyData(tapID, &address, 0, nil, &bytes, &format))
            guard format.mFormatID == kAudioFormatLinearPCM,
                  format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
                  format.mBitsPerChannel == 32, format.mChannelsPerFrame == 2,
                  format.mSampleRate > 0 else { throw CaptureFailure.format }

            let config: [String: Any] = [
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceNameKey: "Hearly",
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceTapAutoStartKey: true,
                kAudioAggregateDeviceTapListKey: [[
                    kAudioSubTapUIDKey: description.uuid.uuidString,
                    kAudioSubTapDriftCompensationKey: true
                ]]
            ]
            try check(AudioHardwareCreateAggregateDevice(config as CFDictionary, &deviceID))
            let output = TapOutput(rate: format.mSampleRate, speech: speech)
            try check(AudioDeviceCreateIOProcIDWithBlock(&ioProc, deviceID, queue) { @Sendable _, input, time, _, _ in
                let stamp = time.pointee
                let frames = stamp.mFlags.contains(.sampleTimeValid) ? stamp.mSampleTime : Double.nan
                output.consume(input, sampleTime: frames, now: ProcessInfo.processInfo.systemUptime)
            })
            guard let ioProc else { throw CaptureFailure.start }
            try check(AudioDeviceStart(deviceID, ioProc))
            return output
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        if let ioProc {
            AudioDeviceStop(deviceID, ioProc)
            AudioDeviceDestroyIOProcID(deviceID, ioProc)
            self.ioProc = nil
        }
        if deviceID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(deviceID)
            deviceID = kAudioObjectUnknown
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = kAudioObjectUnknown
        }
    }

    private func check(_ status: OSStatus) throws {
        if status == kAudioDevicePermissionsError { throw CaptureFailure.permission }
        guard status == noErr else { throw CaptureFailure.start }
    }
}
