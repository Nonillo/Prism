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
        setupStatusItem()
        registerHotKey()
        ClipboardMonitor.shared.start()

        if !prefs.hasCompletedOnboarding {
            prefs.hasCompletedOnboarding = true
            settingsController.show(.general)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.save()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsController.show()
        return true
    }

    // MARK: - Atajo

    func registerHotKey() {
        HotKeyManager.shared.register(prefs.hotKey) { [weak self] in
            self?.panelController.toggle()
        }
        menu.update()
    }

    // MARK: - Menú principal (necesario para ⌘C/⌘V/⌘Z en campos de texto)

    private func setupMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Prism")
        let settings = NSMenuItem(title: "Ajustes…", action: #selector(openSettingsAction), keyEquivalent: ",")
        settings.target = self
        appMenu.addItem(settings)
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Ocultar Prism", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        appMenu.addItem(NSMenuItem(title: "Salir de Prism", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edición")
        editMenu.addItem(NSMenuItem(title: "Deshacer", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Rehacer", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redo)
        editMenu.addItem(.separator())
        editMenu.addItem(NSMenuItem(title: "Cortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Pegar", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "Seleccionar todo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = editMenu
        main.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Ventana")
        windowMenu.addItem(NSMenuItem(title: "Cerrar", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowMenu.addItem(NSMenuItem(title: "Minimizar", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        windowItem.submenu = windowMenu
        main.addItem(windowItem)

        NSApp.mainMenu = main
    }

    // MARK: - Barra de menús

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = StatusIcon.make(paused: prefs.isPaused)
        statusItem.button?.toolTip = "Prism"
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    func refreshStatusIcon() {
        statusItem.button?.image = StatusIcon.make(paused: prefs.isPaused)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem()
        header.view = MenuHeaderView.make(paused: prefs.isPaused, count: store.items.count)
        menu.addItem(header)
        menu.addItem(.separator())

        let recent = Array(store.items.prefix(10))
        if recent.isEmpty {
            let empty = NSMenuItem(title: "El historial está vacío", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            menu.addItem(NSMenuItem.sectionHeader(title: "Recientes"))
            for (index, item) in recent.enumerated() {
                let title = item.menuTitle.isEmpty ? item.kind.label : item.menuTitle
                let menuItem = NSMenuItem(title: title, action: #selector(pasteRecent(_:)),
                                          keyEquivalent: index < 9 ? "\(index + 1)" : (index == 9 ? "0" : ""))
                menuItem.keyEquivalentModifierMask = []
                menuItem.target = self
                menuItem.representedObject = item.id
                menuItem.image = StatusIcon.menuImage(for: item)
                if item.isPinned { menuItem.state = .on; menuItem.onStateImage = NSImage(systemSymbolName: "pin.fill", accessibilityDescription: "Fijado") }
                menuItem.toolTip = item.text.map { String($0.prefix(400)) }
                menu.addItem(menuItem)
            }
        }

        menu.addItem(.separator())

        let open = NSMenuItem(title: "Abrir Prism", action: #selector(openPanel), keyEquivalent: "")
        open.target = self
        open.image = NSImage(systemSymbolName: "rectangle.stack", accessibilityDescription: nil)
        let hotkeyHint = prefs.hotKey.display
        open.attributedTitle = attributedTitle("Abrir Prism", hint: hotkeyHint)
        menu.addItem(open)

        let settings = NSMenuItem(title: "Ajustes…", action: #selector(openSettingsAction), keyEquivalent: ",")
        settings.target = self
        settings.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        menu.addItem(settings)

        menu.addItem(.separator())

        let pause = NSMenuItem(title: prefs.isPaused ? "Reanudar captura" : "Pausar captura",
                               action: #selector(togglePause), keyEquivalent: "")
        pause.target = self
        pause.image = NSImage(systemSymbolName: prefs.isPaused ? "play.circle" : "pause.circle",
                              accessibilityDescription: nil)
        menu.addItem(pause)

        let clear = NSMenuItem(title: "Borrar historial…", action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        clear.image = NSImage(systemSymbolName: "trash", accessibilityDescription: nil)
        clear.isEnabled = store.items.contains { !$0.isPinned }
        menu.addItem(clear)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Salir de Prism", action: #selector(quit), keyEquivalent: "q")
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

    // MARK: - Acciones

    @objc private func pasteRecent(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let item = store.items.first(where: { $0.id == id }) else { return }
        let front = NSWorkspace.shared.frontmostApplication
        PasteService.write(item)
        store.touch(item)
        PasteService.pasteIntoFrontApp(previousApp: front)
    }

    @objc private func openPanel() {
        // Esperar a que el menú se cierre antes de mostrar el panel.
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
        alert.messageText = "¿Borrar el historial?"
        alert.informativeText = "Se eliminarán todos los elementos excepto los fijados. Esta acción no se puede deshacer."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Borrar")
        alert.addButton(withTitle: "Cancelar")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn {
            store.clearHistory()
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

/// Cabecera del menú de la barra con estado.
enum MenuHeaderView {
    static func make(paused: Bool, count: Int) -> NSView {
        let view = NSHostingView(rootView: MenuHeader(paused: paused, count: count))
        view.frame = NSRect(x: 0, y: 0, width: 280, height: 44)
        return view
    }

    private struct MenuHeader: View {
        let paused: Bool
        let count: Int

        var body: some View {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Prism").font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 4) {
                        Circle().fill(paused ? Color.orange : Color.green).frame(width: 6, height: 6)
                        Text(paused ? "Captura en pausa" : "Capturando · \(count) elementos")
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
