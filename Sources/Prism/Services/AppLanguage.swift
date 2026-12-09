import AppKit
import SwiftUI

/// In-app language override, stored as `AppleLanguages` in Prism's own defaults domain.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, english, spanish

    var id: String { rawValue }

    /// Language names are shown in their own language; only "System" is translated.
    var title: Text {
        switch self {
        case .system: Text("System")
        case .english: Text(verbatim: "English")
        case .spanish: Text(verbatim: "Español")
        }
    }

    private var code: String? {
        switch self {
        case .system: nil
        case .english: "en"
        case .spanish: "es"
        }
    }

    private static let key = "AppleLanguages"

    /// Reads only Prism's own domain, so the global language list counts as "System".
    static var current: AppLanguage {
        let domain = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
        guard let first = (domain?[key] as? [String])?.first else { return .system }
        if first.hasPrefix("es") { return .spanish }
        if first.hasPrefix("en") { return .english }
        return .system
    }

    /// Persists the choice and relaunches Prism so every string reloads.
    static func apply(_ language: AppLanguage) {
        if let code = language.code {
            UserDefaults.standard.set([code], forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
        UserDefaults.standard.synchronize()
        relaunch()
    }

    private static func relaunch() {
        let path = Bundle.main.bundleURL.path
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        // Give this instance time to quit before the new one starts (avoids a hotkey clash).
        task.arguments = ["-c", "sleep 0.8; /usr/bin/open -n \"$0\"", path]
        do {
            try task.run()
        } catch {
            NSLog("Prism: could not relaunch: \(error)")
            return
        }
        NSApp.terminate(nil)
    }
}
