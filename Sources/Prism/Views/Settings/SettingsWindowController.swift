import AppKit
import SwiftUI
import Observation

enum SettingsSection: String, CaseIterable, Identifiable {
    case general, appearance, exclusions, snippets, about
    var id: String { rawValue }

    var label: String {
        switch self {
        case .general: "General"
        case .appearance: "Apariencia"
        case .exclusions: "Exclusiones"
        case .snippets: "Snippets"
        case .about: "Acerca de"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .appearance: "paintbrush.fill"
        case .exclusions: "hand.raised.fill"
        case .snippets: "text.quote"
        case .about: "info.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .appearance: .pink
        case .exclusions: .red
        case .snippets: .purple
        case .about: .blue
        }
    }
}

@Observable
final class SettingsRouter {
    var section: SettingsSection = .general
}

final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    let router = SettingsRouter()

    func show(_ section: SettingsSection? = nil) {
        if let section { router.section = section }
        if window == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 880, height: 600),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            window.title = "Ajustes de Prism"
            window.titlebarAppearsTransparent = true
            window.toolbarStyle = .unified
            window.isReleasedWhenClosed = false
            window.minSize = NSSize(width: 760, height: 520)
            window.contentViewController = NSHostingController(rootView: SettingsView(router: router))
            window.setContentSize(NSSize(width: 880, height: 600))
            window.center()
            window.delegate = self
            window.setFrameAutosaveName("PrismSettings")
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // Al cerrar Ajustes, la app vuelve a quedar en segundo plano.
        NSApp.hide(nil)
    }
}
