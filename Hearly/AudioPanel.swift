import SwiftUI

struct TranscriptionMenu: View {
    let audio: AudioMonitor
    let palette: Palette

    var body: some View {
        HStack {
            Label(ui("Transcrição"), systemImage: "captions.bubble")
            Spacer()
            Menu {
                ForEach(AudioMonitor.Mode.allCases, id: \.self) { mode in
                    Button(ui(mode.rawValue)) { audio.setMode(mode) }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(ui(audio.mode.rawValue))
                    Image(systemName: "chevron.up.chevron.down").font(.caption)
                }.frame(minHeight: 28)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .foregroundStyle(palette.accent)
            .accessibilityLabel(ui("Transcrição, ") + ui(audio.mode.rawValue))
        }
    }
}

struct AudioPanel: View {
    let model: HearlyModel
    let palette: Palette
    @AppStorage("translate") private var translate = true
    @AppStorage("font") private var font = 18.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var audio: AudioMonitor { model.audio }

    private struct TranslationKey: Equatable {
        let turn: Transcript.Turn?
        let revision: Int
    }

    var body: some View {
        let turn = model.expanded && translate && audio.phase == .listening ? audio.questionTurn : nil
        content.task(id: TranslationKey(turn: turn, revision: audio.translation.languageRevision)) {
            await audio.translation.update(turn)
        }
    }

    @ViewBuilder private var content: some View {
        switch audio.phase {
        case .idle: EmptyView()
        case .choosing: waiting
        case .ready: review
        case .failed(let failure): errorView(failure)
        default: monitor
        }
    }

    private var waiting: some View {
        VStack(spacing: 14) {
            ProgressView().controlSize(.small)
            Text(ui("Escolha um aplicativo no seletor do macOS."))
            Button(ui("Cancelar")) { audio.end() }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: audio.mode == .apple ? 5 : 8) {
            HStack {
                Label(audio.source?.name ?? "", systemImage: "waveform")
                    .lineLimit(1).truncationMode(.middle)
                Spacer()
                Button(ui("Trocar")) { audio.choose() }.buttonStyle(.plain).foregroundStyle(palette.accent)
            }
            .padding(.horizontal, 12).frame(height: 38)
            .background(palette.control, in: RoundedRectangle(cornerRadius: 10))
            TranscriptionMenu(audio: audio, palette: palette)
            if audio.mode == .apple { InterviewProfileMenu(model: model) }
            Text(audio.mode == .openAI
                 ? ui("O áudio de todas as abas do app será enviado à OpenAI. API paga. Sem microfone.")
                 : audio.mode == .apple ? ui("Inclui todas as abas do app. Sem envio de áudio. O macOS pode baixar o modelo de inglês.")
                 : ui("Inclui todas as abas do app. Sem microfone ou envio de áudio."))
                .font(.system(size: 12)).foregroundStyle(palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            Toggle(ui("Tenho autorização para captar esse áudio"), isOn: Bindable(audio).authorized)
                .toggleStyle(.checkbox).font(.system(size: 12))
            Spacer(minLength: 0)
            HStack {
                Button(ui("Voltar")) { audio.end() }.buttonStyle(.plain).frame(width: 64)
                primary(ui(audio.startTitle), symbol: "waveform", enabled: audio.authorized) { audio.start() }
                    .disabled(!audio.authorized)
            }
        }.padding(.horizontal, 16).padding(.vertical, 12)
    }

    private func primary(_ text: String, symbol: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(text, systemImage: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(enabled ? palette.onAccent : palette.text)
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(enabled ? palette.accent : palette.control, in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain)
    }

    private func errorView(_ issue: CaptureFailure) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(audio.transcribing ? ui("Transcrição interrompida") : ui("Captura indisponível"), systemImage: "exclamationmark.triangle")
                .font(.headline).foregroundStyle(palette.amber)
            if audio.canReconnect && audio.mode == .apple {
                Text(issue == .backlog ? ui("A transcrição ficou atrasada.") : ui("O transcritor da Apple parou."))
                Text(ui("O áudio pendente foi descartado. Retome a mesma fonte para continuar com as falas concluídas."))
                    .foregroundStyle(palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(ui(issue.message)).fixedSize(horizontal: false, vertical: true)
            }
            if issue == .permission || issue == .start {
                Button(ui("Abrir Ajustes do Sistema")) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                        NSWorkspace.shared.open(url)
                    }
                }.buttonStyle(.plain).foregroundStyle(palette.accent)
            }
            Spacer(minLength: 0)
            HStack {
                Button(audio.canReconnect ? ui("Encerrar") : ui("Voltar")) { audio.end() }.buttonStyle(.plain).frame(width: 64)
                if audio.canReconnect {
                    primary(audio.mode == .apple ? ui("Retomar no Mac") : ui("Reconectar à OpenAI"), symbol: "arrow.clockwise") {
                        audio.reconnect()
                    }
                } else if issue == .englishMissing || issue == .appleSpeech || issue == .appleUnavailable {
                    primary(ui("Modelos da Apple"), symbol: "waveform") {
                        audio.end()
                        model.settings(.apple)
                    }
                } else if issue.needsSettings {
                    primary(ui("Revisar conexão"), symbol: "key") {
                        audio.end()
                        audio.setMode(.openAI)
                        model.settings(.cloud)
                    }
                } else if audio.transcribing {
                    primary(ui("Preparar sessão"), symbol: "arrow.clockwise") { audio.end() }
                } else if audio.input == .system {
                    primary(ui("Tentar novamente"), symbol: "arrow.clockwise") {
                        audio.end()
                        audio.startSystem()
                    }
                } else if issue != .unavailable {
                    primary(ui("Escolher aplicativo"), symbol: "arrow.clockwise") { audio.choose() }
                }
            }
        }.padding(16)
    }

