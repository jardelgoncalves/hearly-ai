import Accelerate
import CoreMedia
import Foundation

struct MeterReading: Equatable, Sendable {
    let rms: Double
    let peak: Double
    let rate: Int
    let channels: Int
    let gaps: Int
    let timestamp: TimeInterval

    static func decibels(_ amplitude: Double) -> Double {
        20 * log10(max(0.000_001, amplitude))
    }
}

/// Runs only on the stream's serial output queue. Retains statistics, never PCM.
struct AudioMeter {
    private var energy = 0.0
    private var count = 0
    private var peak = 0.0
    private var expectedTime: Double?
    private var gaps = 0

    mutating func consume(_ buffer: CMSampleBuffer, now: TimeInterval, speech: SpeechBuffer? = nil) throws -> MeterReading? {
        guard buffer.isValid, buffer.dataReadiness == .ready, buffer.numSamples > 0,
              let format = buffer.formatDescription?.audioStreamBasicDescription,
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mBitsPerChannel == 32, format.mSampleRate > 0,
              format.mChannelsPerFrame > 0 else { throw CaptureFailure.format }

        return try buffer.withAudioBufferList { list, _ in
            try consume(list, rate: format.mSampleRate, time: buffer.presentationTimeStamp.seconds,
                        now: now, expectedFrames: buffer.numSamples, expectedChannels: Int(format.mChannelsPerFrame), speech: speech)
        }
    }

    /// Borrowed Float32 PCM, planar or interleaved. The pointers never leave this call.
    mutating func consume(_ list: UnsafeMutableAudioBufferListPointer, rate: Double,
                          time: Double, now: TimeInterval, expectedFrames: Int? = nil,
                          expectedChannels: Int = 2, speech: SpeechBuffer? = nil) throws -> MeterReading? {
        guard rate.isFinite, rate > 0, let first = list.first, first.mNumberChannels > 0 else {
            throw CaptureFailure.format
        }
        let frames = Int(first.mDataByteSize) / (Int(first.mNumberChannels) * MemoryLayout<Float>.stride)
        guard frames > 0, expectedFrames == nil || frames == expectedFrames else { throw CaptureFailure.format }
        var channels = 0
        var blockEnergy = 0.0
        var blockPeak = 0.0
        for block in list {
            let n = frames * Int(block.mNumberChannels)
            guard n > 0, let data = block.mData,
                  Int(block.mDataByteSize) == n * MemoryLayout<Float>.stride else {
                throw CaptureFailure.format
            }
            let samples = data.assumingMemoryBound(to: Float.self)
            var power: Float = 0
            var maximum: Float = 0
            vDSP_svesq(samples, 1, &power, vDSP_Length(n))
            vDSP_maxmgv(samples, 1, &maximum, vDSP_Length(n))
            guard power.isFinite, maximum.isFinite else { throw CaptureFailure.format }
            blockEnergy += Double(power)
            blockPeak = max(blockPeak, Double(maximum))
            channels += Int(block.mNumberChannels)
        }
        guard channels == expectedChannels else { throw CaptureFailure.format }
        try speech?.push(list, frames: frames, rate: rate, now: now)
        if time.isFinite {
            if let expectedTime, abs(time - expectedTime) > 0.005 { gaps += 1 }
            expectedTime = time + Double(frames) / rate
        }
        energy += blockEnergy
        peak = max(peak, blockPeak)
        count += frames * channels
        // Aggregate all channels before converting to dB. Opposite phases must not cancel.
        guard Double(count) >= rate * Double(channels) * 0.05 else { return nil }
        let reading = MeterReading(rms: MeterReading.decibels(sqrt(energy / Double(count))),
                                   peak: MeterReading.decibels(peak), rate: Int(rate),
                                   channels: channels, gaps: gaps, timestamp: now)
        count = 0
        energy = 0
        peak = 0
        return reading
    }
}
