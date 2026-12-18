import AVFoundation
import Testing

func samples(frames: Int = 2400, offset: Int = 0, interleaved: Bool = false,
                     value: (Int, Int) -> Float) throws -> CMSampleBuffer {
    let format = try #require(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000,
                                            channels: 2, interleaved: interleaved))
    let pcm = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)))
    pcm.frameLength = AVAudioFrameCount(frames)
    let pointers = try #require(pcm.floatChannelData)
    for channel in 0..<2 {
        for frame in 0..<frames {
            pointers[channel][frame * pcm.stride] = value(frame, channel)
        }
    }
    var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 48_000),
                                    presentationTimeStamp: CMTime(value: Int64(offset), timescale: 48_000),
                                    decodeTimeStamp: .invalid)
    var result: CMSampleBuffer?
    let status = CMSampleBufferCreate(allocator: kCFAllocatorDefault, dataBuffer: nil,
        dataReady: false, makeDataReadyCallback: nil, refcon: nil,
        formatDescription: format.formatDescription, sampleCount: frames, sampleTimingEntryCount: 1,
        sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &result)
    try #require(status == noErr)
    let buffer = try #require(result)
    let copied = CMSampleBufferSetDataBufferFromAudioBufferList(buffer, blockBufferAllocator: nil,
        blockBufferMemoryAllocator: nil, flags: 0, bufferList: pcm.audioBufferList)
    try #require(copied == noErr)
    try #require(CMSampleBufferSetDataReady(buffer) == noErr)
    return buffer
}

@Test(arguments: [true, false])
func stereoToneHasExpectedRMSAndPeak(interleaved: Bool) throws {
    let buffer = try samples(interleaved: interleaved) { frame, channel in
        // 1 kHz sine at half scale, opposite polarity on each channel.
        let sine = sin(2 * Double.pi * Double(frame) / 48)
        return Float(sine) * (channel == 0 ? 0.5 : -0.5)
    }
    var meter = AudioMeter()
    let reading = try #require(try meter.consume(buffer, now: 10))
    #expect(abs(reading.rms + 9.0309) < 0.01)
    #expect(abs(reading.peak + 6.0206) < 0.01)
    #expect(reading.channels == 2)
    #expect(reading.rate == 48_000)
}

