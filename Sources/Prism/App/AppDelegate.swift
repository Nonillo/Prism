import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private(set) static weak var shared: AppDelegate?

    private var statusItem: NSStatusItem!
    private var panelController: PanelController!
    private let settingsController = SettingsWindowController()
    private let menu = NSMenu()

    private var prefs: Preferences { .shared }
    private var store: DataStore { .shared }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        _ = store
        panelController = PanelController()
        setupMainMenu()
        #if PRISM_DEMO
        // Demo builds: no menu bar icon, no global shortcuts, no clipboard capture.
        DemoDirector.shared.run()
        #else
        setupStatusItem()
        registerHotKeys()
        ClipboardMonitor.shared.start()

        if !prefs.hasCompletedOnboarding {
            prefs.hasCompletedOnboarding = true
            settingsController.show(.general)
        }
        #endif
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.save()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsController.show()
        return true
    }

    // MARK: - Hotkey

    /// Registers `slot` with `hotKey` (default: the saved one) and returns the Carbon status.
    @discardableResult
    private func registerHotKey(_ slot: HotKeySlot, _ hotKey: HotKey? = nil) -> OSStatus {
        #if PRISM_DEMO
        noErr // the demo build never registers global shortcuts
        #else
        HotKeyManager.shared.register(hotKey ?? prefs.hotKey(for: slot), for: slot) { [weak self] in
            self?.hotKeyFired(slot)
        }
        #endif
    }

    /// Registers every shortcut that should be live. The "paste next" shortcut only exists
    /// while the paste stack is active, so ⌃⌘V is left alone for other apps the rest of the time.
    func registerHotKeys() {
        registerHotKey(.popup)
        registerHotKey(.stackToggle)
        if PasteStack.shared.isActive {
            registerHotKey(.stackPaste)
        } else {
            HotKeyManager.shared.unregister(.stackPaste)
        }
    }

    private func hotKeyFired(_ slot: HotKeySlot) {
        switch slot {
        case .popup: panelController.toggle()
        case .stackToggle: PasteStack.shared.toggle()
        case .stackPaste: PasteStack.shared.pasteNext()
        }
    }

    /// Switches `slot` to a new shortcut live. If it can't be registered, the previous one
    /// stays active and `false` is returned. All shortcuts are re-registered afterwards
    /// (they're suspended while recording).
    func applyHotKey(_ hotKey: HotKey, for slot: HotKeySlot) -> Bool {
        let isLive = slot != .stackPaste || PasteStack.shared.isActive
        var ok = true
        if isLive {
            ok = registerHotKey(slot, hotKey) == noErr
            HotKeyManager.shared.unregister(slot)
        }
        if ok { prefs.setHotKey(hotKey, for: slot) }
        registerHotKeys()
        return ok
    }

    /// Temporarily disables all global shortcuts (while recording a new one).
    func suspendHotKeys() {
        HotKeyManager.shared.unregisterAll()
    }

    // MARK: - Paste stack

    func stackDidChangeState() {
        registerHotKeys()
        refreshStatusIcon()
    }

    func stackDidChangeCount() {
        refreshStatusIcon()
    }

    // MARK: - Main menu (needed for ⌘C/⌘V/⌘Z in text fields)

    private func setupMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Prism")
        let settings = NSMenuItem(title: String(localized: "Settings…"), action: #selector(openSettingsAction), keyEquivalent: ",")
        settings.target = self
        appMenu.addItem(settings)
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: String(localized: "Hide Prism"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        appMenu.addItem(NSMenuItem(title: String(localized: "Quit Prism"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: String(localized: "Edit"))
        editMenu.addItem(NSMenuItem(title: String(localized: "Undo"), action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: String(localized: "Redo"), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redo)
        editMenu.addItem(.separator())
        editMenu.addItem(NSMenuItem(title: String(localized: "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: String(localized: "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: String(localized: "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = editMenu
        main.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: String(localized: "Window"))
        windowMenu.addItem(NSMenuItem(title: String(localized: "Close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowMenu.addItem(NSMenuItem(title: String(localized: "Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        windowItem.submenu = windowMenu
        main.addItem(windowItem)

        NSApp.mainMenu = main
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = StatusIcon.make(paused: prefs.isPaused)
        statusItem.button?.toolTip = "Prism"
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    /// Icon plus, while the paste stack is active, its item count next to it.
    func refreshStatusIcon() {
        guard let button = statusItem?.button else { return }
        button.image = StatusIcon.make(paused: prefs.isPaused)
        let stack = PasteStack.shared
        if stack.isActive {
            button.attributedTitle = NSAttributedString(string: "\(stack.count)", attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
                .baselineOffset: 0.5
            ])
            button.imagePosition = .imageLeading
            button.toolTip = String(localized: "Paste Stack · \(stack.count) items")
        } else {
            button.title = ""
            button.imagePosition = .imageOnly
            button.toolTip = "Prism"
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem()
        header.view = MenuHeaderView.make(paused: prefs.isPaused, count: store.items.count)
        menu.addItem(header)
        menu.addItem(.separator())

        let recent = Array(store.items.prefix(10))
        if recent.isEmpty {
            let empty = NSMenuItem(title: String(localized: "History is empty"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            menu.addItem(NSMenuItem.sectionHeader(title: String(localized: "Recent")))
            for (index, item) in recent.enumerated() {
                let title = item.menuTitle.isEmpty ? item.kind.label : item.menuTitle
                let menuItem = NSMenuItem(title: title, action: #selector(pasteRecent(_:)),
                                          keyEquivalent: index < 9 ? "\(index + 1)" : (index == 9 ? "0" : ""))
                menuItem.keyEquivalentModifierMask = []
                menuItem.target = self
                menuItem.representedObject = item.id
                menuItem.image = StatusIcon.menuImage(for: item)
                if item.isPinned { menuItem.state = .on; menuItem.onStateImage = NSImage(systemSymbolName: "pin.fill", accessibilityDescription: String(localized: "Pinned")) }
                menuItem.toolTip = item.displayText.map { String($0.prefix(400)) }
                menu.addItem(menuItem)
            }
        }

        menu.addItem(.separator())

        let open = NSMenuItem(title: String(localized: "Open Prism"), action: #selector(openPanel), keyEquivalent: "")
        open.target = self
        open.image = NSImage(systemSymbolName: "rectangle.stack", accessibilityDescription: nil)
        let hotkeyHint = prefs.hotKey.display
        open.attributedTitle = attributedTitle(open.title, hint: hotkeyHint)
        menu.addItem(open)

        let stack = PasteStack.shared
        if stack.isActive {
            let stop = NSMenuItem(title: String(localized: "Stop Paste Stack"), action: #selector(toggleStack), keyEquivalent: "")
            stop.target = self
            stop.image = NSImage(systemSymbolName: "stop.circle", accessibilityDescription: nil)
            stop.attributedTitle = attributedTitle(stop.title, hint: String(localized: "\(stack.count) items") + "  " + prefs.stackToggleHotKey.display)
            menu.addItem(stop)
            let reverse = NSMenuItem(title: String(localized: "Reverse Order"), action: #selector(toggleStackOrder), keyEquivalent: "")
            reverse.target = self
            reverse.state = prefs.stackReverseOrder ? .on : .off
            reverse.indentationLevel = 1
            menu.addItem(reverse)
        } else {
            let start = NSMenuItem(title: String(localized: "Start Paste Stack"), action: #selector(toggleStack), keyEquivalent: "")
            start.target = self
            start.image = NSImage(systemSymbolName: "square.stack.3d.up", accessibilityDescription: nil)
            start.attributedTitle = attributedTitle(start.title, hint: prefs.stackToggleHotKey.display)
            menu.addItem(start)
        }

        let settings = NSMenuItem(title: String(localized: "Settings…"), action: #selector(openSettingsAction), keyEquivalent: ",")
        settings.target = self
        settings.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        menu.addItem(settings)

        menu.addItem(.separator())

        let pause = NSMenuItem(title: prefs.isPaused ? String(localized: "Resume Capture") : String(localized: "Pause Capture"),
                               action: #selector(togglePause), keyEquivalent: "")
        pause.target = self
        pause.image = NSImage(systemSymbolName: prefs.isPaused ? "play.circle" : "pause.circle",
                              accessibilityDescription: nil)
        menu.addItem(pause)

        let clear = NSMenuItem(title: String(localized: "Clear History…"), action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        clear.image = NSImage(systemSymbolName: "trash", accessibilityDescription: nil)
        clear.isEnabled = store.items.contains { !$0.isPinned }
        menu.addItem(clear)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: String(localized: "Quit Prism"), action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    private func attributedTitle(_ title: String, hint: String) -> NSAttributedString {
        let result = NSMutableAttributedString(string: title, attributes: [.font: NSFont.menuFont(ofSize: 0)])
        result.append(NSAttributedString(string: "   \(hint)", attributes: [
            .font: NSFont.menuFont(ofSize: 0),
            .foregroundColor: NSColor.secondaryLabelColor
        ]))
        return result
    }

    // MARK: - Actions

    @objc private func pasteRecent(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let item = store.items.first(where: { $0.id == id }) else { return }
        let front = NSWorkspace.shared.frontmostApplication
        // Holding ⌥ while choosing the item pastes it as plain text.
        let plain = NSEvent.modifierFlags.contains(.option) || prefs.alwaysPastePlainText
        PasteService.write(item, plainText: plain)
        store.touch(item)
        PasteService.pasteIntoFrontApp(previousApp: front)
    }

    @objc private func toggleStack() {
        PasteStack.shared.toggle()
    }

    @objc private func toggleStackOrder() {
        prefs.stackReverseOrder.toggle()
    }

    @objc private func openPanel() {
        // Wait for the menu to close before showing the popup.
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            panelController.show()
        }
    }

    @objc private func openSettingsAction() {
        openSettings(nil)
    }

    func openSettings(_ section: SettingsSection?) {
        settingsController.show(section)
    }

    @objc private func togglePause() {
        prefs.isPaused.toggle()
    }

    @objc private func clearHistory() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = String(localized: "Clear the history?")
        alert.informativeText = String(localized: "All items except pinned ones will be removed. This can’t be undone.")
        alert.alertStyle = .warning
        alert.addButton(withTitle: String(localized: "Clear"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn {
            store.clearHistory()
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

/// Menu bar menu header showing the capture status.
enum MenuHeaderView {
    static func make(paused: Bool, count: Int) -> NSView {
        let view = NSHostingView(rootView: MenuHeader(paused: paused, count: count))
        view.frame = NSRect(x: 0, y: 0, width: 280, height: 44)
        return view
    }

    private struct MenuHeader: View {
        let paused: Bool
        let count: Int
        private var locked: Bool { !DataStore.shared.isPersistent }

        var body: some View {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "Prism").font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 4) {
                        Circle().fill(paused || locked ? Color.orange : Color.green).frame(width: 6, height: 6)
                        Group {
                            if locked {
                                Text("History unavailable")
                            } else if paused { Text("Capture paused") } else { Text("Capturing · \(count) items") }
                        }
                        .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }
}
