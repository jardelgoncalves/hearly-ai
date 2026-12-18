import Foundation
import PDFKit

struct InterviewProfile: Codable, Equatable {
    var role = ""
    var facts = ""
    var english = "B1"

    static let factsLimit = 1_500
    static let roleLimit = 120
}

struct SavedProfile: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var context = InterviewProfile()
}

struct InterviewProfiles: Codable, Equatable {
    private(set) var items: [SavedProfile] = []
    private(set) var selectedID: UUID?
    private static let key = "interviewProfiles"
    private static let legacyKey = "interviewProfile"

    var selected: SavedProfile? { items.first { $0.id == selectedID } }

    static func load(from defaults: UserDefaults) -> Self {
        if let data = defaults.data(forKey: key) {
            return (try? JSONDecoder().decode(Self.self, from: data)) ?? Self()
        }

        var library = Self()
        if let data = defaults.data(forKey: legacyKey),
           let context = try? JSONDecoder().decode(InterviewProfile.self, from: data) {
            let role = context.role.trimmingCharacters(in: .whitespacesAndNewlines)
            let item = SavedProfile(name: role.isEmpty ? "Meu perfil" : String(role.prefix(48)), context: context)
            library.items = [item]
            library.selectedID = item.id
            if library.persist(to: defaults) { defaults.removeObject(forKey: legacyKey) }
        }
        return library
    }

    func validationError(for draft: SavedProfile) -> String? {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return "Dê um nome ao perfil." }
        if items.contains(where: { $0.id != draft.id && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            return "Já existe um perfil com esse nome."
        }
        if name.count > 48 { return "Use até 48 caracteres no nome." }
        if draft.context.role.count > InterviewProfile.roleLimit { return "Use até 120 caracteres na vaga." }
        if draft.context.facts.count > InterviewProfile.factsLimit { return "Reduza o texto para 1.500 caracteres." }
        return nil
    }

    mutating func save(_ draft: SavedProfile) -> Bool {
        guard validationError(for: draft) == nil else { return false }
        var profile = draft
        profile.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = items.firstIndex(where: { $0.id == profile.id }) {
            items[index] = profile
        } else {
            items.append(profile)
        }
        selectedID = profile.id
        return true
    }

    mutating func select(_ id: UUID?) -> Bool {
        guard id == nil || items.contains(where: { $0.id == id }) else { return false }
        selectedID = id
        return true
    }

    mutating func remove(_ id: UUID) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        items.remove(at: index)
        if selectedID == id { selectedID = nil }
        return true
    }

    func persist(to defaults: UserDefaults) -> Bool {
        if items.isEmpty {
            defaults.removeObject(forKey: Self.key)
        } else {
            guard let data = try? JSONEncoder().encode(self) else { return false }
            defaults.set(data, forKey: Self.key)
        }
        return true
    }
}

/// Extraction never changes a saved profile. Only the text accepted in the review enters a draft.
struct ResumeReview: Identifiable {
    let id = UUID()
    var text: String

    enum Failure: String, Error {
        case unreadable = "Não foi possível abrir o arquivo. Cole o texto ou escolha outro arquivo."
        case locked = "O PDF está protegido. Cole apenas o trecho que deseja usar."
        case empty = "Não encontrei texto legível. Se o PDF for uma imagem, cole o texto manualmente."
    }

    init(_ content: String) throws {
        text = content.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw Failure.empty }
    }

    static func read(_ url: URL) throws -> Self {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        switch url.pathExtension.lowercased() {
        case "pdf":
            guard let document = PDFDocument(url: url) else { throw Failure.unreadable }
            guard !document.isLocked else { throw Failure.locked }
            return try Self(document.string ?? "")
        case "txt":
            var encoding = String.Encoding.utf8
            guard let content = try? String(contentsOf: url, usedEncoding: &encoding) else { throw Failure.unreadable }
            return try Self(content)
        default: throw Failure.unreadable
        }
    }

    func combined(with previous: String, replacing: Bool) -> String {
        let excerpt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !replacing && !previous.isEmpty else { return excerpt }
        return previous + "\n" + excerpt
    }
}
