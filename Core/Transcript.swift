import Foundation

struct Transcript {
    struct Turn: Identifiable, Equatable {
        let id: String
        var text = ""
        var final = false
    }
    private(set) var turns: [Turn] = []
    private var candidate: (id: String, time: TimeInterval, pieces: Int, cue: InterviewCue)?
    private var partialStart: TimeInterval?

    mutating func appendQuestion(_ text: String) {
        turns.append(Turn(id: UUID().uuidString, text: text, final: true))
        if turns.count > 6 { turns.removeFirst() }
    }

    mutating func apply(_ event: RealtimeEvent) {
        guard let id = event.item_id, !id.isEmpty else { return }
        if !turns.contains(where: { $0.id == id }) {
            turns.append(Turn(id: id))
            if turns.count > 60 { turns.removeFirst() }
        }
        guard let index = turns.firstIndex(where: { $0.id == id }), !turns[index].final else { return }
        switch event.type {
        case RealtimeEvent.partial: turns[index].text += event.delta ?? ""
        case RealtimeEvent.completed:
            turns[index].text = event.transcript ?? turns[index].text
            turns[index].final = true
        default: break
        }
    }

    // Apple reports a replacement for the current phrase, unlike WebSocket deltas.
    mutating func replacePartial(_ text: String, final: Bool,
                                 now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        let id = turns.last.flatMap { $0.final ? nil : $0.id } ?? UUID().uuidString
        if turns.last?.final == false { turns.removeLast() }
        let onset = partialStart ?? now
        partialStart = final || text.isEmpty ? nil : onset
        guard !text.isEmpty else { return }
        var phrase = text
        if final {
            var pieces = 1
            // Measure the gap to the first partial, not to the end of a
            // potentially long continuation. Never extend it for "um".
            if let candidate, let previous = turns.last, previous.id == candidate.id,
               candidate.pieces < 3,
               (0...(candidate.cue == .fragment ? 6.0 : 2.5)).contains(onset - candidate.time) {
                if InterviewCue.isHesitation(text) { return }
                if candidate.cue.acceptsContinuation(text) {
                    phrase = Self.join(previous.text, text, cue: candidate.cue)
                    pieces = candidate.pieces + 1
                    // A revised question gets a fresh ID for focus and translation.
                    turns.removeLast()
                }
            }
            let cue = InterviewCue(phrase)
            candidate = cue == .fragment || cue.requestsAnswer ? (id, now, pieces, cue) : nil
        }
        turns.append(Turn(id: id, text: phrase, final: final))
        if turns.count > 60 { turns.removeFirst() }
    }

    private static func join(_ first: String, _ next: String, cue: InterviewCue) -> String {
        if first.hasSuffix(".") && first.lowercased().contains("rephrase") { return first + " " + next }
        let stem = InterviewCue.trimmingHesitation(first).trimmingCharacters(in: CharacterSet(charactersIn: " .,;:…?"))
        let tail = next.replacing(
            /^(?:About|Your|You|The|That|A|An|How|Where|When|Which|Why|What|Whether|If|In|Specifically|Especially|More|Project|Role|Team|Job)\b/
        ) { $0.output.lowercased() }
        let separator = tail.contains(/^(?:specifically|more specifically|in particular|especially)\b/) ? ", " : " "
        let merged = stem + separator + tail
        if cue.requestsAnswer && InterviewCue(merged) == .statement { return first + " " + next }
        return merged
    }

    mutating func discardPending() {
        candidate = nil
        partialStart = nil
        turns.removeAll { !$0.final }
    }
}

struct RealtimeEvent: Decodable, Sendable {
    static let partial = "conversation.item.input_audio_transcription.delta"
    static let completed = "conversation.item.input_audio_transcription.completed"
    static let committed = "input_audio_buffer.committed"
    let type: String
    let item_id: String?
    let delta: String?
    let transcript: String?
    let error: ProviderError?

    struct ProviderError: Decodable {
        let code: String?
        let type: String?
    }

    var failure: CaptureFailure? {
        guard type == "error" || type == "conversation.item.input_audio_transcription.failed" else { return nil }
        switch error?.code ?? error?.type {
        case "invalid_api_key", "authentication_error", "invalid_authentication": return .invalidKey
        case "insufficient_quota", "rate_limit_exceeded", "rate_limit_error", "billing_hard_limit_reached": return .quota
        default: return .provider
        }
    }
}
