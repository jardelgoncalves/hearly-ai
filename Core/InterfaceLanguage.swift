import Foundation
import Observation

enum InterfaceLanguage: String, CaseIterable {
    case portuguese = "pt-BR", english = "en"

    var name: String { self == .english ? "English" : "Português" }

    // Select this table explicitly so the panel and AppKit menus use the
    // same language even when macOS uses a different preferred language.
    func text(_ key: String) -> String {
        guard self == .english else { return key }
        return Self.englishBundle?.localizedString(forKey: key, value: key, table: "Hearly") ?? key
    }

    private static let englishBundle = Bundle(for: InterfaceSettings.self)
        .url(forResource: "en", withExtension: "lproj").flatMap(Bundle.init(url:))
}

@MainActor @Observable
final class InterfaceSettings {
    static let shared = InterfaceSettings()
    private let defaults: UserDefaults
    @ObservationIgnored var didChange: () -> Void = {}

    var language: InterfaceLanguage {
        didSet {
            guard language != oldValue else { return }
            defaults.set(language.rawValue, forKey: "interfaceLanguage")
            didChange()
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        language = InterfaceLanguage(rawValue: defaults.string(forKey: "interfaceLanguage") ?? "") ?? .portuguese
    }
}

@MainActor func ui(_ key: String) -> String {
    InterfaceSettings.shared.language.text(key)
}
