import Foundation
import Testing

private func event(_ json: String) throws -> RealtimeEvent {
    try JSONDecoder().decode(RealtimeEvent.self, from: Data(json.utf8))
}

@Test func partialsBecomeOneFinalTurnInCommitOrder() throws {
    var text = Transcript()
    let first = try event(#"{"type":"conversation.item.input_audio_transcription.delta","item_id":"a","delta":"Tell"}"#)
    text.apply(first)
    text.apply(try event(#"{"type":"conversation.item.input_audio_transcription.delta","item_id":"a","delta":" me"}"#))
    #expect(text.turns.map(\.text) == ["Tell me"])
    text.apply(try event(#"{"type":"input_audio_buffer.committed","item_id":"a"}"#))
    text.apply(try event(#"{"type":"input_audio_buffer.committed","item_id":"b"}"#))
    text.apply(try event(#"{"type":"conversation.item.input_audio_transcription.completed","item_id":"b","transcript":"Why?"}"#))
    let final = try event(#"{"type":"conversation.item.input_audio_transcription.completed","item_id":"a","transcript":"Tell me more."}"#)
    text.apply(final)
    text.apply(final)
    text.apply(first)
    #expect(text.turns.map(\.text) == ["Tell me more.", "Why?"])
    #expect(text.turns.map(\.final) == [true, true])
}

@MainActor private final class FakeSocket: RealtimeSocket {
    var sent = [String]()
    var closed = false
    var queue = [Data]()
    var waiting: CheckedContinuation<Data, Error>?

    init(response: String? = #"{"type":"session.updated"}"#) {
        if let response { push(response) }
    }

    func open() {}
    func ping() async throws {}
    func send(_ text: String) async throws { sent.append(text) }
    func receive() async throws -> Data {
        if closed { throw CaptureFailure.network }
        if !queue.isEmpty { return queue.removeFirst() }
        return try await withCheckedThrowingContinuation { waiting = $0 }
    }

    func push(_ json: String) {
        let data = Data(json.utf8)
        if let waiting { self.waiting = nil; waiting.resume(returning: data) }
        else { queue.append(data) }
    }

    func close() {
        closed = true
        waiting?.resume(throwing: CaptureFailure.network)
        waiting = nil
    }
}

@MainActor private final class FixtureSource: AudioSource {
    let name = "Test"
    var buffers = [SpeechBuffer]()
    var starts = 0
    var stops = 0

    func start(speech: SpeechBuffer?, _ handler: @escaping AudioHandler) async throws {
        starts += 1
        if let speech { buffers.append(speech) }
    }

    func stop() async { stops += 1 }
}

@MainActor private func eventually(_ condition: () -> Bool) async throws {
    for _ in 0..<200 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    try #require(condition())
}

@MainActor @Test func localModeDoesNotOpenSocketOrBufferPCM() async {
    let monitor = AudioMonitor()
    let source = FixtureSource()
    monitor.setMode(.meter)
    monitor.makeSocket = { Issue.record("Unexpected connection"); throw CaptureFailure.network }
    monitor.startSystem(source)
    await monitor.waitForTransition()
    monitor.setMode(.openAI)
    #expect(monitor.phase == .listening && monitor.mode != .openAI)
    #expect(source.buffers.isEmpty)
    monitor.end()
    await monitor.waitForTransition()
}

@MainActor @Test func handshakeCancellationNeverOpensTheAudioDevice() async throws {
    let monitor = AudioMonitor()
    let socket = FakeSocket(response: nil)
    let source = FixtureSource()
    monitor.makeSocket = { socket }
    monitor.setMode(.openAI)
    monitor.startSystem(source)
    try await eventually { socket.waiting != nil }
    monitor.end()
    await monitor.waitForTransition()
    #expect(socket.closed && source.starts == 0)
    #expect(monitor.phase == .idle && monitor.mode != .openAI)
}

@MainActor @Test(arguments: ["invalid_api_key", "insufficient_quota"])
func providerRefusalStopsBeforeCapture(code: String) async {
    let monitor = AudioMonitor()
    let source = FixtureSource()
    let socket = FakeSocket(response: #"{"type":"error","error":{"code":"\#(code)","message":"private detail"}}"#)
    monitor.makeSocket = { socket }
    monitor.setMode(.openAI)
    monitor.startSystem(source)
    await monitor.waitForTransition()
    #expect(monitor.phase == .failed(code == "invalid_api_key" ? .invalidKey : .quota))
    #expect(socket.closed && socket.sent.count == 1 && source.starts == 0)
    #expect(!monitor.canReconnect)
}

@MainActor @Test func pauseAndNetworkLossRequireFreshAudioAndExplicitRestart() async throws {
    let monitor = AudioMonitor()
    let source = FixtureSource()
    let sockets = [FakeSocket(), FakeSocket(), FakeSocket()]
    var attempts = 0
    monitor.makeSocket = { defer { attempts += 1 }; return sockets[attempts] }
    monitor.choose()
    monitor.selected(.success(source))
    monitor.authorized = true
    monitor.setMode(.openAI)
    monitor.start()
    #expect(monitor.phase == .ready && attempts == 0)
    monitor.authorized = true
    monitor.start()
    await monitor.waitForTransition()
    let first = sockets[0]
    let config = try #require(try JSONSerialization.jsonObject(with: Data(first.sent[0].utf8)) as? [String: Any])
    #expect(Set(config.keys) == ["type", "session"])
    let session = try #require(config["session"] as? [String: Any])
    let audio = try #require(session["audio"] as? [String: Any])
    let input = try #require(audio["input"] as? [String: Any])
    #expect(input["turn_detection"] is NSNull)
    #expect((input["transcription"] as? [String: String])?["language"] == "en")
    #expect((input["format"] as? [String: Any])?["rate"] as? Int == 24_000)
    first.push(#"{"type":"conversation.item.input_audio_transcription.completed","item_id":"a","transcript":"Hello."}"#)
    first.push(#"{"type":"conversation.item.input_audio_transcription.delta","item_id":"b","delta":"Next"}"#)
    try await eventually { monitor.transcript.turns.count == 2 }
    monitor.togglePause()
    await monitor.waitForTransition()
    #expect(first.closed && source.stops == 1)
    #expect(monitor.transcript.turns.map(\.text) == ["Hello."])
    monitor.togglePause()
    await monitor.waitForTransition()
    #expect(source.buffers.count == 2)
    sockets[1].close()
    try await eventually { monitor.canReconnect }
    #expect(attempts == 2 && source.stops == 2)
    monitor.reconnect()
    await monitor.waitForTransition()
    #expect(attempts == 3)
    #expect(Set(source.buffers.map(ObjectIdentifier.init)).count == 3)
    #expect(sockets[2].sent == [RealtimeClient.configuration])
    monitor.end()
    await monitor.waitForTransition()
    #expect(sockets[2].closed && monitor.mode != .openAI && monitor.transcript.turns.isEmpty)
}

@MainActor @Test func transportSendsPCMAndOnlyCommitsAfterVoice() async throws {
    let monitor = AudioMonitor()
    let source = FixtureSource()
    let socket = FakeSocket()
    monitor.makeSocket = { socket }
    monitor.setMode(.openAI)
    monitor.startSystem(source)
    await monitor.waitForTransition()
    defer { monitor.end() }
    let buffer = try #require(source.buffers.first)
    var meter = AudioMeter()
    let tone = try samples(frames: 12_000) { i, _ in Float(sin(Double(i) * Double.pi / 24)) * 0.25 }
    _ = try meter.consume(tone, now: ProcessInfo.processInfo.systemUptime, speech: buffer)
    try await eventually { socket.sent.count >= 3 }
    let sent = try #require(try JSONSerialization.jsonObject(with: Data(socket.sent[1].utf8)) as? [String: String])
    #expect(Set(sent.keys) == ["type", "audio"])
    #expect(sent["type"] == "input_audio_buffer.append")
    let pcm = try #require(Data(base64Encoded: sent["audio"] ?? ""))
    #expect((11_600...12_000).contains(pcm.count))
    #expect(socket.sent.last == #"{"type":"input_audio_buffer.commit"}"#)
}

@Test func longSessionExportIncludesEarlySpeechWithoutExpandingLiveContext() throws {
    var t = Transcript()
    #expect(TranscriptExport(t) == nil)
    for index in 1...130 {
        t.replacePartial("Trecho \(index).", final: true)
    }
    #expect(t.turns.count == 60 && t.turns.first?.text == "Trecho 71.")
    let export = try #require(TranscriptExport(t))
    #expect(export.count == 130 && !export.hasPartial)
    #expect(export.text.hasPrefix("Trecho 1.\n\n") && export.text.hasSuffix("Trecho 130.\n"))
}

@Test func cloudExportReplacesOldPartialInPlace() throws {
    var t = Transcript()
    t.apply(try event(#"{"type":"conversation.item.input_audio_transcription.delta","item_id":"first","delta":"Draft"}"#))
    for index in 1...62 {
        t.apply(RealtimeEvent(type: RealtimeEvent.completed, item_id: String(index), delta: nil,
                              transcript: "Final", error: nil))
    }
    t.apply(try event(#"{"type":"conversation.item.input_audio_transcription.completed","item_id":"first","transcript":"Start"}"#))
    let export = try #require(TranscriptExport(t))
    #expect(export.count == 63 && export.text.hasPrefix("Start\n\n") && !export.hasPartial)
}

@Test func transcriptWritesUTF8WithoutOverwritingExistingFiles() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: folder) }
    var t = Transcript()
    t.replacePartial("What’s your experience in São Paulo?", final: true)
    let export = try #require(TranscriptExport(t))
    let first = try export.save(in: folder)
    let second = try export.save(in: folder)
    #expect(first != second && first.pathExtension == "txt" && second.pathExtension == "txt")
    let text = try String(contentsOf: first, encoding: .utf8)
    #expect(text == "What’s your experience in São Paulo?\n")
    #expect(throws: (any Error).self) { try export.save(in: first) }
}
