import SwiftUI
import Observation

struct ExcludedApp: Codable, Hashable, Identifiable, Sendable {
    var bundleID: String
    var name: String
    var id: String { bundleID }
}

enum AccentChoice: String, CaseIterable, Identifiable, Sendable {
    case prism, blue, purple, pink, orange, green, graphite

    var id: String { rawValue }

    var label: String {
        switch self {
        case .prism: String(localized: "Prism", comment: "Accent color name")
        case .blue: String(localized: "Blue")
        case .purple: String(localized: "Purple")
        case .pink: String(localized: "Pink")
        case .orange: String(localized: "Orange")
        case .green: String(localized: "Green")
        case .graphite: String(localized: "Graphite")
        }
    }

    var color: Color {
        switch self {
        case .prism: Color(red: 0.42, green: 0.36, blue: 0.98)
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .orange: .orange
        case .green: .green
        case .graphite: .gray
        }
    }

    /// Decorative gradient used in icons and headers.
    var gradient: LinearGradient {
        switch self {
        case .prism:
            LinearGradient(colors: [Color(red: 0.35, green: 0.55, blue: 1.0),
                                    Color(red: 0.62, green: 0.36, blue: 0.98),
                                    Color(red: 0.98, green: 0.42, blue: 0.62)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        default:
            LinearGradient(colors: [color.opacity(0.85), color], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

@Observable
final class Preferences {
    static let shared = Preferences()

    static let defaultExcludedApps: [ExcludedApp] = [
        ExcludedApp(bundleID: "com.1password.1password", name: "1Password"),
        ExcludedApp(bundleID: "com.agilebits.onepassword7", name: "1Password 7"),
        ExcludedApp(bundleID: "com.bitwarden.desktop", name: "Bitwarden"),
        ExcludedApp(bundleID: "com.apple.keychainaccess", name: "Keychain Access"),
        ExcludedApp(bundleID: "com.apple.Passwords", name: "Passwords"),
        ExcludedApp(bundleID: "com.dashlane.Dashlane", name: "Dashlane"),
        ExcludedApp(bundleID: "org.keepassxc.keepassxc", name: "KeePassXC"),
        ExcludedApp(bundleID: "com.lastpass.LastPass", name: "LastPass"),
        ExcludedApp(bundleID: "in.sinew.Enpass-Desktop", name: "Enpass"),
        ExcludedApp(bundleID: "me.proton.pass.electron", name: "Proton Pass")
    ]

    private let defaults = AppEnvironment.defaults

    var historyLimit: Int { didSet { defaults.set(historyLimit, forKey: "historyLimit") } }
    var captureImages: Bool { didSet { defaults.set(captureImages, forKey: "captureImages") } }
    var autoPaste: Bool { didSet { defaults.set(autoPaste, forKey: "autoPaste") } }
    var isPaused: Bool {
        didSet {
            defaults.set(isPaused, forKey: "isPaused")
            AppDelegate.shared?.refreshStatusIcon()
        }
    }
    var showPreview: Bool { didSet { defaults.set(showPreview, forKey: "showPreview") } }
    var accent: AccentChoice { didSet { defaults.set(accent.rawValue, forKey: "accent") } }
    var hotKey: HotKey {
        didSet {
            defaults.set(Int(hotKey.keyCode), forKey: "hotKeyCode")
            defaults.set(Int(hotKey.carbonModifiers), forKey: "hotKeyModifiers")
        }
    }
    var stackToggleHotKey: HotKey {
        didSet { Self.store(stackToggleHotKey, prefix: "stackToggle", in: defaults) }
    }
    var stackPasteHotKey: HotKey {
        didSet { Self.store(stackPasteHotKey, prefix: "stackPaste", in: defaults) }
    }
    /// Paste the most recently copied stack item first.
    var stackReverseOrder: Bool { didSet { defaults.set(stackReverseOrder, forKey: "stackReverse") } }
    /// Minutes without copying or pasting before the paste stack stops (0 = never).
    var stackIdleMinutes: Int { didSet { defaults.set(stackIdleMinutes, forKey: "stackIdleMinutes") } }
    static let stackIdleChoices = [0, 5, 10, 30]

    func hotKey(for slot: HotKeySlot) -> HotKey {
        switch slot {
        case .popup: hotKey
        case .stackToggle: stackToggleHotKey
        case .stackPaste: stackPasteHotKey
        }
    }

    func setHotKey(_ hotKey: HotKey, for slot: HotKeySlot) {
        switch slot {
        case .popup: self.hotKey = hotKey
        case .stackToggle: stackToggleHotKey = hotKey
        case .stackPaste: stackPasteHotKey = hotKey
        }
    }

    var alwaysPastePlainText: Bool { didSet { defaults.set(alwaysPastePlainText, forKey: "alwaysPlainText") } }
    var detectSensitiveData: Bool { didSet { defaults.set(detectSensitiveData, forKey: "detectSensitive") } }
    /// Minutes before unpinned sensitive items are deleted (0 = never).
    var sensitiveExpiryMinutes: Int {
        didSet { defaults.set(sensitiveExpiryMinutes, forKey: "sensitiveExpiryMinutes") }
    }

    static let sensitiveExpiryChoices = [0, 1, 5, 15, 60]
    var hasCompletedOnboarding: Bool { didSet { defaults.set(hasCompletedOnboarding, forKey: "onboarding") } }
    var excludedApps: [ExcludedApp] {
        didSet {
            if let data = try? JSONEncoder().encode(excludedApps) { defaults.set(data, forKey: "excludedApps") }
        }
    }

    private init() {
        defaults.register(defaults: [
            "historyLimit": 200,
            "captureImages": true,
            "autoPaste": true,
            "isPaused": false,
            "showPreview": true,
            "accent": AccentChoice.prism.rawValue,
            "onboarding": false,
            "alwaysPlainText": false,
            "detectSensitive": true,
            "sensitiveExpiryMinutes": 5,
            "stackReverse": false,
            "stackIdleMinutes": 10
        ])
        historyLimit = defaults.integer(forKey: "historyLimit")
        captureImages = defaults.bool(forKey: "captureImages")
        autoPaste = defaults.bool(forKey: "autoPaste")
        isPaused = defaults.bool(forKey: "isPaused")
        showPreview = defaults.bool(forKey: "showPreview")
        accent = AccentChoice(rawValue: defaults.string(forKey: "accent") ?? "") ?? .prism
        hotKey = Self.loadHotKey(from: defaults)
        stackToggleHotKey = Self.loadHotKey(prefix: "stackToggle", fallback: HotKeySlot.stackToggle.defaultHotKey, from: defaults)
        stackPasteHotKey = Self.loadHotKey(prefix: "stackPaste", fallback: HotKeySlot.stackPaste.defaultHotKey, from: defaults)
        stackReverseOrder = defaults.bool(forKey: "stackReverse")
        stackIdleMinutes = defaults.integer(forKey: "stackIdleMinutes")
        alwaysPastePlainText = defaults.bool(forKey: "alwaysPlainText")
        detectSensitiveData = defaults.bool(forKey: "detectSensitive")
        sensitiveExpiryMinutes = defaults.integer(forKey: "sensitiveExpiryMinutes")
        hasCompletedOnboarding = defaults.bool(forKey: "onboarding")
        if let data = defaults.data(forKey: "excludedApps"),
           let apps = try? JSONDecoder().decode([ExcludedApp].self, from: data) {
            excludedApps = apps
        } else {
            excludedApps = Self.defaultExcludedApps
        }
    }

    /// Reads the shortcut, migrating the v1.0.0 preset setting ("hotKey") if needed.
    private static func loadHotKey(from defaults: UserDefaults) -> HotKey {
        if defaults.object(forKey: "hotKeyCode") != nil {
            let candidate = HotKey(keyCode: UInt32(defaults.integer(forKey: "hotKeyCode")),
                                   carbonModifiers: UInt32(defaults.integer(forKey: "hotKeyModifiers")))
            return candidate.isValid ? candidate : .default
        }
        guard let legacy = defaults.string(forKey: "hotKey") else { return .default }
        let migrated = HotKey.fromLegacyPreset(legacy) ?? .default
        defaults.set(Int(migrated.keyCode), forKey: "hotKeyCode")
        defaults.set(Int(migrated.carbonModifiers), forKey: "hotKeyModifiers")
        defaults.removeObject(forKey: "hotKey")
        return migrated
    }

    private static func loadHotKey(prefix: String, fallback: HotKey, from defaults: UserDefaults) -> HotKey {
        guard defaults.object(forKey: prefix + "KeyCode") != nil else { return fallback }
        let candidate = HotKey(keyCode: UInt32(defaults.integer(forKey: prefix + "KeyCode")),
                               carbonModifiers: UInt32(defaults.integer(forKey: prefix + "Modifiers")))
        return candidate.isValid ? candidate : fallback
    }

    private static func store(_ hotKey: HotKey, prefix: String, in defaults: UserDefaults) {
        defaults.set(Int(hotKey.keyCode), forKey: prefix + "KeyCode")
        defaults.set(Int(hotKey.carbonModifiers), forKey: prefix + "Modifiers")
    }

    func isExcluded(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return excludedApps.contains { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }
    }
}
