import Foundation
import Testing

@MainActor private final class SpeechFixture: LocalSpeech {
    let buffer = SpeechBuffer()
    var text: ((String, Bool) -> Void)?
    var fail: ((CaptureFailure) -> Void)?
    var closed = false
    var failure: CaptureFailure?

    func start(onText: @escaping (String, Bool) -> Void, onFailure: @escaping (CaptureFailure) -> Void) async throws {
        if let failure { throw failure }
        text = onText
        fail = onFailure
    }

    func close() { closed = true }
}

@MainActor @Test(arguments: [CaptureFailure.appleSpeech, .backlog])
func localRetryKeepsOnlyFinalsAndStartsWithEmptyAudio(_ failure: CaptureFailure) async throws {
    let monitor = AudioMonitor()
    let source = LocalSource()
    let first = SpeechFixture()
    let second = SpeechFixture()
    monitor.setMode(.apple)
    monitor.makeNative = { first }
    monitor.makeSocket = { Issue.record("Unexpected cloud retry"); throw CaptureFailure.network }
    monitor.coach.availability = { .preparing }
    monitor.choose()
    monitor.selected(.success(source))
    monitor.authorized = true
    monitor.start()
    await monitor.waitForTransition()
    first.text?("How did you do it?", true)
    first.text?("Incomplete", false)
    first.fail?(failure)
    await monitor.waitForTransition()
    #expect(monitor.canReconnect && first.closed && source.starts == 1 && source.buffer == nil)
    #expect(monitor.transcript.turns.map(\.text) == ["How did you do it?"])
    monitor.choose()
    #expect(monitor.phase == .failed(failure))
    monitor.makeNative = { second }
    monitor.reconnect()
    monitor.reconnect()
    await monitor.waitForTransition()
    #expect(monitor.phase == .listening && source.starts == 2 && source.buffer === second.buffer)
    first.text?("Late result", true)
    first.fail?(.backlog)
    second.text?("Why?", true)
    #expect(monitor.transcript.turns.map(\.text) == ["How did you do it?", "Why?"])
    second.fail?(failure)
    await monitor.waitForTransition()
    monitor.end()
    monitor.reconnect()
    #expect(monitor.phase == .idle && monitor.transcript.turns.isEmpty && !monitor.authorized)
    #expect(monitor.source == nil && source.starts == 2)
}

@MainActor private final class LocalSource: AudioSource {
    let name = "Fixture"
    var buffer: SpeechBuffer?
    var starts = 0
    func start(speech: SpeechBuffer?, _ handler: @escaping AudioHandler) async throws {
        buffer = speech
        starts += 1
    }
    func stop() async { buffer = nil }
}

@MainActor @Test func appleReplacesPartialsAndSurvivesUnavailableIntelligence() async {
    let monitor = AudioMonitor()
    if #available(macOS 26, *) { #expect(monitor.mode == .apple) }
    monitor.setMode(.apple)
    let speech = SpeechFixture()
    let source = LocalSource()
    monitor.makeNative = { speech }
    monitor.makeSocket = { Issue.record("Cloud accessed"); throw CaptureFailure.network }
    monitor.coach.availability = { .preparing }
    monitor.coach.generate = { _, _ in Issue.record("Model is unavailable") }
    monitor.startSystem(source)
    await monitor.waitForTransition()
    #expect(monitor.phase == .listening && source.buffer === speech.buffer)
    speech.text?("What", false)
    speech.text?("What do", false)
    #expect(monitor.transcript.turns.map(\.text) == ["What do"])
    speech.text?("What did you do?", true)
    speech.text?("Could you", false)
    #expect(monitor.transcript.turns.count == 2)
    #expect(monitor.phase == .listening && monitor.coach.status == .preparing)
    monitor.togglePause()
    await monitor.waitForTransition()
    speech.text?("Late event", true)
    #expect(monitor.transcript.turns.map(\.text) == ["What did you do?"])
    #expect(speech.closed && source.buffer == nil)
    monitor.end()
    #expect(monitor.transcript.turns.isEmpty && monitor.coach.question.isEmpty)
}

