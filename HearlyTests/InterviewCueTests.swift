import Foundation
import Testing

@Test func separatesFollowupsFromFillersAndStatements() {
    #expect(InterviewCue("Okay, so, why did you pick that") == .reason)
    #expect(InterviewCue("And why?") == .reason)
    #expect(InterviewCue("Why did you?") == .reason)
    #expect(InterviewCue("Did you?") == .question)
    #expect(InterviewCue("Could you give me an example") == .detail)
    #expect(InterviewCue("I was wondering how you tested this") == .question)
    #expect(InterviewCue("Sorry, I meant your own contribution.") == .correction)
    #expect(InterviewCue("What we do is build tools.") == .statement)
    #expect(InterviewCue("Mm-hmm.") == .acknowledgement)
    #expect(InterviewCue("Okay, great!") == .acknowledgement)
    #expect(InterviewCue("Walk me through...") == .fragment)
}

@MainActor @Test func missingConversionMetricDoesNotTriggerAGuess() {
    let coach = InterviewCoach()
    coach.availability = { .ready }
    coach.profile = InterviewProfile(facts: "I simplified the checkout form. I started in 2024.")
    coach.generate = { _, _ in Issue.record("Unexpected request for a missing figure") }
    var t = Transcript()
    t.replacePartial("How much did conversion improve?", final: true)
    coach.suggest(t, automatic: true)
    #expect(!coach.busy && coach.answer == "I don't have a verified figure to share.")
    let request = InterviewRequest(profile: InterviewProfile(facts: "Conversion rose by 5%."),
                                   utterances: [coach.question], style: .natural)
    #expect(request.missingMetricReply == nil)
}

@Test func joinsOnlyAdjacentUnfinishedSpeechWithinTheSameCapture() {
    var t = Transcript()
    t.replacePartial("Can you tell me about...", final: true, now: 2)
    t.replacePartial("your last", final: false, now: 3)
    t.replacePartial("your last project?", final: true, now: 5)
    #expect(t.turns.map(\.text) == ["Can you tell me about your last project?"])
    t.replacePartial("Could you", final: true, now: 6)
    t.replacePartial("And why?", final: true, now: 7)
    #expect(t.turns.last?.text == "And why?")
    t.replacePartial("Tell me about", final: true, now: 8)
    t.replacePartial("the decision.", final: true, now: 15)
    #expect(t.turns.last?.text == "the decision.")
    t.replacePartial("Tell me about", final: true, now: 16)
    t.discardPending()
    t.replacePartial("the new team.", final: true, now: 17)
    #expect(t.turns.last?.text == "the new team.")
}

@Test func prematurePunctuationAndHesitationsDoNotSplitARequest() {
    var t = Transcript()
    t.replacePartial("Can you walk me through?", final: true, now: 0)
    #expect(InterviewCue(t.turns.last?.text ?? "") == .fragment)
    t.replacePartial("Um.", final: true, now: 2)
    t.replacePartial("Your most recent.", final: true, now: 4)
    #expect(InterviewCue(t.turns.last?.text ?? "") == .fragment)
    t.replacePartial("project", final: false, now: 6)
    t.replacePartial("project and its main challenges?", final: true, now: 12)
    #expect(t.turns.map(\.text) == ["Can you walk me through your most recent project and its main challenges?"])
    let complete = InterviewCue(t.turns.last?.text ?? "")
    #expect(complete.requestsAnswer)
}

@Test func embeddedQuestionAndDirectFollowupStayDistinct() {
    var t = Transcript()
    t.replacePartial("Could you tell me?", final: true)
    t.replacePartial("How you handled that conflict.", final: true)
    t.replacePartial("And how did you test it?", final: true)
    #expect(t.turns.map(\.text) == ["Could you tell me how you handled that conflict.", "And how did you test it?"])
    t.replacePartial("Could you", final: true)
    t.replacePartial("What did you learn?", final: true)
    #expect(t.turns.last?.text == "What did you learn?")
}

@Test func trailingHesitationAndClarifyingClauseFromNativeSpeech() {
    var t = Transcript()
    t.replacePartial("Tell me about. Um.", final: true)
    #expect(InterviewCue(t.turns.last?.text ?? "") == .fragment)
    t.replacePartial("A time you disagreed with a colleague.", final: true)
    #expect(t.turns.last?.text == "Tell me about a time you disagreed with a colleague.")
    t.replacePartial("What was the biggest challenge?", final: true)
    t.replacePartial("You faced on that project?", final: true)
    #expect(t.turns.last?.text == "What was the biggest challenge you faced on that project?")
    t.replacePartial("Got it.", final: true)
    t.replacePartial("Specifically, your role.", final: true)
    #expect(t.turns.count == 4)
    t.replacePartial("How did you test it?", final: true)
    t.replacePartial("When you joined, what did you change?", final: true)
    #expect(t.turns.count == 6)
}