@Test func shortPeakSilenceAndGaps() throws {
    var meter = AudioMeter()
    for i in 0..<5 {
        let block = try samples(frames: 480, offset: i * 480) { frame, channel in
            i == 0 && frame == 1 && channel == 1 ? -1 : 0
        }
        let reading = try meter.consume(block, now: Double(i))
        if i < 4 { #expect(reading == nil) }
        else {
            #expect(reading?.peak == 0)
            #expect(reading?.gaps == 0)
        }
    }
    let silence = try samples(offset: 4800) { _, _ in 0 }
    let reading = try #require(try meter.consume(silence, now: 5))
    #expect(reading.rms == -120)
    #expect(reading.peak == -120)
    #expect(reading.gaps == 1)
}

@Test func rejectsNonFinitePCM() throws {
    var meter = AudioMeter()
    let broken = try samples { _, _ in Float.nan }
    #expect(throws: CaptureFailure.format) { try meter.consume(broken, now: 1) }
}

@MainActor private final class TestAudioSource: AudioSource {
    let name = "Test"
    var handlers: [AudioHandler] = []
    var stops = 0
    var failure: CaptureFailure?
    var delay = false
    var waiting: CheckedContinuation<Void, Never>?

    func start(speech: SpeechBuffer?, _ handler: @escaping AudioHandler) async throws {
        handlers.append(handler)
        if delay { await withCheckedContinuation { waiting = $0 } }
        if let failure { throw failure }
    }

    func stop() async { stops += 1 }

    func publish(_ index: Int, peak: Double) {
        handlers[index](.level(MeterReading(rms: -18, peak: peak, rate: 48_000, channels: 2,
                                             gaps: 0, timestamp: ProcessInfo.processInfo.systemUptime)))
    }
}

@MainActor @Test func pausesReleaseAudioAndDiscardLateEvents() async {
    let monitor = AudioMonitor()
    monitor.setMode(.meter)
    let source = TestAudioSource()
    monitor.choose()
    monitor.selected(.success(source))
    monitor.authorized = true
    #expect(source.handlers.isEmpty)
    monitor.start()
    monitor.start()
    await monitor.waitForTransition()
    #expect(source.handlers.count == 1)
    source.publish(0, peak: -6)
    #expect(monitor.peakHold == -6)
    monitor.togglePause()
    source.publish(0, peak: 0)
    await monitor.waitForTransition()
    #expect(monitor.reading == nil)
    #expect(source.stops == 1)
    monitor.togglePause()
    await monitor.waitForTransition()
    source.handlers[0](.failed(.interrupted))
    source.publish(0, peak: 0)
    #expect(monitor.reading == nil)
    source.publish(1, peak: -12)
    #expect(monitor.peakHold == -12)
    source.handlers[1](.failed(.sourceLost))
    await monitor.waitForTransition()
    #expect(monitor.phase == .failed(.sourceLost))
    #expect(monitor.reading == nil)
    #expect(monitor.source == nil)
    #expect(source.stops == 2)
}

@MainActor @Test func endingDuringStartupStopsThePendingStream() async {
    let monitor = AudioMonitor()
    monitor.setMode(.meter)
    let source = TestAudioSource()
    source.delay = true
    monitor.choose()
    monitor.selected(.success(source))
    monitor.authorized = true
    monitor.start()
    while source.waiting == nil { await Task.yield() }
    monitor.end()
    monitor.start()
    #expect(monitor.phase == .stopping)
    source.waiting?.resume()
    await monitor.waitForTransition()
    #expect(source.handlers.count == 1)
    #expect(source.stops == 1)
    #expect(monitor.phase == .idle)
}

@MainActor @Test func cancellationAndPermissionDenialNeverFallBack() async {
    let monitor = AudioMonitor()
    monitor.setMode(.meter)
    let source = TestAudioSource()
    monitor.choose()
    monitor.end()
    monitor.selected(.success(source))
    monitor.authorized = true
    monitor.start()
    #expect(source.handlers.isEmpty)
    source.failure = .permission
    monitor.choose()
    monitor.selected(.success(source))
    monitor.authorized = true
    monitor.start()
    await monitor.waitForTransition()
    #expect(monitor.phase == .failed(.permission))
    #expect(monitor.source == nil)
    #expect(source.stops == 1)
}

@MainActor @Test func hidingRealCaptureRequiresExplicitChoice() async {
    let model = HearlyModel()
    var hides = 0
    model.hidePanel = { hides += 1 }
    let source = TestAudioSource()
    model.audio.setMode(.meter)
    model.audio.choose()
    model.audio.selected(.success(source))
    model.audio.authorized = true
    model.audio.start()
    await model.audio.waitForTransition()
    model.requestHide()
    #expect(model.confirmHide && hides == 0)
    model.togglePause()
    await model.audio.waitForTransition()
    model.requestHide()
    #expect(hides == 1)
    model.endSession()
    #expect(model.audio.phase == .idle)
}

@MainActor @Test func changingApplicationResetsConsent() async {
    let monitor = AudioMonitor()
    monitor.setMode(.meter)
    let first = TestAudioSource()
    let second = TestAudioSource()
    monitor.choose()
    monitor.selected(.success(first))
    monitor.authorized = true
    monitor.choose()
    monitor.selected(.success(second))
    #expect(!monitor.authorized)
    monitor.start()
    await monitor.waitForTransition()
    #expect(monitor.phase == .ready)
    #expect(first.handlers.isEmpty && second.handlers.isEmpty)
}

@Test func continuousMinuteKeepsAllSamples() throws {
    var meter = AudioMeter()
    var readings = 0
    var last: MeterReading?
    // 6,000 ten-millisecond blocks, with sound in just one of the two channels.
    for i in 0..<6000 {
        let buffer = try samples(frames: 480, offset: i * 480) { _, channel in channel == 0 ? 0.25 : 0 }
        if let value = try meter.consume(buffer, now: Double(i) / 100) {
            readings += 1
            last = value
        }
    }
    #expect(readings == 1200)
    let result = try #require(last)
    #expect(result.gaps == 0)
    #expect(abs(result.rms + 15.0515) < 0.01)
}

@MainActor @Test func systemAudioStartsOnClickWithoutOpeningThePicker() async {
    let monitor = AudioMonitor()
    monitor.setMode(.meter)
    var pickerCount = 0
    monitor.presentPicker = { pickerCount += 1 }
    let system = TestAudioSource()
    #expect(monitor.input == .system)
    #expect(monitor.phase == .idle)
    #expect(monitor.source == nil)
    monitor.startSystem(system)
    monitor.startSystem(system)
    await monitor.waitForTransition()
    #expect(monitor.phase == .listening)
    #expect(system.handlers.count == 1)
    monitor.select(.application)
    monitor.togglePause()
    await monitor.waitForTransition()
    #expect(system.stops == 1)
    monitor.togglePause()
    await monitor.waitForTransition()
    #expect(system.handlers.count == 2)
    #expect(pickerCount == 0)
    monitor.end()
    await monitor.waitForTransition()
    #expect(system.stops == 2)
    #expect(monitor.source == nil)
    #expect(monitor.input == .system)
}

@MainActor @Test func optionalModesNeverStartGlobalCaptureByAccident() async {
    let monitor = AudioMonitor()
    monitor.setMode(.meter)
    let system = TestAudioSource()
    monitor.select(.application)
    #expect(monitor.phase == .choosing)
    monitor.selected(nil)
    monitor.startSystem(system)
    #expect(monitor.input == .application)
    monitor.select(.simulation)
    monitor.startSystem(system)
    await monitor.waitForTransition()
    #expect(system.handlers.isEmpty)
    #expect(monitor.phase == .idle)
    monitor.select(.system)
    #expect(monitor.source == nil)
    system.failure = .permission
    monitor.startSystem(system)
    await monitor.waitForTransition()
    #expect(monitor.phase == .failed(.permission))
    #expect(monitor.source == nil)
    #expect(system.stops == 1)
}

@Test(arguments: [44100, 48000])
func globalStereoCallbackMeasuresBothChannels(rate: Int) throws {
    let output = TapOutput(rate: Double(rate))
    let frames = rate / 20
    let buffer = try samples(frames: frames, interleaved: true) { _, channel in
        channel == 0 ? 0.5 : -0.5
    }
    for index in 0..<2 {
        try buffer.withAudioBufferList { list, _ in
            output.consume(UnsafePointer(list.unsafeMutablePointer), sampleTime: Double(index * frames),
                           now: Double(index + 1))
        }
    }
    guard case .level(let reading) = output.take() else {
        Issue.record("Expected a reading from the global audio callback")
        return
    }
    #expect(reading.rate == rate)
    #expect(reading.channels == 2)
    #expect(abs(reading.rms + 6.0206) < 0.01)
    #expect(reading.timestamp == 2)
    #expect(reading.gaps == 0)
    #expect(output.take() == nil)
}

@Test(arguments: [24_000, 44_100, 48_000, 96_000, 192_000])
func convertsStereoToStreamingMonoPCM16(rate: Int) async throws {
    let buffer = SpeechBuffer()
    let output = TapOutput(rate: Double(rate), speech: buffer)
    let encoder = SpeechEncoder()
    let tone = try samples(frames: rate / 20, interleaved: rate == 44_100) { frame, channel in
        Float(sin(2 * Double.pi * 1_000 * Double(frame) / Double(rate))) * (channel == 0 ? 0.5 : -0.5)
    }
    var data = Data()
    for i in 0..<20 {
        let now = Double(i) / 20
        try tone.withAudioBufferList { list, _ in
            output.consume(UnsafePointer(list.unsafeMutablePointer), sampleTime: now * Double(rate), now: now)
        }
        let packet = try await encoder.next(from: buffer, now: now)
        data.append(packet.audio)
        #expect(!packet.commit)
    }
    // Allow converter priming while checking duration, frequency and polarity cancellation.
    #expect((47_600...48_000).contains(data.count))
    let mono = data.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
    #expect((15_000...18_000).contains(Int(mono.max() ?? 0)))
    let crossings = zip(mono, mono.dropFirst()).filter { $0 <= 0 && $1 > 0 }.count
    #expect((990...1_005).contains(crossings))
    let end = try await encoder.next(from: buffer, now: 1.65)
    #expect(end.commit)
    #expect(end.audio.isEmpty)
}

@Test func speechQueueRefusesStaleSamples() throws {
    let speech = SpeechBuffer()
    var meter = AudioMeter()
    _ = try meter.consume(samples { _, _ in 0.25 }, now: 2, speech: speech)
    var block = SpeechBuffer.Block()
    #expect(throws: CaptureFailure.backlog) { try speech.drain(into: &block, now: 3.2) }
}

@MainActor @Test func sleepPausesAndNeverRestartsWithoutUserAction() async {
    let monitor = AudioMonitor()
    monitor.setMode(.meter)
    let source = TestAudioSource()
    monitor.startSystem(source)
    await monitor.waitForTransition()
    monitor.prepareForSleep()
    await monitor.waitForTransition()
    source.publish(0, peak: 0)
    #expect(monitor.phase == .paused && source.handlers.count == 1 && source.stops == 1)
    #expect(monitor.reading == nil && !monitor.mayBeCapturing)
    source.delay = true
    monitor.togglePause()
    while source.waiting == nil { await Task.yield() }
    monitor.prepareForSleep()
    source.waiting?.resume()
    await monitor.waitForTransition()
    #expect(monitor.phase == .idle && source.stops == 2 && monitor.source == nil)
}

@Test func missingAudioGetsBoundedSilenceOnlyAfterInput() {
    var silence = SpeechSilence()
    let samples: [(Bool, Double)] = [(false, 0), (true, 1), (false, 1.08), (false, 1.12),
                                     (true, 2), (false, 4), (false, 4.5)]
    let padding = samples.map { silence.shouldPad(hasInput: $0.0, now: $0.1) }
    #expect(padding == [false, false, false, true, false, true, false])
}

@Test func pollingLevelsConcurrentlyKeepsSpeechFrames() async throws {
    let speech = SpeechBuffer()
    let output = TapOutput(rate: 48_000, speech: speech)
    let poller = Task.detached {
        while !Task.isCancelled {
            for _ in 0..<100 { _ = output.take() }
            await Task.yield()
        }
    }
    defer { poller.cancel() }
    let tone = try samples(frames: 480) { _, _ in 0.1 }
    var block = SpeechBuffer.Block()
    var total = 0
    try tone.withAudioBufferList { list, _ in
        for i in 0..<20_000 {
            let now = Double(i) / 100
            output.consume(UnsafePointer(list.unsafeMutablePointer), sampleTime: Double(i * 480), now: now)
            if i % 4 == 3 {
                try speech.drain(into: &block, now: now)
                total += block.frames
            }
        }
    }
    #expect(total == 9_600_000)
}

@Test func acceleratedFortyFiveMinuteTapKeepsFrameOrder() throws {
    let speech = SpeechBuffer()
    let output = TapOutput(rate: 48_000, speech: speech)
    let tone = try samples(frames: 480, interleaved: true) { _, _ in 0.25 }
    var block = SpeechBuffer.Block()
    var received = 0
    var gaps = -1
    let packets = 45 * 60 * 100
    try tone.withAudioBufferList { list, _ in
        let samples = try #require(list[0].mData?.assumingMemoryBound(to: Float.self))
        for index in 0..<packets {
            let now = Double(index) / 100
            samples[0] = Float(index) / Float(packets)
            samples[1] = samples[0]
            output.consume(UnsafePointer(list.unsafeMutablePointer), sampleTime: Double(index * 480), now: now)
            if case .level(let value) = output.take() { gaps = value.gaps }
            guard index % 2 == 1 else { continue }
            try speech.drain(into: &block, now: now)
            guard block.frames == 960, block.samples[0] == Float(index - 1) / Float(packets),
                  block.samples[480] == Float(index) / Float(packets) else {
                Issue.record("Out of order PCM at packet \(index)")
                return
            }
            received += block.frames
        }
    }
    #expect(gaps == 0 && received == 129_600_000)
}

@Test func silencePreservesOnlyShortLeadAndCommitsOnce() {
    var detector = TurnDetector()
    let silence = Data(count: 2_400)
    for i in 0..<30 {
        let packet = detector.process(silence, voiced: false, now: Double(i) * 0.05)
        #expect(packet.audio.isEmpty && !packet.commit)
    }
    let start = detector.process(Data(repeating: 1, count: 2_400), voiced: true, now: 1.5)
    #expect(start.audio.count == 12_000)
    var commits = 0
    for i in 1...30 {
        if detector.process(silence, voiced: false, now: 1.5 + Double(i) * 0.05).commit { commits += 1 }
    }
    #expect(commits == 1)
}
