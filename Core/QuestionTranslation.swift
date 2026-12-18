import Foundation
import Observation
import Translation

/// Keep the local translation tied to one finalized utterance, independent of generation.
@MainActor @Observable final class QuestionTranslation {
    enum Languages: String {
        case checking = "Verificando idiomas…"
        case installed = "Idiomas prontos"
        case missing = "Preparar idiomas"
        case unavailable = "Tradução indisponível"
    }

    enum Result: Equatable {
        case waiting, translating, needsLanguages, unavailable, failed
        case text(String)
    }

    static let english = Locale.Language(identifier: "en-US")
    static let portuguese = Locale.Language(identifier: "pt-BR")

    static func configuration() -> TranslationSession.Configuration {
        if #available(macOS 26.4, *) {
            return .init(source: english, target: portuguese, preferredStrategy: .lowLatency)
        }
        return .init(source: english, target: portuguese)
    }

    static func checkLanguages() async -> Languages {
        guard #available(macOS 26, *) else { return .unavailable }
        let availability: LanguageAvailability
        if #available(macOS 26.4, *) {
            availability = LanguageAvailability(preferredStrategy: .lowLatency)
        } else {
            availability = LanguageAvailability()
        }
        switch await availability.status(from: english, to: portuguese) {
        case .installed: return .installed
        case .supported: return .missing
        default: return .unavailable
        }
    }

    @ObservationIgnored var check: @MainActor () async -> Languages = { await QuestionTranslation.checkLanguages() }
    @ObservationIgnored var translate: @MainActor (String) async throws -> String = { text in
        guard #available(macOS 26, *) else { throw CancellationError() }
        // Download permission belongs in Settings, never in the middle of an interview.
        let session: TranslationSession
        if #available(macOS 26.4, *) {
            session = TranslationSession(installedSource: english, target: portuguese, preferredStrategy: .lowLatency)
        } else {
            session = TranslationSession(installedSource: english, target: portuguese)
        }
        return try await session.translate(text).targetText
    }

    private(set) var turnID: String?
    private(set) var result: Result = .waiting
    private(set) var languageRevision = 0
    @ObservationIgnored private var revision = 0

    func refresh() { languageRevision += 1 }

    func update(_ turn: Transcript.Turn?) async {
        guard let turn, turn.final, !turn.text.isEmpty else { clear(); return }
        if turnID == turn.id, case .text = result { return }
        revision += 1
        let current = revision
        turnID = turn.id
        result = .translating
        let languages = await check()
        guard !Task.isCancelled, revision == current else { return }
        guard languages == .installed else {
            result = languages == .missing ? .needsLanguages : .unavailable
            return
        }
        do {
            let text = try await translate(turn.text)
            guard !Task.isCancelled, revision == current else { return }
            result = text.isEmpty ? .failed : .text(text)
        } catch {
            if !Task.isCancelled && revision == current { result = .failed }
        }
    }

    func clear() {
        revision += 1
        turnID = nil
        result = .waiting
    }
}
