import Foundation
import Observation

/// A separate, temporary conversation. Never starts an AudioMonitor.
@MainActor @Observable final class TextPractice {
    let coach = InterviewCoach()
    private(set) var transcript = Transcript()
    var draft = "Could you tell me about your last project?"
    var style = Style.short
    var question: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canAsk: Bool { !coach.busy && !question.isEmpty && question.count <= 500 }

    func ask(profile: InterviewProfile) {
        guard canAsk else { return }
        coach.profile = profile
        if transcript.turns.last?.text != question {
            transcript.appendQuestion(question)
        }
        coach.suggest(transcript, style: style, turnID: transcript.turns.last?.id)
    }

    func clear() {
        coach.stop(clear: true)
        coach.profile = InterviewProfile()
        transcript = Transcript()
        draft = ""
    }
}
