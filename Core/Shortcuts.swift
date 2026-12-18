import Foundation
import Observation

enum SessionCommand: String, CaseIterable, Codable {
    case panel, pause, expand, suggest

    var title: String {
        switch self {
        case .panel: "Mostrar ou recolher"
        case .pause: "Pausar ou retomar"
        case .expand: "Expandir ou compactar"
        case .suggest: "Gerar sugestão"
        }
    }

    var standard: Shortcut {
        let key: String = switch self {
        case .panel: "H"
        case .pause: "P"
        case .expand: "E"
        case .suggest: "R"
        }
        return Shortcut(key: key)
    }
}

struct Shortcut: Codable, Equatable {
    enum Modifiers: String, Codable, CaseIterable {
        case controlCommand = "⌃⌘"
        case controlShift = "⌃⇧"
        case optionCommand = "⌥⌘"
        case commandShift = "⇧⌘"
        case controlOptionCommand = "⌃⌥⌘"
        case controlShiftCommand = "⌃⇧⌘"

        var name: String {
            switch self {
            case .controlCommand: "Control + Command"
            case .controlShift: "Control + Shift"
            case .optionCommand: "Option + Command"
            case .commandShift: "Shift + Command"
            case .controlOptionCommand: "Control + Option + Command"
            case .controlShiftCommand: "Control + Shift + Command"
            }
        }
    }

    static let keys = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".map(String.init)
    var key: String
    var modifiers = Modifiers.controlCommand
    var enabled = true
    var label: String { modifiers.rawValue + key }
}

enum ShortcutIssue: Error, Equatable {
    case system, occupied, unavailable
    case duplicate(SessionCommand)

    @MainActor var displayMessage: String {
        switch self {
        case .system: ui("O macOS usa essa combinação.")
        case .occupied: ui("Outro app já registrou essa combinação.")
        case .unavailable: ui("O macOS recusou esse atalho.")
        case .duplicate(let action): String(format: ui("Essa combinação já está em “%@”."), ui(action.title))
        }
    }
}

@MainActor protocol ShortcutRegistrar: AnyObject {
    typealias Release = @MainActor () -> Void
    func register(_ shortcut: Shortcut, perform: @escaping @MainActor () -> Void) throws -> Release
}

@MainActor @Observable final class Shortcuts {
    private static let key = "globalShortcuts"
    private let defaults: UserDefaults
    private(set) var bindings: [SessionCommand: Shortcut]
    private(set) var issues: [SessionCommand: ShortcutIssue] = [:]
    private var conflict: (Shortcut, ShortcutIssue)?
    var notice: String? {
        guard let (shortcut, issue) = conflict else { return nil }
        return shortcut.label + " · " + issue.displayMessage + " " + ui("Escolha outra.")
    }
    @ObservationIgnored private var registrar: (any ShortcutRegistrar)?
    @ObservationIgnored private var commands: Set<SessionCommand> = []
    @ObservationIgnored private var releases: [SessionCommand: ShortcutRegistrar.Release] = [:]
    @ObservationIgnored private var perform: @MainActor (SessionCommand) -> Void = { _ in }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.data(forKey: Self.key).flatMap {
            try? JSONDecoder().decode([SessionCommand: Shortcut].self, from: $0)
        }
        bindings = Dictionary(uniqueKeysWithValues: SessionCommand.allCases.map { action in
            let value = stored?[action] ?? action.standard
            return (action, Shortcut.keys.contains(value.key) ? value : action.standard)
        })
    }

    subscript(command: SessionCommand) -> Shortcut { bindings[command] ?? command.standard }

    func start(using registrar: any ShortcutRegistrar, perform: @escaping @MainActor (SessionCommand) -> Void) {
        stop()
        self.registrar = registrar
        self.perform = perform
        activate([.panel])
    }

    func stop() {
        commands = []
        for release in releases.values { release() }
        releases.removeAll()
        issues.removeAll()
        registrar = nil
        perform = { _ in }
    }

    // Only reserve session shortcuts when the corresponding feature is in use.
    func activate(_ next: Set<SessionCommand>) {
        guard registrar != nil else { return }
        for command in commands.subtracting(next) {
            releases.removeValue(forKey: command)?()
            issues[command] = nil
        }
        let added = next.subtracting(commands)
        commands = next
        for command in SessionCommand.allCases where added.contains(command) && self[command].enabled {
            bind(command)
        }
    }

    private func bind(_ command: SessionCommand) {
        do {
            releases[command] = try acquire(self[command], for: command)
            issues[command] = nil
        } catch {
            issues[command] = error as? ShortcutIssue ?? .unavailable
        }
    }

    private func acquire(_ shortcut: Shortcut, for command: SessionCommand) throws -> ShortcutRegistrar.Release {
        guard let registrar, Shortcut.keys.contains(shortcut.key) else { throw ShortcutIssue.unavailable }
        if let other = SessionCommand.allCases.first(where: { $0 != command && self[$0] == shortcut }) {
            throw ShortcutIssue.duplicate(other)
        }
        return try registrar.register(shortcut) { [weak self] in
            guard let self, commands.contains(command), self[command] == shortcut,
                  releases[command] != nil else { return }
            perform(command)
        }
    }

    func change(_ command: SessionCommand, to value: Shortcut) {
        conflict = nil
        guard value != self[command] || issues[command] != nil else { return }
        // Test the new combination before surrendering a working one.
        do {
            let new = value.enabled ? try acquire(value, for: command) : nil
            releases.removeValue(forKey: command)?()
            if commands.contains(command) { releases[command] = new }
            else { new?() }
            issues[command] = nil
            bindings[command] = value
            save()
        } catch {
            let issue = error as? ShortcutIssue ?? .unavailable
            conflict = (value, issue)
        }
    }

    func restoreDefaults() {
        let current = commands
        activate([])
        conflict = nil
        for command in SessionCommand.allCases { bindings[command] = command.standard }
        save()
        activate(current)
    }

    func active(_ command: SessionCommand) -> Shortcut? {
        let value = self[command]
        return value.enabled && issues[command] == nil && releases[command] != nil ? value : nil
    }

    func help(_ title: String, _ command: SessionCommand) -> String {
        guard let key = active(command) else { return title }
        return title + " (" + key.label + ")"
    }

    private func save() {
        if let data = try? JSONEncoder().encode(bindings) { defaults.set(data, forKey: Self.key) }
    }
}
