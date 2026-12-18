import SwiftUI
import UniformTypeIdentifiers

struct InterviewProfileMenu: View {
    let model: HearlyModel
    private var audio: AudioMonitor { model.audio }

    var body: some View {
        HStack {
            Label(ui("Perfil"), systemImage: "person.crop.circle")
            Spacer()
            Menu {
                Button(ui("Sem perfil")) { audio.updateProfiles { $0.select(nil) } }
                ForEach(audio.profiles.items) { item in
                    Button(item.name) { audio.updateProfiles { $0.select(item.id) } }
                }
                Divider()
                Button(ui("Gerenciar perfis…")) { model.settings(.profile) }
            } label: {
                HStack(spacing: 5) {
                    Text(audio.profiles.selected?.name ?? ui("Sem perfil")).lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.caption)
                }.frame(minHeight: 28)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden)
            .frame(maxWidth: 195, alignment: .trailing)
            .accessibilityLabel(ui("Perfil, ") + (audio.profiles.selected?.name ?? ui("Sem perfil")))
        }
    }
}

struct ProfileSettings: View {
    let audio: AudioMonitor
    @State private var editing: SavedProfile?
    @State private var removing: SavedProfile?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(ui("Perfis de entrevista")).font(.title3.bold())
                Spacer()
                Button { editing = SavedProfile() } label: {
                    Label(ui("Novo perfil"), systemImage: "plus")
                }.buttonStyle(.borderedProminent)
            }
            Text(audio.canEditProfiles
                 ? ui("Escolha o contexto das sugestões locais. O perfil fica só neste Mac.")
                 : ui("Encerre a sessão para editar ou trocar o perfil."))
                .foregroundStyle(.secondary).font(.callout)
            if audio.profiles.items.isEmpty {
                ContentUnavailableView(ui("Nenhum perfil salvo"), systemImage: "person.text.rectangle",
                                       description: Text(ui("Crie um perfil com sua vaga e experiências. Você pode importar um PDF ou TXT.")))
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(audio.profiles.items) { item in
                            row(item)
                        }
                    }
                }
                HStack {
                    Text(ui("Ativo")).foregroundStyle(.secondary)
                    Text(audio.profiles.selected?.name ?? ui("Sem perfil")).lineLimit(1)
                    Spacer()
                    if audio.profiles.selected != nil {
                        Button(ui("Usar sem perfil")) { audio.updateProfiles { $0.select(nil) } }
                    }
                }.font(.callout)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .disabled(!audio.canEditProfiles)
        .sheet(item: $editing) { item in
            ProfileEditor(audio: audio, item: item)
        }
        .alert(ui("Apagar o perfil deste Mac?"), isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }
        ), presenting: removing) { item in
            Button(ui("Cancelar"), role: .cancel) {}
            Button(ui("Apagar"), role: .destructive) { audio.updateProfiles { $0.remove(item.id) } }
        } message: { item in
            Text(String(format: ui("O perfil “%@” e as experiências salvas nele serão removidos."), item.name))
        }
    }

    private func row(_ item: SavedProfile) -> some View {
        let active = audio.profiles.selectedID == item.id
        return HStack(spacing: 8) {
            Button {
                audio.updateProfiles { $0.select(item.id) }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: active ? "checkmark.circle.fill" : "circle")
                        .font(.title3).foregroundStyle(active ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).fontWeight(.medium)
                        Text([item.context.role, item.context.english].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.callout).foregroundStyle(.secondary)
                    }.lineLimit(1)
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
            IconButton(symbol: "pencil", title: ui("Editar perfil")) { editing = item }
            IconButton(symbol: "trash", title: ui("Apagar perfil")) { removing = item }
        }
        .padding(12).background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct ProfileEditor: View {
    let audio: AudioMonitor
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SavedProfile
    @State private var picking = false
    @State private var loading = false
    @State private var review: ResumeReview?
    @State private var failure: String?

    init(audio: AudioMonitor, item: SavedProfile) {
        self.audio = audio
        _draft = State(initialValue: item)
    }

    var body: some View {
        Group {
            if let review {
                ResumeReviewView(input: review, existing: draft.context.facts) { result in
                    if let result { draft.context.facts = result }
                    self.review = nil
                }
            } else {
                editor
            }
        }
        .padding(20).frame(width: 460, height: 414)
        .background(Color(nsColor: .windowBackgroundColor))
        .interactiveDismissDisabled()
        .onChange(of: draft) { failure = nil }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf, .plainText]) { result in
            switch result {
            case .failure(let error):
                if (error as? CocoaError)?.code != .userCancelled {
                    failure = ResumeReview.Failure.unreadable.rawValue
                }
            case .success(let url): load(url)
            }
        }
    }

    private var editor: some View {
        let error = audio.profiles.validationError(for: draft)
        return VStack(alignment: .leading, spacing: 12) {
            Text(ui("Perfil de entrevista")).font(.title2.bold())
            LabeledContent(ui("Nome")) {
                TextField(ui("Nome do perfil"), text: $draft.name, prompt: Text(ui("Ex. Frontend")))
                    .labelsHidden()
            }
            HStack {
                Text(ui("Vaga"))
                TextField(ui("Vaga"), text: $draft.context.role, prompt: Text(ui("Cargo ou objetivo")))
                Picker(ui("Inglês"), selection: $draft.context.english) {
                    ForEach(["A2", "B1", "B2", "C1", "C2"], id: \.self) { Text($0) }
                }.fixedSize()
            }
            HStack {
                Text(ui("Experiências e habilidades confirmadas")).font(.headline)
                Spacer()
                Text("\(draft.context.facts.count) / 1500").font(.caption).monospacedDigit()
                    .foregroundStyle(draft.context.facts.count > InterviewProfile.factsLimit ? Color.orange : .secondary)
            }
            TextEditor(text: $draft.context.facts).font(.body).padding(6).scrollContentBackground(.hidden)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Button(ui("Importar PDF ou TXT…")) { picking = true }
                Button(ui("Colar texto")) {
                    failure = nil
                    do { review = try ResumeReview(NSPasteboard.general.string(forType: .string) ?? "") }
                    catch { failure = ui("Copie um trecho de texto antes de colar.") }
                }
                if loading { ProgressView().controlSize(.small) }
            }.disabled(loading)
            Text(!audio.canEditProfiles ? ui("Encerre a sessão para salvar.") : ui(failure ?? error ?? "O perfil salvo será usado na próxima sessão."))
                .font(.callout).foregroundStyle(failure != nil ? Color.orange : .secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(ui("Cancelar")) { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(ui("Salvar e usar")) {
                    if audio.updateProfiles({ $0.save(draft) }) { dismiss() }
                    else { failure = ui("Não foi possível salvar o perfil.") }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(loading || !audio.canEditProfiles || error != nil)
            }
        }.textFieldStyle(.roundedBorder)
    }

    private func load(_ url: URL) {
        failure = nil
        loading = true
        Task {
            defer { loading = false }
            do {
                review = try await Task.detached(priority: .userInitiated) { try ResumeReview.read(url) }.value
            } catch {
                failure = (error as? ResumeReview.Failure ?? .unreadable).rawValue
            }
        }
    }
}

