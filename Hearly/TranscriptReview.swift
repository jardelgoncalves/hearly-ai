import SwiftUI
import UniformTypeIdentifiers

private struct TranscriptDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    let data: Data

    init(text: String) { data = Data(text.utf8) }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct TranscriptReview: View {
    let audio: AudioMonitor
    let export: TranscriptExport
    let palette: Palette
    @State private var choosing = false
    @State private var discard = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(ui("Sessão encerrada")).font(.system(size: 19, weight: .semibold))
                Spacer()
                Label(export.count == 1 ? ui("1 trecho") : String(format: ui("%d trechos"), export.count), systemImage: "text.alignleft")
                    .font(.callout).foregroundStyle(palette.muted)
            }
            ScrollView {
                Text(verbatim: export.text.trimmingCharacters(in: .newlines))
                    .font(.system(size: 15)).lineSpacing(2).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(palette.well, in: RoundedRectangle(cornerRadius: 12))
            Text(export.hasPartial ? String(format: ui("TXT · [%@] indica uma fala ainda sem confirmação."), export.partialLabel) :
                    ui("TXT · Só a transcrição, sem áudio ou sugestões."))
                .font(.callout).foregroundStyle(export.hasPartial ? palette.amber : palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: saveLocally) {
                Label(ui("Salvar na pasta do Hearly"), systemImage: "folder.badge.plus")
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(palette.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(palette.accent, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            HStack {
                Button(ui("Descartar")) { discard = true }.foregroundStyle(palette.coral)
                Spacer()
                Button(ui("Salvar como…")) { choosing = true }.foregroundStyle(palette.accent)
            }
            .buttonStyle(.plain).font(.system(size: 13, weight: .medium)).frame(height: 24)
        }
        .padding(16)
        .fileExporter(isPresented: $choosing, document: TranscriptDocument(text: export.text),
                      contentType: .plainText, defaultFilename: export.filename) { result in
            switch result {
            case .success: audio.dismissTranscript()
            case .failure(let error): problem = error.localizedDescription
            }
        }
        .alert(ui("Descartar a transcrição?"), isPresented: $discard) {
            Button(ui("Cancelar"), role: .cancel) {}
            Button(ui("Descartar"), role: .destructive) { audio.dismissTranscript() }
        } message: { Text(ui("Os trechos desta sessão serão apagados da memória.")) }
        .alert(ui("Não foi possível salvar"), isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        )) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private func saveLocally() {
        do {
            let url = try export.save(in: TranscriptExport.folder())
            audio.dismissTranscript()
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch { problem = error.localizedDescription }
    }
}

struct TranscriptFolderButton: View {
    @State private var failed = false

    var body: some View {
        Button(ui("Abrir pasta de transcrições…")) {
            do { failed = !NSWorkspace.shared.open(try TranscriptExport.folder()) }
            catch { failed = true }
        }
        .alert(ui("Não foi possível abrir a pasta"), isPresented: $failed) {
            Button("OK") { failed = false }
        }
    }
}
