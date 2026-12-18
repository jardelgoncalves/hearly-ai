import Foundation
import Observation

@MainActor @Observable
final class HearlyModel {
    let audio: AudioMonitor
    let shortcuts: Shortcuts

    init(profileDefaults: UserDefaults = .standard) {
        audio = AudioMonitor(profileDefaults: profileDefaults)
        shortcuts = Shortcuts(defaults: profileDefaults)
    }

    var confirmHide = false
    private var explainedCapture = false

    func requestHide() {
        guard !audio.mayBeCapturing || (showIcon && explainedCapture) else {
            confirmHide = true
            return
        }
        hidePanel()
    }

    func hideWhileListening() {
        guard showIcon, audio.phase == .listening else { return }
        explainedCapture = true
        hidePanel()
    }

    func resetHideWarning() {
        explainedCapture = false
        confirmHide = false
    }

    func togglePause() {
        if audio.isMonitoring { audio.togglePause() }
        else { session.togglePause() }
    }

    func endSession() {
        if audio.phase != .idle { audio.end() }
        else { session.end() }
    }

    var session = Session() {
        didSet {
            if oldValue.phase != session.phase { updateStatus() }
            if !session.active { expanded = false }
        }
    }
    var expanded = false {
        didSet {
            if expanded && audio.heldReading != nil { toggleReadingHold() }
            if expanded != oldValue { resizePanel() }
        }
    }

    func toggleReadingHold() {
        guard !expanded || audio.heldReading != nil else { return }
        audio.toggleReadingHold()
        updateStatus()
    }
    var pinned = UserDefaults.standard.object(forKey: "pinned") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(pinned, forKey: "pinned")
            updateLevel()
        }
    }
    var showIcon = UserDefaults.standard.object(forKey: "showIcon") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(showIcon, forKey: "showIcon")
            updateStatus()
        }
    }

    var shortcutCommands: Set<SessionCommand> {
        var commands: Set<SessionCommand> = [.panel]
        if session.active || audio.isMonitoring { commands.insert(.pause) }
        if session.active || (audio.isMonitoring && audio.transcribing) { commands.insert(.expand) }
        if session.active || (audio.isMonitoring && audio.mode == .apple && audio.heldReading == nil) {
            commands.insert(.suggest)
        }
        return commands
    }

    func perform(_ command: SessionCommand) {
        guard !confirmHide, shortcutCommands.contains(command) else { return }
        switch command {
        case .panel:
            if panelIsVisible() { requestHide() } else { showPanel() }
        case .pause:
            guard session.active || audio.canPause else { return }
            if audio.phase == .paused && !panelIsVisible() { showPanel() }
            togglePause()
        case .expand:
            expanded.toggle()
            showPanel()
        case .suggest:
            if session.phase == .playing {
                session.regenerate()
            } else if audio.phase == .listening && !audio.coach.busy {
                audio.coach.refresh()
                if audio.questionTurn != nil && audio.coach.status == .ready {
                    audio.coach.suggest(audio.transcript)
                }
            } else { return }
            showPanel()
        }
    }

    var panelIsVisible: () -> Bool = { false }
    var showPanel: () -> Void = {}
    var updateStatus: () -> Void = {}
    var updateLevel: () -> Void = {}
    var resizePanel: () -> Void = {}
    var currentSize = PanelPreset.standard.size(expanded: false)
    var applySize: (CGSize) -> Void = { _ in }
    var hidePanel: () -> Void = {}
    enum SettingsTab: String, CaseIterable {
        case general = "Geral", profile = "Perfis", apple = "Apple", cloud = "OpenAI", shortcuts = "Atalhos"
    }
    var settingsTab = SettingsTab.general
    func settings(_ tab: SettingsTab) {
        settingsTab = tab
        openSettings()
    }
    var openSettings: () -> Void = {}
}