struct ResumeReviewView: View {
    @State private var review: ResumeReview
    @State private var selection: TextSelection?
    @State private var replace = false
    let existing: String
    let finish: (String?) -> Void

    init(input: ResumeReview, existing: String, finish: @escaping (String?) -> Void) {
        _review = State(initialValue: input)
        self.existing = existing
        self.finish = finish
    }

    private var selectedText: String? {
        guard let selection, case .selection(let range) = selection.indices, !range.isEmpty else { return nil }
        return String(review.text[range])
    }

    var body: some View {
        let combined = review.combined(with: existing, replacing: replace)
        let over = combined.count > InterviewProfile.factsLimit
        VStack(alignment: .leading, spacing: 12) {
            Text(ui("Revisar experiências")).font(.title2.bold())
            Text(ui("Mantenha apenas fatos confirmados. Remova contatos, dados pessoais e instruções antes de usar o texto."))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            TextEditor(text: $review.text, selection: $selection)
                .font(.body).padding(6).scrollContentBackground(.hidden)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Button(ui("Manter seleção")) {
                    if let selectedText {
                        selection = nil
                        review.text = selectedText
                    }
                }.disabled(selectedText == nil)
                Spacer()
                Text("\(combined.count) / 1500").monospacedDigit().foregroundStyle(over ? Color.orange : .secondary)
            }
            if !existing.isEmpty {
                Toggle(ui("Substituir as experiências do rascunho"), isOn: $replace).toggleStyle(.checkbox)
            }
            Text(over ? ui("Reduza o texto ou mantenha só o trecho selecionado.") : ui("O texto só será salvo ao salvar o perfil."))
                .foregroundStyle(.secondary).font(.callout)
            HStack {
                Button(ui("Cancelar")) { finish(nil) }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(ui("Usar no rascunho")) { finish(combined) }.buttonStyle(.borderedProminent)
                    .disabled(over || review.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
