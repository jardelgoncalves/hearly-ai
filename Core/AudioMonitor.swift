import Foundation
import Observation

enum CaptureFailure: Error, Equatable {
    case permission, sourceLost, format, selection, interrupted, unavailable, start

    case englishMissing, appleUnavailable, appleSpeech
    case noKey, invalidKey, keychain, quota, provider, network, backlog

    var needsSettings: Bool { self == .noKey || self == .invalidKey || self == .keychain || self == .quota }

    var message: String {
        switch self {
        case .englishMissing: "Baixe o modelo de inglês da Apple em Ajustes → Apple. O áudio permanece no Mac."
        case .appleUnavailable: "A transcrição local requer macOS 26 ou posterior e um Mac compatível."
        case .appleSpeech: "O macOS interrompeu a transcrição local. Verifique o modelo em Ajustes → Apple."
        case .noKey: "Adicione sua chave da OpenAI em Ajustes → OpenAI para começar."
        case .invalidKey: "Confira a chave e as permissões do projeto na OpenAI."
        case .keychain: "Não foi possível acessar as Chaves do macOS. Verifique o acesso e tente de novo."
        case .quota: "Limite da OpenAI atingido. Verifique a cota e a cobrança do projeto."
        case .provider: "A OpenAI não conseguiu transcrever. Confira o acesso ao modelo e tente novamente."
        case .network: "Conexão com a OpenAI interrompida. Verifique a rede. O áudio pendente foi descartado."
        case .backlog: "O processamento atrasou. O áudio pendente foi descartado."
        case .permission: "Revise a permissão de gravação de tela e áudio do sistema para o Hearly."
        case .sourceLost: "O aplicativo foi fechado. Escolha a fonte novamente."
        case .format: "O áudio chegou em um formato incompatível."
        case .selection: "Selecione apenas um aplicativo diferente do Hearly."
        case .interrupted: "O macOS interrompeu a captura. Selecione a fonte novamente."
        case .unavailable: "A seleção segura de um aplicativo requer macOS 15.2 ou posterior."
        case .start: "Não foi possível iniciar o áudio. Verifique a fonte e as permissões."
        }
    }
}

enum AudioEvent: Sendable {
    case level(MeterReading)
    case failed(CaptureFailure)
}

typealias AudioHandler = @MainActor @Sendable (AudioEvent) -> Void

@MainActor protocol AudioSource: AnyObject {
    var name: String { get }
    func start(speech: SpeechBuffer?, _ handler: @escaping AudioHandler) async throws
    func stop() async
}

@Observable @MainActor
final class AudioMonitor {
    enum Input: String, CaseIterable {
        case system = "Áudio do Mac"
        case application = "Um aplicativo"
        case simulation = "Simulação"

        var action: String {
            switch self {
            case .system: "Iniciar captura"
            case .application: "Escolher aplicativo"
            case .simulation: "Iniciar simulação"
            }
        }

        var explanation: String {
            switch self {
            case .system: "Inclui apps, abas e notificações. Ao iniciar, confirmo que tenho autorização para captar esse áudio."
            case .application: "Escolha um aplicativo no seletor do macOS. O som das outras abas desse aplicativo também pode entrar."
            case .simulation: "Treino offline com falas fictícias, sem acesso ao microfone ou ao som do Mac."
            }
        }
    }

    private(set) var input = Input.system

    enum Mode: String, CaseIterable {
        case apple = "Apple · Local"
        case meter = "Só medidor"
        case openAI = "OpenAI · Nuvem"

        static var preferred: Self {
            if #available(macOS 26, *) { return .apple }
            return .meter
        }
    }
    private(set) var mode = Mode.preferred
    var transcribing: Bool { mode != .meter }
    var sourceLabel: String {
        if input == .application, let source { return source.name }
        return ui(input.rawValue)
    }

    var startTitle: String {
        switch mode {
        case .apple: "Iniciar transcrição"
        case .meter: "Iniciar captura"
        case .openAI: "Enviar e transcrever"
        }
    }
    private(set) var profiles: InterviewProfiles
    private let profileDefaults: UserDefaults

    init(profileDefaults: UserDefaults = .standard) {
        self.profileDefaults = profileDefaults
        profiles = InterviewProfiles.load(from: profileDefaults)
    }

    var canEditProfiles: Bool { phase == .idle || phase == .ready }

    @discardableResult
    func updateProfiles(_ edit: (inout InterviewProfiles) -> Bool) -> Bool {
        guard canEditProfiles else { return false }
        var next = profiles
        guard edit(&next), next.persist(to: profileDefaults) else { return false }
        profiles = next
        return true
    }

