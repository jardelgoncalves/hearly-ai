import Foundation
import Speech
import AVFoundation

enum SpeechAssets: String {
    case checking = "Verificando…"
    case installed = "Pronto neste Mac"
    case missing = "Baixe o inglês dos EUA"
    case installing = "Baixando inglês…"
    case unavailable = "Indisponível neste Mac"
    case failed = "Falha no download. Verifique a rede."

    static func check(install: Bool = false) async -> Self {
        guard #available(macOS 26, *), let module = await AppleSpeech.module() else { return .unavailable }
        do {
            if install, let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
                try await request.downloadAndInstall()
            }
            switch await AssetInventory.status(forModules: [module]) {
            case .installed: return .installed
            case .supported: return .missing
            case .downloading: return .installing
            default: return .unavailable
            }
        } catch { return .failed }
    }
}

@MainActor protocol LocalSpeech: AnyObject {
    var buffer: SpeechBuffer { get }
    func start(onText: @escaping (String, Bool) -> Void, onFailure: @escaping (CaptureFailure) -> Void) async throws
    func close()
}

// A new phrase can start with punctuation that belongs to the preceding
// segment. Keep punctuation attached to a word, such as ".NET".
func speechPhrase(_ text: String) -> String {
    let phrase = text.trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of: #"^[-,.;:…!?]+\s+"#, with: "", options: .regularExpression)
    return phrase.contains(where: { $0.isLetter || $0.isNumber }) ? phrase : ""
}

@available(macOS 26, *)
@MainActor final class AppleSpeech: LocalSpeech {
    let buffer = SpeechBuffer()
    private var analyzer: SpeechAnalyzer?
    private var input: AsyncStream<AnalyzerInput>.Continuation?
    private var reader: Task<Void, Never>?
    private var writer: Task<Void, Never>?
    private var closed = false

    nonisolated static func module() async -> SpeechTranscriber? {
        guard SpeechTranscriber.isAvailable, let locale = await SpeechTranscriber.supportedLocale(
            equivalentTo: Locale(identifier: "en-US")) else { return nil }
        return SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
    }

    func start(onText: @escaping (String, Bool) -> Void, onFailure: @escaping (CaptureFailure) -> Void) async throws {
        guard let speech = await Self.module() else { throw CaptureFailure.appleUnavailable }
        if await AssetInventory.status(forModules: [speech]) != .installed {
            guard !closed else { throw CancellationError() }
            guard await SpeechAssets.check(install: true) == .installed else { throw CaptureFailure.englishMissing }
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [speech])
        else { throw CaptureFailure.format }
        guard !closed else { throw CancellationError() }
        let analyzer = SpeechAnalyzer(modules: [speech])
        self.analyzer = analyzer
        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream(bufferingPolicy: .bufferingOldest(48))
        input = continuation
        reader = Task {
            do {
                for try await result in speech.results {
                    guard !Task.isCancelled else { return }
                    onText(speechPhrase(String(result.text.characters)), result.isFinal)
                }
            } catch {}
            if !Task.isCancelled { onFailure(.appleSpeech) }
        }
        try await analyzer.prepareToAnalyze(in: format)
        guard !closed else { throw CancellationError() }
        try await analyzer.start(inputSequence: stream)
        guard !closed else { throw CancellationError() }
        writer = Task { [buffer] in
            do {
                try await SpeechEncoder().streamApple(buffer, format: format, into: continuation)
            } catch {
                if !Task.isCancelled { onFailure(error as? CaptureFailure ?? .appleSpeech) }
            }
        }
    }

    func close() {
        closed = true
        reader?.cancel()
        writer?.cancel()
        input?.finish()
        if let analyzer { Task { await analyzer.cancelAndFinishNow() } }
        analyzer = nil
    }
}
