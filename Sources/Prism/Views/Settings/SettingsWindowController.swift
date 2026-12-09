import AppKit
import SwiftUI
import Observation

enum SettingsSection: String, CaseIterable, Identifiable {
    case general, appearance, exclusions, snippets, about
    var id: String { rawValue }

    var label: String {
        switch self {
        case .general: String(localized: "General")
        case .appearance: String(localized: "Appearance")
        case .exclusions: String(localized: "Exclusions")
        case .snippets: String(localized: "Snippets")
        case .about: String(localized: "About")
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
    static let minSize = NSSize(width: 760, height: 520)

    private var window: NSWindow?
    let router = SettingsRouter()

    func show(_ section: SettingsSection? = nil) {
        if let section { router.section = section }
        if window == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 880, height: 600),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            window.title = String(localized: "Prism Settings")
            // A real toolbar lets the system place the pane title in the title bar, inset the
            // content below it and draw the Liquid Glass scroll-edge effect when panes scroll.
            let toolbar = NSToolbar(identifier: "PrismSettingsToolbar")
            toolbar.displayMode = .iconOnly
            window.toolbar = toolbar
            window.toolbarStyle = .unified
            window.isReleasedWhenClosed = false
            window.contentMinSize = Self.minSize
            window.contentViewController = NSHostingController(rootView: SettingsView(router: router))
            window.setContentSize(NSSize(width: 880, height: 600))
            window.center()
            window.delegate = self
            window.setFrameAutosaveName("PrismSettings")
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        AccessibilityStatus.shared.setSettingsVisible(true)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        AccessibilityStatus.shared.setSettingsVisible(true)
    }

    func windowWillClose(_ notification: Notification) {
        AccessibilityStatus.shared.setSettingsVisible(false)
        // Closing Settings sends the app back to the background.
        NSApp.hide(nil)
    }
}