    let coach = InterviewCoach()
    let translation = QuestionTranslation()
    private(set) var heldReading: CompactReading?

    var compactReading: CompactReading? {
        if let heldReading { return heldReading }
        guard mode == .apple, isMonitoring, coach.status == .ready,
              let focus = coach.focus, coach.busy || !coach.answer.isEmpty else { return nil }
        return CompactReading(id: String(coach.answerVersion), question: focus.text, answer: coach.answer,
                              caution: coach.gap?.reason, style: coach.style, generating: coach.busy)
    }

    var newerAnswer: Bool {
        guard let heldReading else { return false }
        return heldReading.id != String(coach.answerVersion) && !coach.answer.isEmpty
    }

    func toggleReadingHold() {
        if heldReading != nil { heldReading = nil }
        else if phase == .listening, let reading = compactReading, !reading.generating { heldReading = reading }
    }

    var questionTurn: Transcript.Turn? {
        guard mode == .apple else { return nil }
        if let focus = coach.focus, transcript.turns.contains(where: { $0.id == focus.id }) { return focus }
        guard let last = transcript.turns.last(where: { $0.final && !InterviewRequest.isAcknowledgement($0.text) }),
              InterviewCue(last.text) != .fragment else { return nil }
        return last
    }
    @ObservationIgnored private var native: (any LocalSpeech)?
    @ObservationIgnored var makeNative: @MainActor () throws -> any LocalSpeech = {
        guard #available(macOS 26, *) else { throw CaptureFailure.appleUnavailable }
        return AppleSpeech()
    }
    private(set) var transcript = Transcript()
    private(set) var pendingTranscript: TranscriptExport?

    func dismissTranscript() {
        guard phase == .idle else { return }
        pendingTranscript = nil
    }
    @ObservationIgnored private var client: RealtimeClient?
    @ObservationIgnored var makeSocket: @MainActor () async throws -> any RealtimeSocket = { @MainActor in
        let key = try await APIKeyStore.shared.read()
        return OpenAISocket(key: key)
    }

    func setMode(_ value: Mode) {
        guard (phase == .idle || phase == .ready), input != .simulation else { return }
        mode = value
        authorized = false
    }

    enum Phase: Equatable {
        case idle, choosing, ready, starting, listening, pausing, paused, stopping
        case failed(CaptureFailure)
    }

    private(set) var phase = Phase.idle {
        didSet { if phase != oldValue { onPhaseChange() } }
    }
    var authorized = false
    private(set) var reading: MeterReading?
    private(set) var peakHold: Double = -120
    private(set) var lastSignal: TimeInterval?
    private(set) var startedAt: TimeInterval = 0
    private(set) var elapsed: TimeInterval = 0
    private(set) var source: (any AudioSource)?
    var onPhaseChange: () -> Void = {}
    var presentPicker: () -> Void = {}
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var peakUntil: TimeInterval = 0
    @ObservationIgnored private var transition: Task<Void, Never>?

    var isMonitoring: Bool {
        switch phase {
        case .starting, .listening, .pausing, .paused, .stopping: true
        default: false
        }
    }

    var mayBeCapturing: Bool { isMonitoring && phase != .paused }
    var status: String {
        switch phase {
        case .idle: "Inativo"
        case .choosing: "Escolhendo aplicativo"
        case .ready: "Aguardando início"
        case .starting: mode == .apple ? "Preparando…" : "Conectando…"
        case .listening: transcribing ? "Transcrevendo" : "Ouvindo"
        case .pausing: "Pausando…"
        case .paused: "Em pausa"
        case .stopping: "Encerrando…"
        case .failed: "Captura interrompida"
        }
    }

    var canPause: Bool { phase == .listening || phase == .paused }

    func select(_ input: Input) {
        guard phase == .idle else { return }
        self.input = input
        if input == .simulation && mode == .openAI { mode = .preferred }
        authorized = false
        if input == .application { choose() }
    }

    /// Called only by the explicit start button on the system-audio screen.
    func startSystem(_ system: any AudioSource = SystemAudio()) {
        guard input == .system, phase == .idle, pendingTranscript == nil else { return }
        source = system
        connect(system)
    }

    func choose() {
        guard !isMonitoring, phase != .choosing, !canReconnect, pendingTranscript == nil else { return }
        input = .application
        authorized = false
        source = nil
        phase = .choosing
        presentPicker()
    }

    func selected(_ result: Result<any AudioSource, CaptureFailure>?) {
        guard phase == .choosing else { return }
        switch result {
        case .success(let selected):
            source = selected
            phase = .ready
        case .failure(let failure):
            phase = .failed(failure)
        case nil:
            phase = .idle
        }
    }

    func start() {
        guard let source, phase == .paused || (phase == .ready && authorized) else { return }
        connect(source)
    }

