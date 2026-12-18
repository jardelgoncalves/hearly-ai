import SwiftUI

struct PracticeView: View {
    let profile: SavedProfile?
    @State var practice = TextPractice()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @FocusState private var editing: Bool

    private var palette: Palette { Palette(dark: scheme == .dark) }
    private var coach: InterviewCoach { practice.coach }

    var body: some View {
        @Bindable var practice = practice
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(ui("Treino por texto"), systemImage: "text.bubble").font(.title2.bold())
                Spacer()
                IconButton(symbol: "xmark", title: ui("Fechar treino")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            HStack {
                Label(profile?.name ?? ui("Sem perfil"), systemImage: "person.crop.circle").lineLimit(1)
                Spacer()
                Text(ui("Neste Mac · Sem áudio")).fixedSize()
            }.font(.callout).foregroundStyle(palette.muted)
            TextField(ui("Digite uma pergunta em inglês"), text: $practice.draft, axis: .vertical)
                .textFieldStyle(.plain).font(.system(size: 15)).lineLimit(2...3)
                .focused($editing).disabled(coach.busy)
                .padding(12).background(palette.well, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(editing ? palette.accent : palette.line))
            HStack {
                Picker(ui("Estilo"), selection: $practice.style) {
                    ForEach(Style.allCases, id: \.self) { Text(ui($0.rawValue)).tag($0) }
                }.labelsHidden().pickerStyle(.segmented).disabled(coach.busy)
                Spacer(minLength: 0)
                Button {
                    editing = false
                    practice.ask(profile: profile?.context ?? InterviewProfile())
                } label: {
                    Label(coach.question == practice.question && !coach.answer.isEmpty ? ui("Gerar outra") : ui("Gerar"),
                          systemImage: "sparkles").frame(minWidth: 104)
                }.buttonStyle(.borderedProminent).controlSize(.large).disabled(!practice.canAsk)
            }
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(coach.gap == nil ? ui("Sugestão") : ui("Sem confirmação"))
                        .font(.headline).foregroundStyle(coach.gap == nil ? palette.accent : palette.amber)
                    if coach.busy { ProgressView().controlSize(.mini) }
                    if !coach.question.isEmpty && coach.question != practice.question {
                        Text(verbatim: coach.question).lineLimit(1).foregroundStyle(palette.muted)
                    }
                }
                if !coach.answer.isEmpty {
                    ScrollView {
                        Text(verbatim: coach.answer).font(.system(size: 16, weight: .medium))
                            .lineSpacing(3).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }.id(coach.question)
                } else {
                    Text(hint).foregroundStyle(palette.muted)
                }
            }
            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(palette.well, in: RoundedRectangle(cornerRadius: 12))
            HStack {
                if practice.question.count > 500 {
                    Text(ui("Use até 500 caracteres.")).foregroundStyle(palette.amber)
                } else if let gap = coach.gap, practice.question == coach.question {
                    Text(ui(gap.reason)).foregroundStyle(palette.amber)
                } else if !coach.answer.isEmpty && !coach.busy && practice.question == coach.question && coach.question != "And why?" {
                    Button(ui("Perguntar “And why?”")) {
                        practice.draft = "And why?"
                        practice.ask(profile: profile?.context ?? InterviewProfile())
                    }.buttonStyle(.plain).foregroundStyle(palette.accent)
                } else {
                    Text(ui("O treino é apagado ao fechar.")).foregroundStyle(palette.muted)
                }
                Spacer()
                Button(ui("Limpar")) { practice.clear(); editing = true }
            }.font(.callout)
        }
        .padding(20).frame(width: 450, height: 404)
        .foregroundStyle(palette.text).tint(palette.accent).background(palette.base)
        .onAppear { coach.prepare(style: practice.style) }
        .onDisappear { practice.clear() }
    }

    private var hint: String {
        if coach.status != .ready { return ui(coach.status.rawValue) }
        if let problem = coach.problem { return ui(problem) }
        if coach.busy { return ui("Preparando a resposta…") }
        return ui("Use a pergunta de exemplo ou escreva a sua. As próximas perguntas aproveitam o contexto deste treino.")
    }
}