@MainActor @Test func holdingAReadingKeepsListeningAndReleasesTheSuggestionShortcut() async throws {
    let suite = "HearlyReading." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = HearlyModel(profileDefaults: defaults)
    let monitor = model.audio
    let speech = SpeechFixture()
    let source = LocalSource()
    monitor.setMode(.apple)
    monitor.updateProfiles { $0.save(SavedProfile(name: "Example", context: .init(facts: "I built a calendar in Swift."))) }
    monitor.makeNative = { speech }
    monitor.coach.availability = { .ready }
    var requests = 0
    monitor.coach.generate = { _, update in
        requests += 1
        update(requests == 1 ? "I built a calendar." : "I used Swift.")
    }
    monitor.startSystem(source)
    await monitor.waitForTransition()
    speech.text?("What did you build?", true)
    let pending = try #require(monitor.compactReading)
    #expect(pending.generating)
    model.toggleReadingHold()
    #expect(monitor.heldReading == nil)
    while monitor.coach.busy { await Task.yield() }
    let first = try #require(monitor.compactReading)
    #expect(first.id == pending.id && first.answer == "I built a calendar.")
    model.toggleReadingHold()
    #expect(monitor.heldReading == first && !monitor.newerAnswer)
    #expect(!model.shortcutCommands.contains(.suggest))
    model.perform(.suggest)
    #expect(!monitor.coach.busy && requests == 1)
    speech.text?("What language", false)
    #expect(monitor.compactReading == first && !monitor.newerAnswer)
    speech.text?("What language did you use?", true)
    while monitor.coach.busy { await Task.yield() }
    #expect(monitor.compactReading == first && monitor.newerAnswer)
    #expect(requests == 2 && source.starts == 1 && source.buffer === speech.buffer)
    model.toggleReadingHold()
    let latest = try #require(monitor.compactReading)
    #expect(latest.question == "What language did you use?" && latest.answer == "I used Swift.")
    #expect(latest.id != first.id && !monitor.newerAnswer && model.shortcutCommands.contains(.suggest))
    model.toggleReadingHold()
    model.perform(.expand)
    #expect(model.expanded && monitor.heldReading == nil)
    model.perform(.expand)
    model.toggleReadingHold()
    model.perform(.pause)
    await monitor.waitForTransition()
    #expect(monitor.phase == .paused && monitor.heldReading == nil)
    model.endSession()
    await monitor.waitForTransition()
    #expect(monitor.compactReading == nil && monitor.heldReading == nil)
}

@MainActor @Test func missingAppleSpeechDoesNotCaptureOrOpenCloud() async {
    let monitor = AudioMonitor()
    let source = LocalSource()
    let speech = SpeechFixture()
    speech.failure = .englishMissing
    monitor.setMode(.apple)
    monitor.makeNative = { speech }
    monitor.makeSocket = { Issue.record("Unexpected fallback"); throw CaptureFailure.network }
    monitor.startSystem(source)
    await monitor.waitForTransition()
    #expect(monitor.phase == .failed(.englishMissing))
    #expect(speech.closed && source.starts == 0 && !monitor.canReconnect)
}

@Test func nativeSpeechDropsDetachedPunctuationBetweenQuestions() {
    #expect(speechPhrase(" ,... And why did you make that choice? ") == "And why did you make that choice?")
    #expect(speechPhrase(".NET and Swift") == ".NET and Swift")
    #expect(speechPhrase("… Tell me more.") == "Tell me more.")
    #expect(speechPhrase(",...").isEmpty && speechPhrase("?").isEmpty)
    #expect(speechPhrase("-.. you disagreed with a colleague.") == "you disagreed with a colleague.")
}

@Test func recognizesInterviewRequestsAndIgnoresFiller() {
    for request in ["Walk me through your last project.", "And why", "Can you explain that", "Your role?"] {
        #expect(InterviewRequest.asksForAnswer(request))
    }
    for text in ["Okay.", "Thank you!", "Great", "We use Swift here.", ""] {
        #expect(!InterviewRequest.asksForAnswer(text))
    }
}

