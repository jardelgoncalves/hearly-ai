import SwiftUI
import Translation

enum Theme: String, CaseIterable {
    case dark = "Escuro", light = "Claro", system = "Sistema"

    var scheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}

struct Palette {
    let dark: Bool

    func color(_ darkValue: Int, _ lightValue: Int) -> Color {
        let value = dark ? darkValue : lightValue
        return Color(.sRGB, red: Double(value >> 16) / 255,
                     green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255)
    }

    var base: Color { color(0x08090A, 0xF6F6F7) }
    var control: Color { color(0x1D1E20, 0xDFDFE1) }
    var well: Color { color(0x151617, 0xFFFFFF) }
    var text: Color { color(0xF7F7F7, 0x1C1C1D) }
    var muted: Color { color(0xB8B9BD, 0x545457) }
    var accent: Color { color(0x60E49B, 0x086937) }
    var onAccent: Color { color(0x092B17, 0xFFFFFF) }
    var amber: Color { color(0xF8CB81, 0x835000) }
    var coral: Color { color(0xFF9B9F, 0xAC243E) }
    var line: Color { color(0x2B2C2F, 0xD5D5D7) }
}

/// Keep the desktop blur active while the user is working in another app.
private struct DesktopBlur: NSViewRepresentable {
    let dark: Bool

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.material = .hudWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = 20
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    }
}

