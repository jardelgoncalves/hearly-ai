import AppKit
import SwiftUI

final class SessionPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var requestHide: () -> Void = {}
    override func cancelOperation(_ sender: Any?) { requestHide() }
}

@main @MainActor
final class HearlyApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = HearlyApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    private let model = HearlyModel()
    private let panel = SessionPanel(contentRect: NSRect(origin: .zero, size: PanelPreset.standard.size(expanded: false)),
                                     styleMask: [.borderless, .nonactivatingPanel, .resizable],
                                     backing: .buffered, defer: false)
    private var item: NSStatusItem?
    private var audioPicker: ApplicationPicker?
    private var settings: NSWindow?
    private let defaults = UserDefaults.standard
    private var applyingFrame = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        InterfaceSettings.shared.didChange = { [weak self] in
            self?.settings?.title = ui("Ajustes do Hearly")
            self?.refreshStatus()
        }
        model.updateStatus = { [weak self] in self?.refreshStatus() }
        model.updateLevel = { [weak self] in self?.applyLevel() }
        model.resizePanel = { [weak self] in self?.resizePanel() }
        model.applySize = { [weak self] size in
            guard let self, let screen = panel.screen ?? NSScreen.main else { return }
            applyFrame(PanelLayout.resized(panel.frame, to: size, visible: screen.visibleFrame))
            rememberSize()
        }
        model.panelIsVisible = { [weak self] in self?.panel.isVisible ?? false }
        model.showPanel = { [weak self] in self?.showPanel() }
        model.hidePanel = { [weak self] in self?.panel.orderOut(nil) }
        model.openSettings = { [weak self] in self?.showSettings() }
        panel.requestHide = { [weak self] in self?.model.requestHide() }
        model.audio.presentPicker = { [weak self] in
            guard let self else { return }
            audioPicker?.close()
            audioPicker = ApplicationPicker()
            audioPicker?.present(for: model.audio)
        }
        model.audio.onPhaseChange = { [weak self] in self?.audioChanged() }
        panel.title = "Hearly"
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.isFloatingPanel = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.minSize = PanelLayout.minimum
        panel.maxSize = PanelLayout.maximum
        let view = NSHostingView(rootView: PanelView(model: model))
        view.sizingOptions = []
        panel.contentView = view
        panel.delegate = self
        model.shortcuts.start(using: GlobalShortcuts.shared) { [weak self] action in
            self?.model.perform(action)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(refreshKeyboard),
                                                name: NSTextInputContext.keyboardSelectionDidChangeNotification,
                                                object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(willSleep(_:)),
                                                         name: NSWorkspace.willSleepNotification, object: nil)
        refreshStatus()
        applyLevel()
        restoreFrame()
        showPanel()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func audioChanged() {
        let audio = model.audio
        if !audio.isMonitoring && !audio.canReconnect && audio.phase != .ready && audio.phase != .choosing {
            audioPicker?.close()
            audioPicker = nil
            model.resetHideWarning()
        }
        if !audio.isMonitoring && !model.session.active { model.expanded = false }
        if case .failed = audio.phase { showPanel() }
        if audio.phase == .idle && audio.pendingTranscript != nil { showPanel() }
        refreshStatus()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if model.audio.pendingTranscript != nil || !model.audio.transcript.allTurns.isEmpty {
            let alert = NSAlert()
            alert.messageText = ui("Sair sem salvar a transcrição?")
            alert.informativeText = ui("Ao sair, a transcrição em memória será descartada.")
            alert.addButton(withTitle: ui("Revisar antes de sair"))
            alert.addButton(withTitle: ui("Sair sem salvar"))
            alert.addButton(withTitle: ui("Cancelar"))
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                if model.audio.phase != .idle { model.endSession() }
                showPanel()
                return .terminateCancel
            case .alertSecondButtonReturn: break
            default: return .terminateCancel
            }
        }
        guard model.audio.mayBeCapturing else { return .terminateNow }
        model.audio.end()
        Task {
            await model.audio.waitForTransition()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        model.shortcuts.stop()
        audioPicker?.close()
        model.endSession()
        if let item { NSStatusBar.system.removeStatusItem(item) }
    }

    @objc private func willSleep(_ notification: Notification) {
        model.audio.prepareForSleep()
    }

    private func applyLevel() {
        panel.level = model.pinned ? .floating : .normal
    }

    private func showPanel() {
        fitToScreen()
        panel.orderFrontRegardless()
    }

    @objc private func togglePanel() {
        if panel.isVisible { model.requestHide() } else { showPanel() }
    }

    @objc private func refreshKeyboard() {
        model.shortcuts.activate([])
        model.shortcuts.activate(model.shortcutCommands)
    }

    private func refreshStatus() {
        model.shortcuts.activate(model.shortcutCommands)
        guard model.showIcon || model.audio.isMonitoring else {
            if let item { NSStatusBar.system.removeStatusItem(item) }
            item = nil
            return
        }
        if item == nil {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        }
        guard let button = item?.button else { return }
        let audio = model.audio
        let phase: Session.Phase = audio.isMonitoring
            ? (audio.mayBeCapturing ? .playing : .paused) : model.session.phase
        let state: String
        if audio.phase != .idle {
            state = [ui(audio.status), audio.sourceLabel, ui(audio.mode.rawValue)].compactMap { $0 }.joined(separator: " · ")
        } else {
            state = switch phase {
            case .idle: ui("Inativo")
            case .playing: ui("Simulação em andamento")
            case .paused: ui("Simulação em pausa")
            }
        }
        button.image = Self.statusImage(phase)
        button.toolTip = "Hearly · " + state
        button.setAccessibilityLabel("Hearly, " + state)
        button.target = self
        button.action = #selector(statusClick)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private static func statusImage(_ phase: Session.Phase) -> NSImage {
        let width: CGFloat = phase == .idle ? 18 : 26
        let image = NSImage(size: NSSize(width: width, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            for (index, h) in [4, 13, 7, 16, 6].enumerated() {
                let rect = NSRect(x: 1 + 3.5 * CGFloat(index), y: 9 - CGFloat(h) / 2,
                                  width: 2.1, height: CGFloat(h))
                NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
            }
            if phase == .playing {
                NSBezierPath(ovalIn: NSRect(x: 20, y: 7, width: 5, height: 5)).fill()
            } else if phase == .paused {
                for x in [19, 23] {
                    NSBezierPath(rect: NSRect(x: x, y: 5, width: 2, height: 8)).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    @objc private func statusClick(_ button: NSStatusBarButton) {
        guard NSApp.currentEvent?.type == .rightMouseUp ||
                NSApp.currentEvent?.modifierFlags.contains(.control) == true else {
            togglePanel()
            return
        }
        let menu = NSMenu()
        func add(_ name: String, _ action: Selector, _ command: SessionCommand? = nil) {
            let shortcut = command.flatMap { model.shortcuts.active($0) }
            let entry = menu.addItem(withTitle: name, action: action, keyEquivalent: shortcut?.key.lowercased() ?? "")
            if let shortcut { entry.keyEquivalentModifierMask = shortcut.modifiers.flags }
            entry.target = self
        }
        add(panel.isVisible ? ui("Recolher Hearly") : ui("Mostrar Hearly"), #selector(togglePanel), .panel)
        let audio = model.audio
        if audio.isMonitoring {
            if audio.canPause {
                add(audio.phase == .paused ? ui("Retomar captura") : ui("Pausar captura"), #selector(togglePause), .pause)
            }
            add(ui("Encerrar captura"), #selector(endSession))
        } else if model.session.active {
            add(model.session.phase == .paused ? ui("Retomar simulação") : ui("Pausar simulação"), #selector(togglePause), .pause)
            add(ui("Encerrar simulação"), #selector(endSession))
        } else {
            add(audio.pendingTranscript == nil ? ui("Preparar sessão…") : ui("Revisar transcrição…"), #selector(prepare))
        }
        if model.shortcutCommands.contains(.expand) {
            add(model.expanded ? ui("Modo compacto") : ui("Expandir"), #selector(toggleExpanded), .expand)
        }
        if audio.heldReading != nil {
            add(ui("Voltar à leitura ao vivo"), #selector(toggleReadingHold))
        } else if model.session.phase == .playing || (audio.mode == .apple && audio.phase == .listening &&
            audio.questionTurn != nil && !audio.coach.busy && audio.coach.status == .ready) {
            add(ui("Gerar sugestão"), #selector(suggest), .suggest)
        }
        menu.addItem(.separator())
        add(model.shortcuts.issues.isEmpty ? ui("Atalhos…") : ui("Revisar atalhos em conflito…"), #selector(showShortcuts))
        add(ui("Ajustes…"), #selector(showSettings))
        add(ui("Sair do Hearly"), #selector(quit))
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY), in: button)
    }

    @objc private func prepare() { showPanel() }
    @objc private func showShortcuts() { model.settings(.shortcuts) }
    @objc private func toggleExpanded() { model.perform(.expand) }
    @objc private func toggleReadingHold() { model.toggleReadingHold() }
    @objc private func suggest() { model.perform(.suggest) }
    @objc private func togglePause() { model.perform(.pause) }
    @objc private func endSession() { model.endSession() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func showSettings() {
        if settings == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 544),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = ui("Ajustes do Hearly")
            window.isReleasedWhenClosed = false
            window.isRestorable = false
            window.level = .floating
            window.contentView = NSHostingView(rootView: SettingsView(model: model))
            window.center()
            settings = window
        }
        NSApp.activate()
        settings?.makeKeyAndOrderFront(nil)
    }

    // Store display-relative offsets so rearranging monitors doesn't strand the panel.
    private var mode: String { model.expanded ? "expanded" : "compact" }

    private func screenID(_ screen: NSScreen) -> String {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.stringValue ?? "main"
    }

    private func size(on screen: NSScreen) -> CGSize {
        let key = "size.\(screenID(screen)).\(mode)"
        if let value = defaults.string(forKey: key) { return NSSizeFromString(value) }
        return PanelPreset.standard.size(expanded: model.expanded)
    }

    private func restoreFrame() {
        let button = item?.button
        let last = defaults.string(forKey: "lastScreen")
        guard let screen = NSScreen.screens.first(where: { screenID($0) == last })
                ?? button?.window?.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let desired = size(on: screen)
        let x = button?.window?.frame.midX ?? visible.maxX
        var origin = CGPoint(x: x - desired.width / 2, y: visible.maxY - 10)
        if let saved = defaults.string(forKey: "position.\(screenID(screen))") {
            let offset = NSPointFromString(saved)
            origin = CGPoint(x: visible.minX + offset.x, y: visible.maxY - offset.y)
        }
        applyFrame(PanelLayout.frame(size: desired, visible: visible, topLeft: origin))
    }

    private func resizePanel() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        applyFrame(PanelLayout.resized(panel.frame, to: size(on: screen), visible: screen.visibleFrame))
    }

    private func applyFrame(_ frame: CGRect) {
        model.currentSize = frame.size
        guard panel.frame != frame else { return }
        applyingFrame = true
        panel.setFrame(frame, display: true)
        applyingFrame = false
    }

    private func fitToScreen() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let f = panel.frame
        applyFrame(PanelLayout.frame(size: f.size, visible: screen.visibleFrame,
                                     topLeft: CGPoint(x: f.minX, y: f.maxY)))
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { fitToScreen() }

    func windowDidMove(_ notification: Notification) { rememberPosition() }

    private func rememberPosition() {
        guard !applyingFrame, panel.isVisible, let screen = panel.screen else { return }
        let id = screenID(screen)
        let point = CGPoint(x: panel.frame.minX - screen.visibleFrame.minX,
                            y: screen.visibleFrame.maxY - panel.frame.maxY)
        defaults.set(id, forKey: "lastScreen")
        defaults.set(NSStringFromPoint(point), forKey: "position." + id)
    }

    func windowDidResize(_ notification: Notification) {
        if panel.inLiveResize { model.currentSize = panel.frame.size }
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        fitToScreen()
        rememberSize()
    }

    private func rememberSize() {
        guard let screen = panel.screen else { return }
        defaults.set(NSStringFromSize(panel.frame.size), forKey: "size.\(screenID(screen)).\(mode)")
        rememberPosition()
    }
}