@MainActor @Test func suggestionsUseFinalsAndRejectCancelledSnapshots() async throws {
    let coach = InterviewCoach()
    coach.availability = { .ready }
    coach.profile = InterviewProfile(role: "Engineer", facts: "I built a calendar.", english: "B2")
    var updates: [@MainActor (String) -> Void] = []
    var requests: [InterviewRequest] = []
    coach.generate = { request, update in
        requests.append(request)
        updates.append(update)
        update("draft")
        update("answer")
    }
    var transcript = Transcript()
    transcript.replacePartial("What is", final: false)
    coach.suggest(transcript, automatic: true)
    #expect(!coach.busy)
    transcript.replacePartial("Tell me about your project.", final: true)
    coach.suggest(transcript, automatic: true)
    coach.suggest(transcript, automatic: true)
    while coach.busy { await Task.yield() }
    #expect(requests.count == 1 && coach.answer == "answer")
    let first = try #require(requests.first)
    #expect(first.prompt.contains("I built a calendar."))
    transcript.replacePartial("Thank you.", final: true)
    coach.suggest(transcript, automatic: true)
    #expect(!coach.busy)
    coach.suggest(transcript, style: .notes)
    while coach.busy { await Task.yield() }
    #expect(requests.last?.style == .notes && requests.last?.utterances == ["Tell me about your project."])
    #expect(requests.last?.prompt.contains("answer") == false)
    updates.first?("stale")
    #expect(coach.answer == "answer")
    coach.stop(clear: true)
    updates.last?("late")
    #expect(coach.answer.isEmpty)
}

@Test func localProfileCanBeRemovedAndPromptIsBounded() throws {
    let suite = try #require(UserDefaults(suiteName: UUID().uuidString))
    let profile = InterviewProfile(role: "Engineer", facts: "Swift", english: "B2")
    var library = InterviewProfiles()
    let saved = SavedProfile(name: "Mobile", context: profile)
    let inserted = library.save(saved)
    #expect(inserted)
    #expect(library.persist(to: suite))
    #expect(InterviewProfiles.load(from: suite).selected == saved)
    let removed = library.remove(saved.id)
    #expect(removed)
    #expect(library.persist(to: suite))
    #expect(suite.data(forKey: "interviewProfiles") == nil)
    let request = InterviewRequest(profile: profile, utterances: (0...9).map { "Line \($0)" }, style: .natural)
    #expect(!request.prompt.contains("Line 3") && request.prompt.contains("Line 4"))
}

@MainActor @Test func missingTranslationPackDoesNotSubmitTextAndCanBeRetried() async {
    let translation = QuestionTranslation()
    var requests: [String] = []
    translation.check = { .missing }
    translation.translate = { text in
        requests.append(text)
        return "Por quê?"
    }
    let turn = Transcript.Turn(id: "question", text: "Why?", final: true)
    await translation.update(Transcript.Turn(id: "interim", text: "Why"))
    #expect(translation.result == .waiting)
    await translation.update(turn)
    #expect(translation.result == .needsLanguages)
    #expect(requests.isEmpty)
    translation.check = { .installed }
    await translation.update(turn)
    await translation.update(turn)
    #expect(translation.result == .text("Por quê?"))
    #expect(requests == ["Why?"])
    await translation.update(nil)
    #expect(translation.turnID == nil && translation.result == .waiting)
}

@MainActor @Test func oldTranslationCannotOverwriteNewQuestionOrReappearAfterPause() async {
    let translation = QuestionTranslation()
    translation.check = { .installed }
    var delayed: CheckedContinuation<String, Never>?
    translation.translate = { text in
        if text == "Why?" { return "Por quê?" }
        return await withCheckedContinuation { delayed = $0 }
    }
    let first = Transcript.Turn(id: "first", text: "When?", final: true)
    let second = Transcript.Turn(id: "second", text: "Why?", final: true)
    let running = Task { await translation.update(first) }
    while delayed == nil { await Task.yield() }
    await translation.update(second)
    delayed?.resume(returning: "Quando?")
    await running.value
    #expect(translation.turnID == second.id && translation.result == .text("Por quê?"))
    delayed = nil
    let paused = Task { await translation.update(first) }
    while delayed == nil { await Task.yield() }
    translation.clear()
    delayed?.resume(returning: "Quando?")
    await paused.value
    #expect(translation.turnID == nil && translation.result == .waiting)
}

