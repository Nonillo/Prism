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

/// Available global shortcut combinations.
enum HotKeyPreset: String, CaseIterable, Identifiable, Sendable {
    case cmdShiftV, optCmdV, ctrlCmdV, cmdShiftC

    var id: String { rawValue }

    var display: String {
        switch self {
        case .cmdShiftV: "⇧⌘V"
        case .optCmdV: "⌥⌘V"
        case .ctrlCmdV: "⌃⌘V"
        case .cmdShiftC: "⇧⌘C"
        }
    }

    var keys: [String] {
        switch self {
        case .cmdShiftV: ["⇧", "⌘", "V"]
        case .optCmdV: ["⌥", "⌘", "V"]
        case .ctrlCmdV: ["⌃", "⌘", "V"]
        case .cmdShiftC: ["⇧", "⌘", "C"]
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

    private let defaults = UserDefaults.standard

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
    var hotKey: HotKeyPreset { didSet { defaults.set(hotKey.rawValue, forKey: "hotKey") } }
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
            "hotKey": HotKeyPreset.cmdShiftV.rawValue,
            "onboarding": false
        ])
        historyLimit = defaults.integer(forKey: "historyLimit")
        captureImages = defaults.bool(forKey: "captureImages")
        autoPaste = defaults.bool(forKey: "autoPaste")
        isPaused = defaults.bool(forKey: "isPaused")
        showPreview = defaults.bool(forKey: "showPreview")
        accent = AccentChoice(rawValue: defaults.string(forKey: "accent") ?? "") ?? .prism
        hotKey = HotKeyPreset(rawValue: defaults.string(forKey: "hotKey") ?? "") ?? .cmdShiftV
        hasCompletedOnboarding = defaults.bool(forKey: "onboarding")
        if let data = defaults.data(forKey: "excludedApps"),
           let apps = try? JSONDecoder().decode([ExcludedApp].self, from: data) {
            excludedApps = apps
        } else {
            excludedApps = Self.defaultExcludedApps
        }
    }

    func isExcluded(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return excludedApps.contains { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }
    }
}
