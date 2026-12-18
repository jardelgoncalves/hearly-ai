import Foundation

@MainActor protocol RealtimeSocket: AnyObject {
    func open()
    func send(_ text: String) async throws
    func receive() async throws -> Data
    func ping() async throws
    func close()
}

@MainActor final class OpenAISocket: RealtimeSocket {
    private let session: URLSession
    private let task: URLSessionWebSocketTask

    init(key: String) {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        session = URLSession(configuration: config)
        var request = URLRequest(url: URL(string: "wss://api.openai.com/v1/realtime?intent=transcription")!)
        request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        task = session.webSocketTask(with: request)
    }

    func open() { task.resume() }

    func send(_ text: String) async throws {
        do { try await task.send(.string(text)) }
        catch { throw failure }
    }

    func receive() async throws -> Data {
        do {
            switch try await task.receive() {
            case .string(let text): return Data(text.utf8)
            case .data(let bytes): return bytes
            @unknown default: throw CaptureFailure.provider
            }
        } catch { throw failure }
    }

    private var failure: CaptureFailure {
        switch (task.response as? HTTPURLResponse)?.statusCode {
        case 401, 403: .invalidKey
        case 429: .quota
        default: .network
        }
    }

    func ping() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            task.sendPing { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            }
        }
    }
    func close() {
        task.cancel(with: .goingAway, reason: nil)
        session.invalidateAndCancel()
    }
}

/// Single-use connection. A resume or manual retry always gets a fresh socket and PCM queue.
@MainActor final class RealtimeClient {
    static let configuration = """
    {"type":"session.update","session":{"type":"transcription","audio":{"input":{
    "format":{"type":"audio/pcm","rate":24000},
    "transcription":{"model":"gpt-live-transcribe","language":"en","delay":"low"},
    "turn_detection":null}}}}
    """
    let buffer = SpeechBuffer()
    private let socket: any RealtimeSocket
    private var tasks: [Task<Void, Never>] = []
    private var closed = false
    private var timeout: Task<Void, Never>?
    private var onFailure: (CaptureFailure) -> Void = { _ in }

    init(socket: any RealtimeSocket) { self.socket = socket }

    func start(onEvent: @escaping (RealtimeEvent) -> Void,
               onFailure: @escaping (CaptureFailure) -> Void) async throws {
        self.onFailure = onFailure
        socket.open()
        deadline(seconds: 12)
        try await socket.send(Self.configuration)
        while !closed {
            let event = try await read()
            if event.type == "session.updated" { break }
        }
        timeout?.cancel()
        guard !closed else { throw CancellationError() }

        run {
            while !self.closed {
                let event = try await self.read()
                switch event.type {
                case RealtimeEvent.committed, RealtimeEvent.partial, RealtimeEvent.completed:
                    onEvent(event)
                default: break
                }
            }
        }
        run {
            let encoder = SpeechEncoder()
            while !self.closed {
                try await Task.sleep(for: .milliseconds(40))
                let packet = try await encoder.next(from: self.buffer)
                try Task.checkCancellation()
                if !packet.audio.isEmpty {
                    let content = packet.audio.base64EncodedString()
                    try await self.socket.send(#"{"type":"input_audio_buffer.append","audio":"\#(content)"}"#)
                }
                try Task.checkCancellation()
                if packet.commit {
                    try await self.socket.send(#"{"type":"input_audio_buffer.commit"}"#)
                }
            }
        }
        run {
            while !self.closed {
                try await Task.sleep(for: .seconds(5))
                self.deadline(seconds: 6)
                try await self.socket.ping()
                self.timeout?.cancel()
            }
        }
    }

    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        tasks.append(Task {
            do { try await action() }
            catch { fail(error as? CaptureFailure ?? .network) }
        })
    }

    private func read() async throws -> RealtimeEvent {
        let data = try await socket.receive()
        try Task.checkCancellation()
        guard let event = try? JSONDecoder().decode(RealtimeEvent.self, from: data) else {
            throw CaptureFailure.provider
        }
        if let issue = event.failure { throw issue }
        return event
    }

    private func deadline(seconds: Int) {
        timeout?.cancel()
        timeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            self?.fail(.network)
        }
    }

    private func fail(_ issue: CaptureFailure) {
        guard !closed else { return }
        close()
        onFailure(issue)
    }

    func close() {
        guard !closed else { return }
        closed = true
        timeout?.cancel()
        tasks.forEach { $0.cancel() }
        tasks.removeAll()
        socket.close()
    }
}
