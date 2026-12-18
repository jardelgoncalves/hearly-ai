import Accelerate
import AVFoundation
import Synchronization
import Speech

/// Single producer. Swap preallocated storage with the encoder, never wait on the audio thread.
final class SpeechBuffer: Sendable {
    struct Block {
        var samples = [Float](repeating: 0, count: 192_000)
        var frames = 0
        var rate = 0.0
        var since = 0.0
        var overrun = false
    }

    // The single consumer switches the producer to the other slot *before*
    // locking the old one. A callback racing that switch retries on the new slot.
    private final class Slot: Sendable { let storage = Mutex(Block()) }
    private let slots = [Slot(), Slot()]
    private let active = Atomic<Int>(0)
    private let missed = Atomic<Bool>(false)

    // The meter has already validated buffer sizes, formats and finite samples.
    func push(_ list: UnsafeMutableAudioBufferListPointer, frames: Int, rate: Double, now: Double) throws {
        guard (8_000...192_000).contains(rate), (1...2).contains(list.count),
              let left = list[0].mData?.assumingMemoryBound(to: Float.self) else { throw CaptureFailure.format }
        let stride = Int(list[0].mNumberChannels)
        let right = list.count == 2 ? list[1].mData?.assumingMemoryBound(to: Float.self)
            : (stride == 2 ? left + 1 : nil)
        for _ in 0..<3 {
            let index = active.load(ordering: .acquiring)
            let written = slots[index].storage.withLockIfAvailable { block -> Bool in
                guard active.load(ordering: .acquiring) == index else { return false }
                append(&block, left: left, right: right, stride: stride, frames: frames, rate: rate, now: now)
                return true
            }
            if written == true { return }
        }
        missed.store(true, ordering: .releasing)
    }

    private func append(_ block: inout Block, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>?,
                        stride: Int, frames: Int, rate: Double, now: Double) {
        if block.frames == 0 { block.since = now; block.rate = rate }
        guard block.rate == rate, block.frames + frames <= Int(rate) else {
            block.overrun = true
            return
        }
        block.samples.withUnsafeMutableBufferPointer { samples in
            let destination = samples.baseAddress! + block.frames
            guard let right else { destination.update(from: left, count: frames); return }
            let length = vDSP_Length(frames)
            let step = vDSP_Stride(stride)
            vDSP_vadd(left, step, right, step, destination, 1, length)
            var sum: Float = 0, first: Float = 0
            vDSP_svesq(destination, 1, &sum, length)
            vDSP_svesq(left, step, &first, length)
            if sum < first * 0.1 {
                // A nearly inverted second channel would otherwise erase the speech.
                for i in 0..<frames { destination[i] = left[i * stride] }
            } else {
                var half: Float = 0.5
                vDSP_vsmul(destination, 1, &half, destination, 1, length)
            }
        }
        block.frames += frames
    }

    func drain(into block: inout Block, now: Double) throws {
        block.frames = 0
        block.overrun = false
        let index = active.load(ordering: .relaxed)
        active.store(1 - index, ordering: .releasing)
        slots[index].storage.withLock { swap(&$0, &block) }
        if missed.exchange(false, ordering: .acquiring) || block.overrun || (block.frames > 0 && now - block.since > 1) {
            throw CaptureFailure.backlog
        }
    }
}

struct SpeechPacket: Sendable {
    var audio = Data()
    var commit = false
}

/// Keep 200 ms before speech, skip long silences and finish a turn after a pause.
struct TurnDetector {
    private var leading = Data()
    private var sent = 0
    private var quiet = 0
    private var lastVoice = 0.0
    private static let bytesPerSecond = 48_000

    mutating func process(_ pcm: Data, voiced: Bool, now: Double) -> SpeechPacket {
        let second = Self.bytesPerSecond
        if !voiced && sent == 0 {
            leading.append(pcm)
            if leading.count > second / 5 { leading.removeFirst(leading.count - second / 5) }
            return SpeechPacket()
        }
        var packet = SpeechPacket(audio: leading)
        leading = Data()
        packet.audio.append(pcm)
        sent += packet.audio.count
        if voiced { lastVoice = now; quiet = 0 } else { quiet += pcm.count }
        if sent >= 20 * second || quiet >= second * 3 / 5 || now - lastVoice >= 0.6 {
            // ScreenCaptureKit can stop delivering buffers when an app goes silent.
            let padding = max(0, second / 5 - sent)
            if padding > 0 { packet.audio.append(Data(count: padding)) }
            packet.commit = true
            sent = 0
            quiet = 0
        }
        return packet
    }
}

/// Some sources stop producing frames between utterances. Supply a short
/// tail of silence, letting SpeechAnalyzer choose its own phrase boundaries.
struct SpeechSilence {
    private var lastInput: Double?

