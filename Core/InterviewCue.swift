import Foundation

/// Conservative cues for finalized English speech. A manual selection can
/// still target any utterance, including one the detector did not recognize.
enum InterviewCue {
    case acknowledgement, statement, fragment, question, reason, detail, correction

    var requestsAnswer: Bool {
        switch self {
        case .question, .reason, .detail, .correction: true
        default: false
        }
    }

    private static let acknowledgements: Set<String> = [
        "", "okay", "ok", "yes", "no", "thanks", "thank you", "right", "great", "i see",
        "got it", "thank you very much", "sounds good", "uh huh", "mm hmm", "mhm", "um",
        "uh", "all right", "that makes sense", "sure", "perfect", "yeah",
        "makes sense", "understood", "sounds great", "gotcha", "absolutely"
    ]
    private static let fillers: Set<String> = ["okay", "ok", "so", "well", "right", "um", "uh", "uhm", "erm", "and", "please"]
    private static let corrections = [
        "let me rephrase that", "let me rephrase", "let me put it another way",
        "what i meant was", "what i mean is", "sorry i meant", "sorry i mean", "i meant", "i mean"
    ]
    private static let openers = [
        "what", "when", "where", "why", "who", "which", "how", "whose",
        "can you", "could you", "do you", "did you", "have you", "would you", "are you",
        "were you", "will you", "is there", "was there", "tell me", "tell us",
        "walk me", "walk us", "give me", "give us", "describe", "explain", "share an example",
        "i'd like to know", "i'd love to hear", "i'm curious", "i was wondering",
        "i wonder if", "we'd like to hear", "talk me through", "any examples"
    ]

    private static func words(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
            .split { !$0.isLetter && !$0.isNumber && $0 != "'" }.map(String.init)
    }

    static func trimmingHesitation(_ text: String) -> String {
        text.replacing(/(?i)(?:[\s,.…]+(?:uh|um|uhm|erm))+[,.…!?]*$/, with: "")
    }

    static func isHesitation(_ text: String) -> Bool {
        let tokens = words(text)
        return !tokens.isEmpty && tokens.allSatisfy { ["uh", "um", "uhm", "erm"].contains($0) }
    }

    init(_ text: String) {
        let words = Self.words(Self.trimmingHesitation(text)).drop(while: Self.fillers.contains)
        let line = words.joined(separator: " ")
        if Self.acknowledgements.contains(line) { self = .acknowledgement; return }
        func starts(_ prefix: String) -> Bool { line == prefix || line.hasPrefix(prefix + " ") }
        let correction = Self.corrections.first(where: starts)
        let explicit = text.contains("?")
        let indirectStatement = ["what we", "what i", "how we", "when i", "when we", "how i"]
            .contains(where: starts)
        let request = explicit || correction != nil ||
            (!indirectStatement && Self.openers.contains(where: starts))
        guard request else { self = .statement; return }

        let unfinished = ["the", "a", "an", "your", "our", "my", "about", "through", "and",
                          "or", "to", "of", "with", "for", "when", "if", "because"]
        // The recognizer sometimes adds a question mark at a breath.
        let stem = line.contains(/^(?:(?:can|could|would) you )?(?:tell (?:me|us)|walk (?:me|us) through|talk (?:me|us) through|describe|explain)$/)
            || line == "could you" || line == "can you"
            || (!explicit && line.contains(/^(?:(?:how|what|why|when|where|which) )?(?:can|could|would|do|did|have|will|are|were) you$/))
            || ["i'm curious", "i was wondering", "i'd like to know", "i'd love to hear"].contains(line)
        let incomplete = line.contains(/\b(?:your|the|our|my) (?:most recent|last|previous|current|biggest|first|next)$/)
            || line.contains(/\b(?:a time when|a situation where|tell (?:me|us) about|an example of)$/)
        if correction == line || stem || incomplete ||
            (!explicit && words.count > 1 && unfinished.contains(words.last ?? "")) {
            self = .fragment
        } else if correction != nil {
            self = .correction
        } else if starts("why") || line.contains(" why ") || line.hasSuffix(" why") || starts("how come") {
            self = .reason
        } else if starts("any examples") || line.contains("example") || line.contains("elaborate") ||
                    line.contains("more detail") || line.contains("tell me more") {
            self = .detail
        } else {
            self = .question
        }
    }

    /// An embedded clause ("how you tested it") can complete a request.
    /// A direct follow-up ("how did you test it?") gets its own turn.
    func acceptsContinuation(_ text: String) -> Bool {
        let line = Self.words(text).joined(separator: " ")
        // "When you joined, what did you change?" is a new request.
        if line.contains(/\b(?:how|why|when|what|where|which) (?:did|do|would|could|can|are|were|was|is|have)\b/) {
            return false
        }
        if self == .fragment {
            if line.contains(/^(?:how|why|what|when|where|whether|if) (?:you|your|the|that|this)\b/) {
                return true
            }
            guard InterviewCue(text.replacingOccurrences(of: "?", with: "")) == .statement else { return false }
            return !line.contains(/^(?:i|i'm|we|we're|thanks|thank you|let's|next question)\b/)
        }
        // Only a narrow set of dependent clauses can revise an already
        // answerable question. Ordinary statements must not replace it.
        guard requestsAnswer else { return false }
        return line.contains(/^(?:specifically|more specifically|in particular|especially)\b/)
            || line.contains(/^(?:that )?you (?:faced|encountered|worked on|built|led|handled|made|solved|managed)\b/)
            || line.contains(/^(?:if|when) (?:a|an|the|you|your|there|it)\b/)
    }

    var guidance: String {
        switch self {
        case .reason:
            "Start with the reason for the decision. Connect the specific problem to the chosen solution in one sentence. Skip the project summary."
        case .detail:
            "Choose one specific detail already written in confirmedFacts. Do not add a new example, implementation or action."
        case .correction:
            "The interviewer corrected the question. Answer only the revised request."
        default:
            "Answer the current question directly."
        }
    }
}