    private var monitor: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let now = ProcessInfo.processInfo.systemUptime
            let paused = audio.phase == .paused
            let reading = audio.reading.flatMap { now - $0.timestamp < 0.8 ? $0 : nil }
            let seconds = Int(audio.elapsed + (audio.phase == .listening ? max(0, now - audio.startedAt) : 0))
            VStack(spacing: 0) {
                if !model.expanded, let item = audio.compactReading {
                    CompactAnswerView(model: model, reading: item, palette: palette).id(item.id)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(audio.sourceLabel, systemImage: audio.input == .system ? "speaker.wave.2" : "macwindow")
                                .lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Text(audio.mode == .apple ? ui("Inglês · Neste Mac") : audio.transcribing ? ui("Inglês · OpenAI") : ui("Somente local")).foregroundStyle(palette.muted).font(.caption)
                        }
                        if audio.transcribing {
                            transcriptCard(reading, now: now)
                        } else {
                            levelCard(reading)
                            Text(hint(reading, now: now)).font(.system(size: 12)).foregroundStyle(palette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, model.expanded ? 7 : 12)
                    Spacer(minLength: 0)
                }
                palette.line.frame(height: 1)
                HStack(spacing: 8) {
                    Label(ui(audio.status), systemImage: paused ? "pause.fill" : "waveform")
                        .foregroundStyle(paused ? palette.amber : palette.accent)
                    Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                        .foregroundStyle(palette.muted).monospacedDigit()
                    Spacer(minLength: 0)
                    if audio.canPause {
                        Button { model.togglePause() } label: {
                            Label(paused ? ui("Retomar") : ui("Pausar"), systemImage: paused ? "play.fill" : "pause.fill")
                                .padding(.horizontal, 10).frame(height: 30)
                                .foregroundStyle(paused ? palette.onAccent : palette.text)
                                .background(paused ? palette.accent : palette.control, in: RoundedRectangle(cornerRadius: 8))
                        }.buttonStyle(.plain).help(model.shortcuts.help(paused ? ui("Retomar") : ui("Pausar"), .pause))
                    }
                    IconButton(symbol: "stop.fill", title: ui("Encerrar captura"), action: model.endSession)
                        .disabled(audio.phase == .stopping)
                        .foregroundStyle(palette.coral).frame(width: 32, height: 30)
                        .background(palette.coral.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                }
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 16).frame(height: !model.expanded && audio.mode == .apple ? 44 : 50)
            }
        }
    }

    private func transcriptCard(_ reading: MeterReading?, now: Double) -> some View {
        let turns = audio.transcript.turns.filter { !$0.text.isEmpty }
        return VStack(alignment: .leading, spacing: 8) {
            if turns.isEmpty {
                Text(audio.phase == .listening ? ui("Aguardando fala em inglês…") : ui(audio.status))
                    .font(.system(size: 16, weight: .medium))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(turns) { turn in
                            speechLine(turn)
                            if model.expanded && translate && turn.id == audio.translation.turnID {
                                translatedLine
                            }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 42, maxHeight: audio.coach.answer.isEmpty ? .infinity : model.expanded ? 148 : 44)
                .defaultScrollAnchor(.bottom)
                .defaultScrollAnchor(.top, for: .alignment)
            }
            if audio.mode == .apple {
                suggestion
            }
            if audio.mode != .apple || turns.isEmpty || (model.expanded && audio.coach.answer.isEmpty) {
                HStack {
                    Image(systemName: "waveform")
                    Text(hint(reading, now: now)).lineLimit(2)
                }.font(.caption).foregroundStyle(palette.muted)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 12)
        .background(palette.well, in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder private func speechLine(_ turn: Transcript.Turn) -> some View {
        let text = Text(verbatim: turn.text)
            .font(.system(size: audio.coach.answer.isEmpty ? 17 : 15, weight: .medium))
            .lineSpacing(2)
            .foregroundStyle(turn.final ? palette.text : palette.accent)
            .fixedSize(horizontal: false, vertical: true)
        if model.expanded && audio.mode == .apple && turn.final && audio.phase == .listening {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                text
                Spacer(minLength: 0)
                Button {
                    audio.coach.suggest(audio.transcript, turnID: turn.id)
                } label: {
                    Image(systemName: "scope")
                        .foregroundStyle(audio.questionTurn?.id == turn.id ? palette.accent : palette.muted)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .help(ui("Usar esta fala como pergunta"))
                .accessibilityLabel(ui("Usar como pergunta: ") + turn.text)
            }
        } else { text }
    }

    private var translatedLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("PT").font(.system(size: 10, weight: .bold)).foregroundStyle(palette.accent)
            switch audio.translation.result {
            case .waiting: EmptyView()
            case .translating: Text(ui("Traduzindo…"))
            case .text(let text): Text(verbatim: text).fixedSize(horizontal: false, vertical: true)
            case .needsLanguages:
                Button(ui("Preparar tradução no Mac")) { model.settings(.apple) }
                    .buttonStyle(.plain).foregroundStyle(palette.accent)
            case .unavailable: Text(ui("Tradução indisponível neste Mac"))
            case .failed:
                Button(ui("Tentar traduzir novamente")) { audio.translation.refresh() }
                    .buttonStyle(.plain).foregroundStyle(palette.accent)
            }
        }.font(.system(size: 14)).foregroundStyle(palette.muted)
    }

    @ViewBuilder private var suggestion: some View {
        let coach = audio.coach
        let ready = audio.phase == .listening
        let hasFinal = audio.transcript.turns.contains { $0.final }
        if coach.status != .ready {
            Button { model.settings(.apple) } label: {
                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                    Text(ui(coach.status.rawValue)).lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                }
            }.buttonStyle(.plain).font(.caption).foregroundStyle(palette.amber)
                .task {
                    while !Task.isCancelled && coach.status != .ready {
                        do { try await Task.sleep(for: .seconds(5)) } catch { return }
                        coach.refresh()
                    }
                }
        } else if hasFinal {
            palette.line.frame(height: 1)
            HStack(spacing: 6) {
                if let gap = coach.gap {
                    Label(ui("Sem confirmação"), systemImage: "exclamationmark.triangle")
                        .foregroundStyle(palette.amber).help(ui(gap.reason)).accessibilityHint(ui(gap.reason))
                } else {
                    Label(ui("Sugestão"), systemImage: "sparkles").foregroundStyle(palette.accent)
                }
                if coach.busy { ProgressView().controlSize(.mini) }
                Spacer(minLength: 0)
                Menu {
                    ForEach(Style.allCases, id: \.self) { style in
                        Button(ui(style.rawValue)) { coach.suggest(audio.transcript, style: style) }
                    }
                } label: { Text(ui(coach.style.rawValue)) }
                    .menuStyle(.borderlessButton).fixedSize().disabled(!ready)
                Button { coach.suggest(audio.transcript) } label: {
                    if coach.answer.isEmpty && !coach.busy { Text(ui("Gerar")) }
                    else { Image(systemName: "arrow.clockwise") }
                }.buttonStyle(.plain).accessibilityLabel(ui("Gerar sugestão"))
                    .help(model.shortcuts.help(ui("Gerar sugestão"), .suggest))
                    .disabled(!ready || coach.busy)
            }.font(.system(size: 12, weight: .medium))
            if let problem = coach.problem {
                Text(ui(problem)).font(.caption).foregroundStyle(palette.amber)
            } else if !coach.answer.isEmpty {
                ScrollView {
                    Text(verbatim: coach.answer)
                        .font(.system(size: CGFloat(font), weight: .medium))
                        .lineSpacing(2).frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }.id(coach.question).frame(minHeight: 32).layoutPriority(1)
            }
        }
    }

    private func levelCard(_ reading: MeterReading?) -> some View {
        let rms = reading?.rms ?? -120
        let peak = reading == nil ? -120 : audio.peakHold
        return VStack(spacing: 9) {
            HStack {
                Text(ui("Nível de áudio")).fontWeight(.medium)
                Spacer()
                Text(rms <= -90 ? "— dBFS" : String(format: "%.1f dBFS", rms))
                    .monospacedDigit().foregroundStyle(palette.accent)
            }
            if reduceMotion {
                Text(rms < -65 ? ui("Sem sinal") : ui("Sinal presente"))
                    .font(.caption).frame(height: 18)
            } else {
                bars(rms: rms, peak: peak)
            }
            HStack {
                if let reading {
                    let rate = Double(reading.rate) / 1000
                    Text("\(rate.formatted(.number.precision(.fractionLength(0...2)))) kHz · \(reading.channels == 2 ? ui("Estéreo") : "Mono")")
                } else {
                    Text(ui("Microfone desligado"))
                }
                Spacer()
                Text(peak <= -90 ? ui("Pico —") : String(format: ui("Pico %.1f dBFS"), peak)).monospacedDigit()
            }.font(.caption).foregroundStyle(palette.muted)
        }
        .padding(12).background(palette.well, in: RoundedRectangle(cornerRadius: 14))
    }

    private func bars(rms: Double, peak: Double) -> some View {
        HStack(spacing: 3) {
            ForEach(0..<36, id: \.self) { index in
                let threshold = -60 + Double(index) * 60 / 36
                let active = rms > threshold || (peak > threshold && peak <= threshold + 60.0 / 36)
                let tint = threshold >= -3 ? palette.coral : threshold >= -12 ? palette.amber : palette.accent
                Capsule().fill(active ? tint : palette.text.opacity(0.12))
                    .frame(height: 18)
            }
        }.accessibilityHidden(true)
    }

    private func hint(_ value: MeterReading?, now: TimeInterval) -> String {
        switch audio.phase {
        case .paused: return ui("Captura pausada. O áudio deste intervalo será ignorado.")
        case .listening:
            guard let value else {
                if now - audio.startedAt < 2 { return ui("Aguardando áudio…") }
                return audio.input == .system
                    ? ui("Sem amostras. Verifique o som do Mac e a permissão de áudio do sistema.")
                    : ui("Sem amostras. Confira a fonte ou selecione o app novamente.")
            }
            if audio.peakHold >= -0.1 { return ui("Pico próximo ao limite. Verifique se o som está distorcido.") }
            if now - (audio.lastSignal ?? audio.startedAt) > 1.5 {
                return ui("Sinal muito baixo. Verifique se há som na fonte.")
            }
            if audio.lastSignal == nil { return ui("Aguardando sinal…") }
            if value.gaps > 0 { return String(format: ui("Sinal recebido · Descontinuidades detectadas: %d"), Int(value.gaps)) }
            if audio.transcribing { return ui("Sinal recebido · Microfone desligado") }
            return ui("Sinal recebido. O áudio não é gravado nem enviado.")
        default: return ui(audio.status)
        }
    }
}