    mutating func shouldPad(hasInput: Bool, now: Double) -> Bool {
        if hasInput { lastInput = now }
        guard let lastInput else { return false }
        return now - lastInput > 0.10 && now - lastInput < 2.5
    }
}

/// One continuous sample-rate converter per stream, isolated from the UI and HAL.
actor SpeechEncoder {
    private var block = SpeechBuffer.Block()
    private var converter: AVAudioConverter?
    private var detector = TurnDetector()

    func next(from buffer: SpeechBuffer, now: Double = ProcessInfo.processInfo.systemUptime) throws -> SpeechPacket {
        guard let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 24_000,
                                         channels: 1, interleaved: true) else { throw CaptureFailure.format }
        guard let (output, rms) = try convert(buffer, to: target, now: now) else {
            return detector.process(Data(), voiced: false, now: now)
        }
        guard let data = output.int16ChannelData else { throw CaptureFailure.format }
        let pcm = Data(bytes: data[0], count: Int(output.frameLength) * 2)
        return detector.process(pcm, voiced: rms > 0.002, now: now)
    }

    private var silence = SpeechSilence()

    // Keep the entire pump on the encoder actor, independent of panel rendering.
    @available(macOS 26, *)
    func streamApple(_ buffer: SpeechBuffer, format: AVAudioFormat,
                     into continuation: AsyncStream<AnalyzerInput>.Continuation) async throws {
        let interval = Duration.milliseconds(20)
        var deadline = ContinuousClock.now
        while !Task.isCancelled {
            deadline += interval
            if deadline <= .now { deadline = .now + interval }
            try await Task.sleep(until: deadline, tolerance: .milliseconds(2), clock: .continuous)
            let now = ProcessInfo.processInfo.systemUptime
            let frame = try appleInput(from: buffer, format: format, now: now)
            try Task.checkCancellation()
            if let frame {
                switch continuation.yield(frame) {
                case .enqueued: break
                case .dropped: throw CaptureFailure.backlog
                default: throw CaptureFailure.appleSpeech
                }
            }
        }
    }

    @available(macOS 26, *)
    private func appleInput(from buffer: SpeechBuffer, format: AVAudioFormat,
                            now: Double) throws -> AnalyzerInput? {
        let converted = try convert(buffer, to: format, now: now)
        let pad = silence.shouldPad(hasInput: converted != nil, now: now)
        if let (output, _) = converted {
            return output.frameLength > 0 ? AnalyzerInput(buffer: output) : nil
        }
        guard pad, let silence = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: UInt32(format.sampleRate * 0.02))
        else { return nil }
        silence.frameLength = silence.frameCapacity
        for plane in UnsafeMutableAudioBufferListPointer(silence.mutableAudioBufferList) {
            if let bytes = plane.mData { memset(bytes, 0, Int(plane.mDataByteSize)) }
        }
        return AnalyzerInput(buffer: silence)
    }

    private func convert(_ buffer: SpeechBuffer, to target: AVAudioFormat,
                         now: Double) throws -> (AVAudioPCMBuffer, Float)? {
        try buffer.drain(into: &block, now: now)
        guard block.frames > 0 else { return nil }
        if converter?.inputFormat.sampleRate != block.rate || converter?.outputFormat != target {
            guard let source = AVAudioFormat(standardFormatWithSampleRate: block.rate, channels: 1)
            else { throw CaptureFailure.format }
            converter = AVAudioConverter(from: source, to: target)
            converter?.sampleRateConverterQuality = AVAudioQuality.high.rawValue
        }
        guard let converter,
              let input = AVAudioPCMBuffer(pcmFormat: converter.inputFormat, frameCapacity: UInt32(block.frames)),
              let output = AVAudioPCMBuffer(pcmFormat: converter.outputFormat,
                                             frameCapacity: UInt32(ceil(Double(block.frames) * target.sampleRate / block.rate)) + 512)
        else { throw CaptureFailure.format }
        input.frameLength = input.frameCapacity
        input.floatChannelData![0].update(from: block.samples, count: block.frames)
        var rms: Float = 0
        vDSP_rmsqv(input.floatChannelData![0], 1, &rms, vDSP_Length(block.frames))
        // The converter may request fewer packets than the captured block contains.
        // Supplying the entire block on that call can silently drop its tail.
        var offset: AVAudioFrameCount = 0
        let result = converter.convert(to: output, error: nil) { requested, status in
            let count = min(requested, input.frameLength - offset)
            guard count > 0 else { status.pointee = .noDataNow; return nil }
            guard let part = AVAudioPCMBuffer(pcmFormat: input.format, frameCapacity: count) else {
                status.pointee = .noDataNow
                return nil
            }
            part.frameLength = count
            part.floatChannelData![0].update(from: input.floatChannelData![0] + Int(offset), count: Int(count))
            offset += count
            status.pointee = .haveData
            return part
        }
        guard result != .error, offset == input.frameLength else { throw CaptureFailure.format }
        return (output, rms)
    }
}