@MainActor @Test func translationWorksWithoutIntelligenceAndNeverTriggersSuggestions() async throws {
    let monitor = AudioMonitor()
    monitor.setMode(.apple)
    let speech = SpeechFixture()
    monitor.makeNative = { speech }
    monitor.coach.availability = { .preparing }
    monitor.coach.generate = { _, _ in Issue.record("Translation requested a suggestion") }
    monitor.makeSocket = { Issue.record("Unexpected remote transcription"); throw CaptureFailure.network }
    monitor.translation.check = { .installed }
    monitor.translation.translate = { _ in "Descreva seu último projeto." }
    monitor.startSystem(LocalSource())
    await monitor.waitForTransition()
    speech.text?("Walk me through", false)
    #expect(monitor.questionTurn == nil)
    speech.text?("Walk me through your last project.", true)
    let question = try #require(monitor.questionTurn)
    speech.text?("Okay.", true)
    #expect(monitor.questionTurn == question)
    await monitor.translation.update(monitor.questionTurn)
    #expect(monitor.translation.result == .text("Descreva seu último projeto."))
    #expect(monitor.transcript.turns.count == 2 && !monitor.coach.busy)
    monitor.togglePause()
    await monitor.waitForTransition()
    #expect(monitor.translation.turnID == nil && monitor.translation.result == .waiting)
    monitor.end()
    #expect(monitor.questionTurn == nil)
}

@MainActor @Test func manualSelectionLimitsContextAndFollowupRetakesFocus() async throws {
    let coach = InterviewCoach()
    coach.profile = InterviewProfile(facts: "I built a calendar.")
    coach.availability = { .ready }
    var history: [[String]] = []
    coach.generate = { request, output in
        history.append(request.utterances)
        output("A suggestion.")
    }
    var transcript = Transcript()
    transcript.replacePartial("Describe your work.", final: true)
    transcript.replacePartial("What went well?", final: true)
    let initial = try #require(transcript.turns.first)
    coach.suggest(transcript, turnID: initial.id)
    while coach.busy { await Task.yield() }
    #expect(coach.focus == initial && history.last == ["Describe your work."])
    coach.suggest(transcript, style: .short)
    while coach.busy { await Task.yield() }
    #expect(coach.focus == initial && history.last == ["Describe your work."])
    transcript.replacePartial("And why?", final: true)
    coach.suggest(transcript, automatic: true)
    while coach.busy { await Task.yield() }
    #expect(coach.question == "And why?" && history.last?.count == 3)
}

@MainActor @Test func profileIsFrozenDuringCaptureAndPauseAndClearedBetweenSessions() async throws {
    let name = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let monitor = AudioMonitor(profileDefaults: defaults)
    monitor.setMode(.apple)
    let developer = SavedProfile(name: "Engineering", context: InterviewProfile(facts: "Swift"))
    let designer = SavedProfile(name: "Design", context: InterviewProfile(facts: "Figma"))
    monitor.updateProfiles { $0.save(developer) }
    monitor.updateProfiles { $0.save(designer) }
    let speech = SpeechFixture()
    monitor.makeNative = { speech }
    monitor.coach.availability = { .ready }
    var prompts: [String] = []
    monitor.coach.generate = { request, output in
        prompts.append(request.prompt)
        output("Test answer")
    }
    monitor.startSystem(LocalSource())
    await monitor.waitForTransition()
    #expect(!monitor.updateProfiles { $0.select(developer.id) })
    speech.text?("What do you use?", true)
    while monitor.coach.busy { await Task.yield() }
    monitor.togglePause()
    await monitor.waitForTransition()
    #expect(!monitor.updateProfiles { $0.remove(designer.id) })
    monitor.end()
    #expect(monitor.coach.profile == InterviewProfile())
    #expect(monitor.pendingTranscript?.text == "What do you use?\n")
    monitor.dismissTranscript()
    monitor.updateProfiles { $0.select(developer.id) }
    monitor.startSystem(LocalSource())
    await monitor.waitForTransition()
    speech.text?("Describe your tools.", true)
    while monitor.coach.busy { await Task.yield() }
    monitor.end()
    await monitor.waitForTransition()
    try #require(prompts.count == 2)
    #expect(monitor.pendingTranscript?.text == "Describe your tools.\n")
    #expect(prompts[0].contains("Figma") && !prompts[0].contains("Swift"))
    #expect(prompts[1].contains("Swift") && !prompts[1].contains("Figma"))
    #expect(!prompts[1].contains("What do you use"))
}

