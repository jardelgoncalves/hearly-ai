import SwiftUI

struct PanelView: View {
    let model: HearlyModel
    @AppStorage("theme") private var theme = Theme.dark
    @AppStorage("font") private var font = 18.0
    @AppStorage("translate") private var translate = true
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var history = false
    @State private var more = false

    private var palette: Palette { Palette(dark: (theme.scheme ?? systemScheme) == .dark) }
    private var session: Session { model.session }
    private var paused: Bool { session.phase == .paused }
    private var divider: some View { palette.line.frame(height: 1) }

    var body: some View {
        VStack(spacing: 0) {
            header
            divider
            if model.audio.phase != .idle {
                AudioPanel(model: model, palette: palette)
            } else if let export = model.audio.pendingTranscript {
                TranscriptReview(audio: model.audio, export: export, palette: palette)
            } else if let turn = session.turn {
                if !model.expanded, let reading = session.reading {
                    CompactAnswerView(model: model, reading: reading, palette: palette).id(reading.id)
                } else {
                    conversation(turn)
                }
                divider
                footer
            } else {
                home
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(palette.text)
        .background { PanelBackground(palette: palette) }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(palette.text.opacity(contrast == .increased ? 0.5 : 0.12), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .tint(palette.accent)
        .environment(\.colorScheme, theme.scheme ?? systemScheme)
        .environment(\.locale, Locale(identifier: InterfaceSettings.shared.language.rawValue))
        .alert(ui("Recolher o Hearly?"), isPresented: Bindable(model).confirmHide) {
            if model.audio.phase == .listening {
                Button(ui("Pausar e recolher")) {
                    model.togglePause()
                    model.hidePanel()
                }
                if model.showIcon {
                    Button(ui("Continuar capturando")) { model.hideWhileListening() }
                }
            } else {
                Button(model.audio.transcript.allTurns.isEmpty ? ui("Encerrar e recolher") : ui("Encerrar e revisar")) {
                    model.endSession()
                    if model.audio.pendingTranscript == nil { model.hidePanel() }
                }
            }
            Button(ui("Cancelar"), role: .cancel) {}
        } message: {
            Text(ui("Recolher mantém a captura e qualquer envio ativo. Use a onda na barra de menus para controlar a sessão."))
        }
        .onChange(of: model.expanded) { history = false }
        .onChange(of: session.active) { history = false }
    }

    private var compactSession: Bool {
        !model.expanded && (session.active || (model.audio.isMonitoring && model.audio.mode == .apple))
    }

    private var header: some View {
        HStack(spacing: 4) {
            HStack(spacing: 8) {
                Wave().foregroundStyle(palette.accent)
                Text("Hearly").font(.system(size: 16, weight: .semibold)).foregroundStyle(palette.text).fixedSize()
                if !model.expanded, model.audio.compactReading != nil {
                    let source = model.audio.sourceLabel
                    palette.line.frame(width: 1, height: 22)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: source).font(.system(size: 11, weight: .medium))
                            .lineLimit(1).truncationMode(.middle)
                        Text(ui("Inglês · Neste Mac")).font(.system(size: 10))
                    }
                    .help(source)
                }
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())
            if session.active || (model.audio.isMonitoring && model.audio.transcribing) {
                IconButton(symbol: model.expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                           title: model.shortcuts.help(model.expanded ? ui("Modo compacto") : ui("Expandir"), .expand)) {
                    model.expanded.toggle()
                }
            }
            PanelSizeMenu(model: model)
            IconButton(symbol: "slider.horizontal.3", title: ui("Ajustes"), action: model.openSettings)
            IconButton(symbol: "minus", title: model.shortcuts.help(ui("Recolher Hearly"), .panel), action: model.requestHide)
        }
        .foregroundStyle(palette.muted)
        .padding(.leading, 16).padding(.trailing, 10).frame(height: compactSession ? 42 : 48)
    }

    private func explanation(_ audio: AudioMonitor) -> String {
        guard audio.input == .system else { return ui(audio.input.explanation) }
        switch audio.mode {
        case .apple: return ui("Autorizo captar o som do Mac, incluindo abas e alertas. O macOS pode baixar o modelo de inglês.")
        case .openAI: return ui("Ao iniciar, autorizo enviar o som do Mac, inclusive abas e alertas, à OpenAI. API paga. Sem microfone.")
        case .meter: return ui(audio.input.explanation)
        }
    }

    private var home: some View {
        let audio = model.audio
        let showProfiles = audio.mode == .apple && audio.input != .simulation
        let tight = model.currentSize.height < 390 || model.currentSize.width < 420
        let rowHeight: CGFloat = tight ? (showProfiles ? 32 : 40) : (showProfiles ? 46 : 54)
        return VStack(alignment: .leading, spacing: tight ? 6 : 15) {
            Text(ui("Preparar sessão"))
                .font(.system(size: tight ? 20 : 24, weight: .semibold)).tracking(-0.4)
            VStack(spacing: 0) {
                HStack {
                    Label(ui("Fonte"), systemImage: "waveform")
                    Spacer()
                    Menu {
                        ForEach(AudioMonitor.Input.allCases, id: \.self) { input in
                            Button(ui(input.rawValue)) { audio.select(input) }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(ui(audio.input.rawValue))
                            Image(systemName: "chevron.up.chevron.down").font(.caption)
                        }.frame(minHeight: 28)
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .accessibilityLabel(ui("Fonte, ") + ui(audio.input.rawValue))
                }.frame(height: rowHeight)
                divider
                HStack {
                    if audio.input == .simulation {
                        Label(ui("Perfil"), systemImage: "person.crop.circle")
                        Spacer()
                        Menu {
                            ForEach(Profile.allCases, id: \.self) { profile in
                                Button(ui(profile.rawValue)) { model.session.select(profile) }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(ui(session.profile.rawValue))
                                Image(systemName: "chevron.up.chevron.down").font(.caption)
                            }
                            .frame(minHeight: 28)
                        }
                        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                        .accessibilityLabel(ui("Perfil, ") + ui(session.profile.rawValue))
                    } else {
                        TranscriptionMenu(audio: audio, palette: palette)
                    }
                }.frame(height: rowHeight)
                if showProfiles {
                    divider
                    InterviewProfileMenu(model: model).frame(height: rowHeight)
                }
            }
            .font(.system(size: tight ? 13 : 15, weight: .medium))
            .padding(.horizontal, tight ? 12 : 16)
            .background(palette.well, in: RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13).strokeBorder(palette.line, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            Label(explanation(audio), systemImage: audio.mode == .openAI ? "cloud" : "lock")
                .font(.system(size: tight ? 12 : 13)).lineSpacing(3).foregroundStyle(palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button {
                switch audio.input {
                case .system: audio.startSystem()
                case .application: audio.choose()
                case .simulation: model.session.start()
                }
            } label: {
                Label(audio.input == .system ? ui(audio.startTitle) : ui(audio.input.action), systemImage: audio.input == .simulation ? "play.fill" : "waveform")
                    .font(.system(size: tight ? 14 : 15, weight: .semibold))
                    .foregroundStyle(palette.onAccent)
                    .frame(maxWidth: .infinity, minHeight: tight ? 38 : 44)
                    .background(palette.accent.gradient, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
        }.padding(.horizontal, tight ? 16 : 20).padding(.vertical, tight ? 9 : 16)
    }

    private func conversation(_ turn: Turn) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if model.expanded {
                        HStack {
                            Text("\(ui(session.profile.rawValue)) · \(session.index + 1) \(ui("de")) \(session.profile.turns.count)").foregroundStyle(palette.muted)
                            Spacer()
                            Button { history.toggle() } label: {
                                Label(history ? ui("Voltar à sugestão") : ui("Conversa"), systemImage: "clock.arrow.circlepath")
                                    .padding(.horizontal, 9).frame(height: 28)
                                    .foregroundStyle(palette.accent)
                                    .background(palette.well, in: RoundedRectangle(cornerRadius: 8))
                            }.buttonStyle(.plain)
                        }.font(.system(size: 12, weight: .medium))
                    }
                    if history {
                        ForEach(0...session.index, id: \.self) { index in
                            let item = session.profile.turns[index]
                            question(item)
                            divider
                        }
                    } else {
                        question(turn)
                        suggestion
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .id("turn")
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentSize.height - geometry.visibleRect.maxY > 2
            } action: { _, overflow in more = overflow }
            .overlay(alignment: .bottomTrailing) {
                if more {
                    Button {
                        proxy.scrollTo("turn", anchor: .bottom)
                    } label: {
                        Label(ui("Ver mais"), systemImage: "chevron.down")
                            .font(.caption).padding(.horizontal, 8).frame(height: 28)
                            .foregroundStyle(palette.accent)
                            .background(palette.base, in: Capsule())
                            .overlay(Capsule().stroke(palette.line))
                    }.buttonStyle(.plain).padding(6)
                }
            }
            .onChange(of: session.index) {
                history = false
                proxy.scrollTo("turn", anchor: .top)
            }
            .onChange(of: history) { proxy.scrollTo("turn", anchor: .top) }
        }
    }

    private func question(_ turn: Turn) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(ui("Entrevistador"), systemImage: "ellipsis.bubble")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(palette.muted)
            Text(turn.question).font(.system(size: 15)).lineSpacing(2)
            if model.expanded && translate {
                Text(turn.translation).foregroundStyle(palette.muted)
            }
        }
    }

    private var suggestion: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Label(ui("Sugestão"), systemImage: "sparkles").foregroundStyle(palette.accent)
                Spacer()
                Menu {
                    ForEach(Style.allCases, id: \.self) { style in
                        Button(ui(style.rawValue)) { model.session.changeStyle(style) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(ui(session.style.rawValue))
                        Image(systemName: "chevron.down").font(.caption2)
                    }.frame(minHeight: 28)
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel(ui("Estilo, ") + ui(session.style.rawValue))
                .disabled(paused)
                IconButton(symbol: "arrow.clockwise", title: model.shortcuts.help(ui("Outra versão"), .suggest)) { model.session.regenerate() }
                    .disabled(paused)
            }
            .foregroundStyle(palette.muted).font(.system(size: 12, weight: .medium))
            Text(session.answer ?? "")
                .font(.system(size: font, weight: .medium))
                .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14).padding(.top, 6).padding(.bottom, 13)
        .background(palette.well, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(palette.text.opacity(contrast == .increased ? 0.5 : 0.08))
                .allowsHitTesting(false)
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Label(paused ? ui("Em pausa") : ui("Simulação"), systemImage: paused ? "pause.fill" : "waveform")
                .foregroundStyle(paused ? palette.amber : palette.accent)
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let seconds = Int(session.elapsed(at: ProcessInfo.processInfo.systemUptime))
                Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                    .monospacedDigit().foregroundStyle(palette.muted)
            }
            Spacer(minLength: 0)
            if session.hasNext {
                IconButton(symbol: "forward.end.fill", title: ui("Próxima pergunta")) { model.session.next() }
                    .disabled(paused)
            }
            Button { model.session.togglePause() } label: {
                Label(paused ? ui("Retomar") : ui("Pausar"), systemImage: paused ? "play.fill" : "pause.fill")
                    .padding(.horizontal, 10).frame(height: 30)
                    .foregroundStyle(paused ? palette.onAccent : palette.text)
                    .background(paused ? palette.accent : palette.control, in: RoundedRectangle(cornerRadius: 8))
            }.buttonStyle(.plain).help(model.shortcuts.help(paused ? ui("Retomar") : ui("Pausar"), .pause))
            IconButton(symbol: "stop.fill", title: ui("Encerrar simulação")) { model.session.end() }
                .foregroundStyle(palette.coral).frame(width: 32, height: 30)
                .background(palette.coral.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        }
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 16).frame(height: compactSession ? 44 : 50)
    }
}
