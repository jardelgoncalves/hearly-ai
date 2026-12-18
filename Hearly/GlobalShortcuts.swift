import AppKit
import Carbon.HIToolbox

extension Shortcut.Modifiers {
    var flags: NSEvent.ModifierFlags {
        switch self {
        case .controlCommand: [.control, .command]
        case .controlShift: [.control, .shift]
        case .optionCommand: [.option, .command]
        case .commandShift: [.command, .shift]
        case .controlOptionCommand: [.control, .option, .command]
        case .controlShiftCommand: [.control, .shift, .command]
        }
    }

    var carbon: UInt32 {
        var result = 0
        if flags.contains(.control) { result |= controlKey }
        if flags.contains(.command) { result |= cmdKey }
        if flags.contains(.option) { result |= optionKey }
        if flags.contains(.shift) { result |= shiftKey }
        return UInt32(result)
    }
}

/// Receives only registered hot-key IDs on the application event target.
@MainActor final class GlobalShortcuts: ShortcutRegistrar {
    static let shared = GlobalShortcuts()
    nonisolated static let signature: UInt32 = 0x48726C79 // Hrly
    private var handler: EventHandlerRef?
    private var nextID: UInt32 = 0
    private var actions: [UInt32: @MainActor () -> Void] = [:]
    private var held = Set<UInt32>()
    private init() {}

    private func install() throws {
        guard handler == nil else { return }
        var events = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard status == noErr, key.signature == GlobalShortcuts.signature else {
                return OSStatus(eventNotHandledErr)
            }
            let id = key.id
            let pressed = GetEventKind(event) == kEventHotKeyPressed
            MainActor.assumeIsolated { GlobalShortcuts.shared.handle(id, pressed: pressed) }
            return noErr
        }, events.count, &events, nil, &handler)
        guard status == noErr else { throw ShortcutIssue.unavailable }
    }

    private func handle(_ id: UInt32, pressed: Bool) {
        guard let action = actions[id] else { return }
        if !pressed { held.remove(id); return }
        guard held.insert(id).inserted else { return }
        action()
    }

    func register(_ shortcut: Shortcut, perform: @escaping @MainActor () -> Void) throws -> Release {
        try install()
        guard let code = Self.keyCode(for: shortcut.key) else { throw ShortcutIssue.unavailable }
        let modifiers = shortcut.modifiers.carbon
        if Self.reserved(code, modifiers) { throw ShortcutIssue.system }
        nextID &+= 1
        let id = nextID
        var ref: EventHotKeyRef?
        let result = RegisterEventHotKey(code, modifiers, EventHotKeyID(signature: Self.signature, id: id),
                                         GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref)
        if result == eventHotKeyExistsErr { throw ShortcutIssue.occupied }
        guard result == noErr, let ref else { throw ShortcutIssue.unavailable }
        actions[id] = perform
        return { [self] in
            guard actions.removeValue(forKey: id) != nil else { return }
            held.remove(id)
            UnregisterEventHotKey(ref)
            if actions.isEmpty, let handler {
                RemoveEventHandler(handler)
                self.handler = nil
            }
        }
    }

    private static func reserved(_ code: UInt32, _ modifiers: UInt32) -> Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr,
              let values = list?.takeRetainedValue() as? [[String: Any]] else { return false }
        return values.contains {
            ($0[kHISymbolicHotKeyEnabled as String] as? Bool) == true &&
            ($0[kHISymbolicHotKeyCode as String] as? UInt32) == code &&
            ($0[kHISymbolicHotKeyModifiers as String] as? UInt32) == modifiers
        }
    }

    // Resolve the displayed character using the current Latin layout, including non-US keyboards.
    private static func keyCode(for key: String) -> UInt32? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return nil }
        return withExtendedLifetime(source) {
            let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
            for code in UInt16(0)...50 {
                for flags in [UInt32(0), UInt32(shiftKey >> 8)] {
                    var state: UInt32 = 0
                    var length = 0
                    var character: UniChar = 0
                    let result = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDisplay), flags,
                                                UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                                                &state, 1, &length, &character)
                    if result == noErr, length == 1, String(utf16CodeUnits: &character, count: 1).uppercased() == key {
                        return UInt32(code)
                    }
                }
            }
            return nil
        }
    }
}