@MainActor @Test func keyboardActionsPreserveCaptureConsentAndOnlySuggestForFinalSpeech() async {
    let model = HearlyModel()
    let monitor = model.audio
    let speech = SpeechFixture()
    let source = LocalSource()
    var visible = true
    model.showPanel = { visible = true }
    model.panelIsVisible = { visible }
    model.hidePanel = { visible = false }
    monitor.makeNative = { speech }
    monitor.setMode(.apple)
    monitor.coach.availability = { .ready }
    var requests = 0
    monitor.coach.generate = { _, output in requests += 1; output("Example") }
    monitor.choose()
    monitor.selected(.success(source))
    model.perform(.pause)
    #expect(monitor.phase == .ready && source.starts == 0)
    monitor.authorized = true
    monitor.start()
    await monitor.waitForTransition()
    model.perform(.panel)
    #expect(model.confirmHide && visible)
    model.confirmHide = false
    speech.text?("Some", false)
    model.perform(.suggest)
    #expect(!monitor.coach.busy)
    speech.text?("Some context.", true)
    model.perform(.suggest)
    model.perform(.suggest)
    while monitor.coach.busy { await Task.yield() }
    #expect(requests == 1)
    monitor.coach.availability = { .preparing }
    model.perform(.suggest)
    #expect(monitor.coach.status == .preparing && monitor.coach.answer == "Example")
    model.perform(.pause)
    await monitor.waitForTransition()
    model.perform(.suggest)
    #expect(monitor.phase == .paused && requests == 1)
    visible = false
    model.perform(.pause)
    #expect(visible)
    await monitor.waitForTransition()
    #expect(monitor.phase == .listening && source.starts == 2)
    model.endSession()
    await monitor.waitForTransition()
    #expect(model.shortcutCommands == [.panel])
}

@MainActor @Test func endOffersTranscriptAfterStoppingAndKeepsItUntilDismissed() async throws {
    let monitor = AudioMonitor()
    let source = LocalSource()
    let speech = SpeechFixture()
    monitor.setMode(.apple)
    monitor.makeNative = { speech }
    monitor.coach.availability = { .preparing }
    monitor.startSystem(source)
    await monitor.waitForTransition()
    speech.text?("Could you tell me?", true)
    speech.text?("How you handled that conflict?", true)
    speech.text?("What was", false)
    monitor.end()
    await monitor.waitForTransition()
    let export = try #require(monitor.pendingTranscript)
    #expect(monitor.phase == .idle && speech.closed && source.buffer == nil)
    #expect(export.text == "Could you tell me how you handled that conflict?\n\n[\(export.partialLabel)] What was\n")
    #expect(export.count == 2 && export.hasPartial)
    speech.text?("Late event", true)
    monitor.startSystem(source)
    #expect(source.starts == 1 && monitor.phase == .idle)
    #expect(monitor.pendingTranscript?.text == export.text)
    monitor.dismissTranscript()
    #expect(monitor.pendingTranscript == nil)
    monitor.makeNative = { SpeechFixture() }
    monitor.startSystem(source)
    await monitor.waitForTransition()
    #expect(source.starts == 2)
    monitor.end()
    await monitor.waitForTransition()
    #expect(monitor.pendingTranscript == nil)
}

@MainActor @Test func transcriptSurvivesPauseAndSourceLoss() async {
    let monitor = AudioMonitor()
    let first = SpeechFixture()
    let next = SpeechFixture()
    monitor.setMode(.apple)
    monitor.coach.availability = { .preparing }
    monitor.makeNative = { first }
    monitor.startSystem(LocalSource())
    await monitor.waitForTransition()
    first.text?("First.", true)
    first.text?("Interrupted", false)
    monitor.togglePause()
    await monitor.waitForTransition()
    #expect(monitor.pendingTranscript == nil)
    monitor.makeNative = { next }
    monitor.togglePause()
    await monitor.waitForTransition()
    next.text?("Last.", true)
    next.fail?(.sourceLost)
    await monitor.waitForTransition()
    monitor.end()
    await monitor.waitForTransition()
    #expect(monitor.pendingTranscript?.text == "First.\n\nLast.\n")
}
