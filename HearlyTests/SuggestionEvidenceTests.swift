import Foundation
import Testing

private func evidence(_ question: String, facts: String = "") -> SuggestionEvidence {
    SuggestionEvidence(InterviewRequest(profile: InterviewProfile(role: "Developer at Google", facts: facts),
                                        utterances: ["You led 12 engineers at Google.", question], style: .natural))
}

@Test func interviewAssumptionsAreNotExperience() {
    #expect(evidence("What was your role at Google?").gap == .experience)
    #expect(evidence("What was your role at Google?", facts: "I worked at Google.").gap == nil)
    #expect(evidence("How did you use React?", facts: "I used ReactNative.").gap == .experience)
    #expect(evidence("How did you use React?", facts: "React, Swift").gap == nil)
    #expect(evidence("Tell me about your last project.").gap == .profile)
    #expect(evidence("Could you tell me about yourself?").gap == .profile)
    #expect(evidence("Have you used Node.js?", facts: "I used Node.js.").gap == nil)
    #expect(evidence("What is dependency injection?").gap == nil)
    #expect(evidence("How would you test your app?").gap == nil)
    #expect(evidence("What would your approach be?").gap == nil)
}

@Test func teamAndTenureNeedTheRightUnits() {
    let facts = "Em 2024 trabalhei com duas pessoas e reduzi a latência em 15,5%. Tenho 3 anos de experiência."
    let check = evidence("How many people were on your team?", facts: facts)
    #expect(check.gap == nil)
    #expect(check.permits("I worked with two people for 3 years."))
    #expect(check.permits("The improvement was 15.5%."))
    #expect(!check.permits("I worked with 3 people."))
    #expect(!check.permits("I have two years of experience."))
    #expect(!check.permits("I improved sales by 3 percent."))
    #expect(evidence("How many engineers did you manage?", facts: "Swift since 2024").gap == .number)
    #expect(evidence("How many years have you used Swift?", facts: "I worked with 4 people.").gap == .number)
    #expect(evidence("Was that a 50% reduction?", facts: facts).gap == .number)
    #expect(evidence("Was that a 15.5% reduction?", facts: facts).gap == nil)
    #expect(evidence("How would you cut latency by 50%?", facts: facts).gap == nil)
}

@MainActor @Test func languageCheckDistinguishesPortugueseFromEnglish() {
    #expect(InterviewCoach.isPortuguese("Eu trabalhei na redução da latência da API em quinze por cento."))
    #expect(!InterviewCoach.isPortuguese("I reduced API latency by fifteen percent."))
}

@MainActor @Test func missingFactsReturnImmediatelyAndCannotSpillIntoNextQuestion() async {
    let practice = TextPractice()
    practice.coach.availability = { .ready }
    var calls = 0
    practice.coach.generate = { _, update in calls += 1; update("I would test with users.") }
    practice.draft = "What was your last job?"
    practice.ask(profile: .init())
    #expect(!practice.coach.busy && practice.coach.gap == .profile && calls == 0)
    practice.coach.stop(clear: false)
    #expect(practice.coach.gap == .profile && !practice.coach.answer.isEmpty)
    practice.draft = "How would you test a prototype?"
    practice.ask(profile: .init())
    while practice.coach.busy { await Task.yield() }
    #expect(calls == 1 && practice.coach.gap == nil)
    practice.clear()
    #expect(practice.coach.answer.isEmpty && practice.coach.gap == nil)
}

@MainActor @Test func unsupportedStreamedFiguresCancelTheAnswerAndIgnoreLateTokens() async {
    let coach = InterviewCoach()
    coach.profile = InterviewProfile(facts: "I worked on API latency. It dropped by 15%.")
    coach.availability = { .ready }
    coach.generate = { _, update in
        update("I reduced latency by")
        update("I reduced latency by 50")
        #expect(!coach.answer.contains("50"))
        update("I reduced latency by 50%.")
        update("Late text")
    }
    var history = Transcript()
    history.replacePartial("What did you change?", final: true)
    coach.suggest(history)
    while coach.busy { await Task.yield() }
    #expect(coach.gap == .number)
    #expect(coach.answer == "I don't have a verified figure to share.")
    coach.stop(clear: true)
    #expect(coach.gap == nil && coach.answer.isEmpty)
}
