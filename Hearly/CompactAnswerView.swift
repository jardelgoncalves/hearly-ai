import SwiftUI

/// The toolbar and question stay put while the answer scrolls independently.
struct CompactAnswerView: View {
    let model: HearlyModel
    let reading: CompactReading
    let palette: Palette
    @AppStorage("font") private var font = 18.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var scroll = ReadingScroll()
    @State private var position = ScrollPosition(edge: .top)
    @State private var lineHeight: CGFloat = 0

    private var audio: AudioMonitor { model.audio }
    private var simulated: Bool { model.session.active }
    private var held: Bool { audio.heldReading != nil }
    private var playing: Bool { simulated ? model.session.phase == .playing : audio.phase == .listening }
    private var partial: Transcript.Turn? {
        guard !held, !simulated, let last = audio.transcript.turns.last, !last.final else { return nil }
        return last
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            question
            VStack(alignment: .leading, spacing: 4) {
                toolbar
                if reading.answer.isEmpty {
                    Text(ui("Preparando sugestão…")).foregroundStyle(palette.muted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    answer
                }
            }
            .padding(.horizontal, 13).padding(.top, 5).padding(.bottom, 10)
            .background(palette.well, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(palette.text.opacity(contrast == .increased ? 0.5 : 0.08))
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    private var question: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: partial == nil ? "text.bubble" : "waveform")
                .font(.system(size: 13, weight: .medium)).frame(width: 16, height: 20)
                .accessibilityHidden(true)
            ScrollView {
                Text(verbatim: partial?.text ?? reading.question)
                    .font(.system(size: 15)).lineSpacing(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel((partial == nil ? ui("Pergunta. ") : ui("Fala parcial. ")) + (partial?.text ?? reading.question))
            }
            .defaultScrollAnchor(partial == nil ? .top : .bottom)
            .scrollBounceBehavior(.basedOnSize)
            .id(partial?.id)
            .frame(height: 40)
            if !simulated {
                IconButton(symbol: held ? "lock.fill" : "lock.open",
                           title: held ? ui("Voltar ao vivo") : ui("Travar leitura sem pausar a captura"),
                           action: model.toggleReadingHold)
                    .foregroundStyle(held ? palette.onAccent : palette.muted)
                    .background(held ? palette.accent : palette.control, in: RoundedRectangle(cornerRadius: 8))
                    .disabled(!playing || reading.generating)
            }
        }
        .foregroundStyle(partial == nil ? palette.muted : palette.accent)
        .padding(.horizontal, 5)
    }

    private var toolbar: some View {
        HStack(spacing: 4) {
            if let caution = reading.caution {
                Label(ui("Sem confirmação"), systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.amber).help(ui(caution)).accessibilityHint(ui(caution))
            } else {
                Label(ui("Sugestão"), systemImage: "sparkles").foregroundStyle(palette.accent)
            }
            if reading.generating { ProgressView().controlSize(.mini) }
            Spacer(minLength: 0)
            if scroll.above || scroll.below {
                HStack(spacing: 0) {
                    IconButton(symbol: "chevron.up", title: ui("Trecho anterior")) { page(forward: false) }
                        .disabled(!scroll.above)
                    IconButton(symbol: "chevron.down", title: ui("Próximo trecho")) { page(forward: true) }
                        .disabled(!scroll.below)
                }.foregroundStyle(palette.accent)
            }
            if held {
                Button(audio.newerAnswer ? ui("Ver nova") : ui("Voltar ao vivo"), action: model.toggleReadingHold)
                    .buttonStyle(.plain).foregroundStyle(palette.accent)
                    .accessibilityLabel(audio.newerAnswer ? ui("Ver sugestão mais recente") : ui("Destravar leitura"))
            } else {
                Menu {
                    ForEach(Style.allCases, id: \.self) { style in
                        Button(ui(style.rawValue)) {
                            if simulated { model.session.changeStyle(style) }
                            else { audio.coach.suggest(audio.transcript, style: style) }
                        }
                    }
                } label: { Text(ui(reading.style.rawValue)) }
                .menuStyle(.borderlessButton).fixedSize()
                .accessibilityLabel(ui("Estilo, ") + ui(reading.style.rawValue)).disabled(!playing)
                IconButton(symbol: "arrow.clockwise", title: model.shortcuts.help(ui("Outra versão"), .suggest)) {
                    model.perform(.suggest)
                }.disabled(!playing || reading.generating)
            }
        }
        .font(.system(size: 12, weight: .medium)).foregroundStyle(palette.muted)
        .frame(height: 28)
    }

    private var answer: some View {
        GeometryReader { area in
            ScrollView {
                Text(verbatim: reading.answer)
                    .lineSpacing(ReadingScroll.spacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(height: ReadingScroll.viewport(available: area.size.height, lineHeight: lineHeight))
            .scrollPosition($position)
            .scrollBounceBehavior(.basedOnSize)
            .onScrollGeometryChange(for: ReadingScroll.self) { geometry in
                ReadingScroll(offset: geometry.contentOffset.y, height: geometry.containerSize.height,
                              content: geometry.contentSize.height)
            } action: { _, value in scroll = value }
            .accessibilityLabel(ui("Resposta em inglês"))
        }
        .background {
            Text("Ag").fixedSize().hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lineHeight = $0 }
        }
        .font(.system(size: font, weight: .medium))
    }

    private func page(forward: Bool) {
        let y = scroll.target(forward: forward, lineHeight: lineHeight)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
            position.scrollTo(y: y)
        }
    }
}
