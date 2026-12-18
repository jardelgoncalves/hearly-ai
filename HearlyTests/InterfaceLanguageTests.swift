import Foundation
import Testing

@MainActor @Test func languagePreferenceSurvivesRelaunchWithoutChangingSpeech() throws {
    let id = "HearlyLanguage." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: id))
    defer { defaults.removePersistentDomain(forName: id) }
    let settings = InterfaceSettings(defaults: defaults)
    #expect(settings.language == .portuguese)
    var changes = 0
    settings.didChange = { changes += 1 }
    let monitor = AudioMonitor(profileDefaults: defaults)
    monitor.setMode(.apple)
    #expect(monitor.startTitle == "Iniciar transcrição")
    settings.language = .english
    #expect(settings.language.text(monitor.startTitle) == "Start transcription")
    #expect(settings.language.text("Salvar como…") == "Save as…")
    #expect(settings.language.text("Idioma do app") == "App language")
    #expect(settings.language.text(CaptureFailure.sourceLost.message) == "The app closed. Choose the source again.")
    #expect(changes == 1 && monitor.mode == .apple)
    #expect(InterfaceSettings(defaults: defaults).language == .english)
    settings.language = .portuguese
    #expect(settings.language.text(monitor.startTitle) == "Iniciar transcrição")
    #expect(changes == 2)
}

@Test func englishLabelsKeepTheirPlaceholders() {
    let english = InterfaceLanguage.english
    #expect(String(format: english.text("%d trechos"), 3) == "3 segments")
    #expect(String(format: english.text("Essa combinação já está em “%@”."), "Pause") ==
            "This shortcut is already used for “Pause”.")
    #expect(english.text("Chave de teste sem tradução") == "Chave de teste sem tradução")
}

@Test func transcriptMarkerUsesSelectedLanguageAndPreservesSpeech() {
    var transcript = Transcript()
    transcript.replacePartial("Ajustes", final: true)
    transcript.replacePartial("What about", final: false)
    let export = TranscriptExport(transcript, language: .english)
    #expect(export?.text == "Ajustes\n\n[Partial] What about\n")
}
