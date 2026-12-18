import Foundation
import Testing

@MainActor private final class MockKeys: ShortcutRegistrar {
    var denied: [String: ShortcutIssue] = [:]
    var handlers: [String: @MainActor () -> Void] = [:]

    func register(_ key: Shortcut, perform: @escaping @MainActor () -> Void) throws -> Release {
        if let issue = denied[key.label] { throw issue }
        guard handlers[key.label] == nil else { throw ShortcutIssue.occupied }
        handlers[key.label] = perform
        return { self.handlers[key.label] = nil }
    }
}

@MainActor @Test func shortcutsValidateBeforeReplacingAndRestoreFromDisk() throws {
    let name = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let keys = MockKeys()
    let map = Shortcuts(defaults: defaults)
    var events: [SessionCommand] = []
    map.start(using: keys) { events.append($0) }
    let original = SessionCommand.panel.standard
    let stale = try #require(keys.handlers[original.label])
    #expect(keys.handlers.count == 1)
    map.change(.panel, to: SessionCommand.pause.standard)
    #expect(map.notice != nil && map.active(.panel) == original)
    let new = Shortcut(key: "K", modifiers: .controlShiftCommand)
    keys.denied[new.label] = .system
    map.change(.panel, to: new)
    #expect(map.notice != nil && map.active(.panel) == original)
    keys.handlers[original.label]?()
    keys.denied[new.label] = nil
    map.change(.panel, to: new)
    #expect(map.notice == nil && keys.handlers[original.label] == nil)
    keys.handlers[new.label]?()
    stale()
    #expect(events == [.panel, .panel])
    map.stop()
    #expect(keys.handlers.isEmpty)
    let reloaded = Shortcuts(defaults: defaults)
    #expect(reloaded[.panel] == new)
    reloaded.start(using: keys) { _ in }
    reloaded.restoreDefaults()
    #expect(reloaded.active(.panel) == original)
    reloaded.stop()
}

@MainActor @Test func conflictsAndDisabledShortcutsAreIndependent() throws {
    let name = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let keys = MockKeys()
    let map = Shortcuts(defaults: defaults)
    keys.denied[map[.panel].label] = .occupied
    map.start(using: keys) { _ in }
    #expect(map.issues[.panel] == .occupied && map.active(.panel) == nil)
    map.activate(Set(SessionCommand.allCases))
    #expect(keys.handlers.count == 3)
    keys.denied.removeAll()
    map.change(.panel, to: map[.panel])
    #expect(keys.handlers.count == 4 && map.issues.isEmpty)
    var disabled = map[.expand]
    disabled.enabled = false
    map.change(.expand, to: disabled)
    #expect(keys.handlers.count == 3 && map.active(.expand) == nil)
    #expect(!Shortcuts(defaults: defaults)[.expand].enabled)
    map.activate([.panel])
    map.change(.pause, to: Shortcut(key: "J"))
    #expect(keys.handlers.count == 1)
    map.activate(Set(SessionCommand.allCases))
    #expect(map.active(.pause)?.key == "J" && map.active(.expand) == nil)
    map.stop()
}

@MainActor @Test func simulationShortcutsNeverStartCapture() throws {
    let name = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let model = HearlyModel(profileDefaults: defaults)
    let keys = MockKeys()
    var visible = false
    model.panelIsVisible = { visible }
    model.showPanel = { visible = true }
    model.hidePanel = { visible = false }
    model.shortcuts.start(using: keys) { [weak model] in model?.perform($0) }
    model.updateStatus = { [weak model] in
        if let model { model.shortcuts.activate(model.shortcutCommands) }
    }
    for command in [SessionCommand.pause, .suggest, .expand] { model.perform(command) }
    #expect(!visible && !model.expanded && model.audio.phase == .idle && !model.session.active)
    keys.handlers["⌃⌘H"]?()
    #expect(visible)
    keys.handlers["⌃⌘H"]?()
    #expect(!visible)
    model.session.start()
    #expect(keys.handlers.count == 4)
    keys.handlers["⌃⌘E"]?()
    #expect(model.expanded && visible)
    let answer = model.session.answer
    keys.handlers["⌃⌘P"]?()
    keys.handlers["⌃⌘R"]?()
    #expect(model.session.phase == .paused && model.session.answer == answer)
    keys.handlers["⌃⌘P"]?()
    keys.handlers["⌃⌘R"]?()
    #expect(model.session.answer != answer)
    let stale = try #require(keys.handlers["⌃⌘P"])
    model.endSession()
    stale()
    #expect(keys.handlers.count == 1 && model.audio.phase == .idle && !model.session.active)
    model.shortcuts.stop()
}