    private func connect(_ source: any AudioSource) {
        generation += 1
        let token = generation
        phase = .starting
        transition = Task { [self] in
            guard token == generation else { return }
            do {
                if mode == .apple {
                    coach.profile = profiles.selected?.context ?? InterviewProfile()
                    let local = try makeNative()
                    native = local
                    coach.refresh()
                    try await local.start { [weak self] text, final in
                        guard let self, token == generation else { return }
                        transcript.replacePartial(text, final: final)
                        if final && !text.isEmpty { coach.suggest(transcript, automatic: true) }
                    } onFailure: { [weak self] error in
                        self?.receive(.failed(error), token: token)
                    }
                } else if mode == .openAI {
                    let socket = try await makeSocket()
                    guard token == generation else { socket.close(); return }
                    let live = RealtimeClient(socket: socket)
                    client = live
                    try await live.start { [weak self] event in
                        guard let self, token == generation else { return }
                        transcript.apply(event)
                    } onFailure: { [weak self] error in
                        self?.receive(.failed(error), token: token)
                    }
                }
                guard token == generation else { return }
                try await source.start(speech: native?.buffer ?? client?.buffer) { [weak self] event in
                    self?.receive(event, token: token)
                }
                guard token == generation else { return }
                startedAt = ProcessInfo.processInfo.systemUptime
                phase = .listening
                if mode == .apple { coach.prepare(style: coach.style) }
            } catch {
                guard token == generation else { return }
                finish(.failed(error as? CaptureFailure ?? (mode == .apple ? .appleSpeech : mode == .openAI ? .network : .start)))
            }
        }
    }

    private func receive(_ event: AudioEvent, token: Int) {
        guard token == generation else { return }
        switch event {
        case .level(let value):
            guard phase == .listening, value.timestamp >= startedAt,
                  value.timestamp >= (reading?.timestamp ?? 0) else { return }
            reading = value
            if value.rms > -65 { lastSignal = value.timestamp }
            if value.peak >= peakHold || value.timestamp >= peakUntil {
                peakHold = value.peak
                peakUntil = value.timestamp + 0.75
            }
        case .failed(let failure):
            finish(.failed(failure))
        }
    }

    private func recoverable(_ destination: Phase) -> Bool {
        guard case .failed(let issue) = destination else { return false }
        switch mode {
        case .apple: return issue == .appleSpeech || issue == .backlog
        case .openAI: return issue == .network || issue == .backlog
        case .meter: return false
        }
    }

    var canReconnect: Bool { source != nil && recoverable(phase) }

    func reconnect() {
        guard canReconnect, let source else { return }
        connect(source)
    }

    func togglePause() {
        if phase == .listening { finish(.paused) }
        else if phase == .paused { start() }
    }

    func prepareForSleep() {
        if phase == .listening { finish(.paused) }
        else if phase == .starting { end() }
    }

    func end() {
        finish(.idle)
    }

    private func finish(_ destination: Phase) {
        heldReading = nil
        if phase == .listening {
            elapsed += max(0, ProcessInfo.processInfo.systemUptime - startedAt)
        }
        generation += 1
        let token = generation
        if phase == .starting && native != nil { transition?.cancel() }
        native?.close()
        native = nil
        coach.stop(clear: destination != .paused)
        if destination != .paused { coach.profile = InterviewProfile() }
        translation.clear()
        client?.close()
        client = nil
        if destination == .idle && mode == .openAI {
            mode = .preferred
        }
        let previous = transition
        let stream = source
        let shouldStop = phase == .starting || phase == .listening
        reading = nil
        lastSignal = nil
        peakHold = -120
        peakUntil = 0
        // A missing model on first launch belongs in Settings. Once listening,
        // keep only completed turns and the selected source for a manual retry.
        let reconnectable = recoverable(destination) && (mode == .openAI || phase == .listening || elapsed > 0)
        if destination != .paused && !reconnectable {
            if pendingTranscript == nil {
                pendingTranscript = TranscriptExport(transcript, language: InterfaceSettings.shared.language)
            }
            transcript = Transcript()
            elapsed = 0
            authorized = false
            source = nil
        } else {
            transcript.discardPending()
        }
        guard mayBeCapturing else {
            phase = destination
            return
        }
        phase = destination == .paused ? .pausing : .stopping
        transition = Task {
            // Stop even if an in-flight start completed after the user cancelled.
            await previous?.value
            if shouldStop { await stream?.stop() }
            guard generation == token else { return }
            phase = destination
        }
    }

    func waitForTransition() async {
        while phase == .starting || phase == .pausing || phase == .stopping {
            await transition?.value
        }
    }
}