struct PanelBackground: View {
    let palette: Palette
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if reduceTransparency || contrast == .increased {
            palette.base
        } else {
            DesktopBlur(dark: palette.dark)
                .overlay(palette.base.opacity(palette.dark ? 0.946 : 0.82))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

struct Wave: View {
    var body: some View {
        HStack(spacing: 1.7) {
            ForEach([5, 15, 9, 19, 7], id: \.self) { height in
                Capsule().frame(width: 2.4, height: CGFloat(height))
            }
        }
        .accessibilityHidden(true)
    }
}

struct IconButton: View {
    let symbol: String
    let title: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
                .background(.primary.opacity(hover ? 0.1 : 0), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .onHover { hover = $0 }
    }
}

struct SettingsView: View {
    @Bindable var model: HearlyModel
    @Environment(\.colorScheme) private var systemScheme
    @AppStorage("theme") private var theme = Theme.dark
    @AppStorage("font") private var font = 18.0
    @AppStorage("translate") private var translate = true

    var body: some View {
        VStack(spacing: 0) {
            Picker(ui("Ajustes"), selection: $model.settingsTab) {
                ForEach(HearlyModel.SettingsTab.allCases, id: \.self) { Text(ui($0.rawValue)).tag($0) }
            }.labelsHidden().pickerStyle(.segmented).padding(.horizontal, 22).padding(.top, 12)
            switch model.settingsTab {
            case .general: general
            case .profile: ProfileSettings(audio: model.audio)
            case .apple: AppleSettings(audio: model.audio) { model.settingsTab = .profile }
            case .cloud: KeySettings(audio: model.audio)
            case .shortcuts: ShortcutSettings(shortcuts: model.shortcuts)
            }
        }
        .tint(Palette(dark: (theme.scheme ?? systemScheme) == .dark).accent)
        .background(Palette(dark: (theme.scheme ?? systemScheme) == .dark).base)
        .frame(width: 480, height: 544)
        .environment(\.locale, Locale(identifier: InterfaceSettings.shared.language.rawValue))
        .preferredColorScheme(theme.scheme)
    }

    private var general: some View {
        Form {
            Section(ui("Aparência")) {
                Picker(ui("Idioma do app"), selection: Bindable(InterfaceSettings.shared).language) {
                    ForEach(InterfaceLanguage.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                Picker(ui("Tema"), selection: $theme) {
                    ForEach(Theme.allCases, id: \.self) { Text(ui($0.rawValue)).tag($0) }
                }.pickerStyle(.segmented)
                LabeledContent(ui("Texto da resposta")) {
                    Slider(value: $font, in: 16...24, step: 1).frame(width: 150)
                        .accessibilityLabel(ui("Tamanho do texto"))
                    Text("\(Int(font)) pt").monospacedDigit().frame(width: 46)
                }
                Toggle(ui("Traduzir a pergunta no modo expandido"), isOn: $translate)
            }
            Section(ui("Janela e barra de menus")) {
                LabeledContent(ui("Tamanho da janela")) { PanelSizeMenu(model: model, showSize: true) }
                Toggle(ui("Manter o painel sobre outras janelas"), isOn: $model.pinned)
                Toggle(ui("Mostrar o ícone na barra de menus"), isOn: $model.showIcon)
                    .disabled(model.audio.isMonitoring)
                Text(ui("Sem o ícone, abra o Hearly novamente pelo Finder para recuperar o painel."))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                TranscriptFolderButton()
                Spacer()
                Button(ui("Sair do Hearly")) { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
}

private struct KeySettings: View {
    let audio: AudioMonitor
    @State private var key = ""
    @State private var status = ""
    @State private var busy = false
    @State private var confirmRemoval = false

    var body: some View {
        Form {
            Section(ui("Chave pessoal da OpenAI")) {
                HStack {
                    SecureField(ui("Cole sua chave de API"), text: $key)
                        .onSubmit { update(removing: false) }
                    Button(ui("Colar")) { key = NSPasteboard.general.string(forType: .string) ?? "" }
                }
                HStack {
                    Button(ui("Remover"), role: .destructive) { confirmRemoval = true }
                    Spacer()
                    Button(ui("Salvar nas Chaves")) { update(removing: false) }
                        .disabled(key.isEmpty).buttonStyle(.borderedProminent)
                }
                Text(audio.isMonitoring ? ui("Encerre a sessão para alterar a chave.")
                     : status.isEmpty ? ui("Salvar substitui a chave local. A API tem cobrança separada.") : ui(status))
                    .font(.callout).foregroundStyle(.secondary)
            }.disabled(busy || audio.isMonitoring)
            Section(ui("Inglês · gpt-live-transcribe")) {
                Text(ui("Selecione OpenAI em Transcrição no painel. Ao confirmar, o áudio da fonte escolhida vai para a OpenAI. O Hearly não grava o áudio em disco."))
                Text(ui("Referência de preço de US$ 0,017 por minuto de áudio. Registros de monitoramento de abuso podem ser mantidos por até 30 dias."))
                HStack {
                    Link(ui("Preço do modelo"), destination: URL(string: "https://developers.openai.com/api/docs/models/gpt-live-transcribe")!)
                    Spacer()
                    Link(ui("Uso dos dados"), destination: URL(string: "https://developers.openai.com/api/docs/guides/your-data/")!)
                }
            }.font(.callout)
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in key = "" }
        .onDisappear { key = "" }
        .alert(ui("Remover a chave deste Mac?"), isPresented: $confirmRemoval) {
            Button(ui("Cancelar"), role: .cancel) {}
            Button(ui("Remover"), role: .destructive) { update(removing: true) }
        }
    }

    private func update(removing: Bool) {
        guard !busy, !audio.isMonitoring, removing || !key.isEmpty else { return }
        busy = true
        let value = key
        key = ""
        Task {
            defer { busy = false }
            do {
                if removing { try await APIKeyStore.shared.remove() }
                else { try await APIKeyStore.shared.save(value) }
                status = removing ? "Chave removida." : "Chave salva. A conexão será testada ao transcrever."
            } catch {
                status = (error as? CaptureFailure ?? .keychain).message
            }
        }
    }
}

private struct AppleSettings: View {
    let audio: AudioMonitor
    @State private var practicing = false
    @State private var speech = SpeechAssets.checking
    @State private var languages = QuestionTranslation.Languages.checking
    @State private var download: TranslationSession.Configuration?
    @State private var downloadFailed = false
    @State private var busy = false

    var body: some View {
        Form {
            Section(ui("Transcrição em inglês")) {
                Label(ui(speech.rawValue), systemImage: "waveform")
                if [.missing, .failed, .installing].contains(speech) {
                    Button(ui("Preparar inglês neste Mac")) { Task { await check(install: true) } }
                        .disabled(busy || audio.isMonitoring)
                }
            }
            Section(ui("Tradução local · Inglês → Português")) {
                HStack {
                    Label(download == nil ? ui(languages.rawValue) : ui("Preparando idiomas…"), systemImage: "translate")
                    Spacer()
                    if languages == .missing {
                        Button(ui("Baixar")) {
                            downloadFailed = false
                            download = QuestionTranslation.configuration()
                        }.disabled(download != nil)
                    }
                }
                Text(downloadFailed ? ui("O download não foi concluído. Tente novamente.") : ui("Expanda o painel para ver a pergunta em português."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section(ui("Sugestões · Apple Intelligence")) {
                HStack {
                    Label(ui(audio.coach.status.rawValue), systemImage: "sparkles")
                    Spacer()
                    if audio.coach.status == .ready {
                        Button(ui("Testar por texto")) { practicing = true }
                            .buttonStyle(.borderedProminent)
                            .disabled(!audio.canEditProfiles)
                    }
                }
                HStack {
                    Button(ui("Gerenciar perfis")) { modelProfile() }
                        .disabled(audio.isMonitoring)
                    Spacer()
                    Button(ui("Verificar modelos")) { Task { await check() } }.disabled(busy)
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .task { await check() }
        .sheet(isPresented: $practicing) {
            PracticeView(profile: audio.profiles.selected)
        }
        .onChange(of: audio.canEditProfiles) {
            if !audio.canEditProfiles { practicing = false }
        }
        .onChange(of: audio.profiles.selected) { practicing = false }
        .translationTask(download) { @Sendable session in
            let prepared = (try? await session.prepareTranslation()) != nil
            await finishPreparation(prepared)
        }
    }

    private func finishPreparation(_ prepared: Bool) async {
        languages = await QuestionTranslation.checkLanguages()
        downloadFailed = !prepared && languages != .installed
        if languages == .installed { audio.translation.refresh() }
        download = nil
    }

    let modelProfile: () -> Void

    private func check(install: Bool = false) async {
        guard !busy else { return }
        busy = true
        if install { speech = .installing }
        speech = await SpeechAssets.check(install: install)
        languages = await QuestionTranslation.checkLanguages()
        if languages == .installed { audio.translation.refresh() }
        audio.coach.refresh()
        busy = false
    }
}

struct PanelSizeMenu: View {
    let model: HearlyModel
    var showSize = false

    private func dimensions(_ size: CGSize) -> String {
        "\(Int(size.width)) × \(Int(size.height))"
    }

    var body: some View {
        Menu {
            Text(model.expanded ? ui("Painel expandido") : ui("Painel compacto"))
            ForEach(PanelPreset.allCases, id: \.self) { preset in
                let size = preset.size(expanded: model.expanded)
                Button { model.applySize(size) } label: {
                    let title = ui(preset.rawValue) + " · " + dimensions(size)
                    if model.currentSize == size { Label(title, systemImage: "checkmark") }
                    else { Text(title) }
                }
            }
            Divider()
            Text(ui("Arraste as bordas para personalizar"))
        } label: {
            if showSize {
                Text(dimensions(model.currentSize))
            } else {
                Image(systemName: "rectangle.3.group")
                    .font(.system(size: 14, weight: .medium)).frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(showSize ? .visible : .hidden)
        .fixedSize()
        .accessibilityLabel(ui("Tamanho da janela"))
        .help(ui("Tamanho da janela · ") + dimensions(model.currentSize))
    }
}