@Test func clarificationIsBoundedByTimeAndCapture() {
    for (delay, shouldJoin) in [(2.4, true), (2.6, false)] {
        var t = Transcript()
        t.replacePartial("What would you do?", final: true, now: 0)
        t.replacePartial("If", final: false, now: delay)
        t.replacePartial("If a deadline changed?", final: true, now: 5)
        #expect(t.turns.count == (shouldJoin ? 1 : 2))
        if shouldJoin { #expect(t.turns.last?.text == "What would you do if a deadline changed?") }
        t.replacePartial("What was the biggest challenge?", final: true, now: 7)
        t.replacePartial("You faced", final: false, now: 8)
        t.discardPending()
        t.replacePartial("You faced on that project?", final: true, now: 9)
        #expect(t.turns.last?.text == "You faced on that project?")
    }
    var t = Transcript()
    t.replacePartial("Tell me about", final: true, now: 0)
    t.replacePartial("Uh.", final: true, now: 5)
    t.replacePartial("your first job", final: true, now: 7)
    #expect(t.turns.last?.text == "your first job")
}

@MainActor @Test func clarificationReplacesOriginalInPromptAndInvalidatesStaleOutput() async throws {
    let coach = InterviewCoach()
    coach.profile = InterviewProfile(facts: "I built a calendar.")
    coach.availability = { .ready }
    var requests: [[String]] = []
    var stale: (@MainActor (String) -> Void)?
    coach.generate = { request, output in
        if requests.isEmpty { stale = output }
        requests.append(request.utterances)
        output(requests.count == 1 ? "Initial" : "Updated")
    }
    var t = Transcript()
    func hear(_ text: String, at time: Double) async {
        t.replacePartial(text, final: true, now: time)
        coach.suggest(t, automatic: true)
        while coach.busy { await Task.yield() }
    }
    await hear("Could you tell me?", at: 0)
    #expect(requests.isEmpty)
    await hear("About your last project?", at: 2)
    let original = try #require(coach.focus)
    await hear("Specifically, your role on the team.", at: 4)
    stale?("Obsolete")
    #expect(coach.focus?.id != original.id && coach.answer == "Updated")
    #expect(requests.count == 2 && requests.last == ["Could you tell me about your last project, specifically, your role on the team."])
    await hear("Okay.", at: 5)
    await hear("And why?", at: 6)
    #expect(coach.question == "And why?" && requests.last?.count == 2)
}

@MainActor @Test func clarificationCancelsTheOldAnswerAndExcludesFillers() async throws {
    let coach = InterviewCoach()
    coach.profile = InterviewProfile(facts: "I designed the search screen.")
    coach.availability = { .ready }
    var requests: [InterviewRequest] = []
    var stale: (@MainActor (String) -> Void)?
    coach.generate = { request, update in
        requests.append(request)
        if requests.count == 1 { stale = update }
        update("Output \(requests.count)")
    }
    var t = Transcript()
    for line in ["What did the team do?", "Okay.", "Let me rephrase that."] {
        t.replacePartial(line, final: true)
        coach.suggest(t, automatic: true)
        while coach.busy { await Task.yield() }
    }
    stale?("Stale")
    #expect(coach.answer.isEmpty && requests.count == 1)
    t.replacePartial("Your individual contribution?", final: true)
    coach.suggest(t, automatic: true)
    while coach.busy { await Task.yield() }
    #expect(coach.answer == "Output 2")
    let request = try #require(requests.last)
    #expect(request.utterances == ["What did the team do?", "Let me rephrase that. Your individual contribution?"])
    let json = try #require(try JSONSerialization.jsonObject(with: Data(request.prompt.utf8)) as? [String: Any])
    #expect(json["recentSpeech"] as? [String] == ["What did the team do?"])
    #expect(json["currentQuestion"] as? String == coach.question)
    #expect(!request.prompt.contains("Output 1"))
}

@MainActor @Test func practiceRetainsOnlyQuestionsAndClearsOnClose() async throws {
    let practice = TextPractice()
    let profile = InterviewProfile(facts: "I used Swift.")
    var requests: [InterviewRequest] = []
    var late: (@MainActor (String) -> Void)?
    practice.coach.availability = { .ready }
    practice.coach.generate = { request, update in
        requests.append(request)
        late = update
        update("Generated answer")
    }
    for draft in ["  ", String(repeating: "x", count: 501)] {
        practice.draft = draft
        practice.ask(profile: profile)
        #expect(!practice.canAsk && !practice.coach.busy)
    }
    for draft in ["How did you build it?", "How did you build it?", "And why?"] {
        practice.draft = draft
        practice.ask(profile: profile)
        practice.ask(profile: profile)
        while practice.coach.busy { await Task.yield() }
    }
    #expect(requests.count == 3)
    let last = try #require(requests.last)
    #expect(last.utterances == ["How did you build it?", "And why?"])
    #expect(last.profile == profile && !last.prompt.contains("Generated answer"))
    practice.clear()
    late?("Old answer")
    #expect(practice.transcript.turns.isEmpty && practice.coach.answer.isEmpty)
    #expect(practice.draft.isEmpty && practice.coach.profile == InterviewProfile())
}
