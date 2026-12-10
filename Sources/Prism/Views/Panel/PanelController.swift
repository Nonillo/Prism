import AppKit
import SwiftUI

/// Non-activating floating panel (like a context menu).
final class PrismPanel: NSPanel {
    init(size: NSSize, interactive: Bool = true) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        animationBehavior = .none
        isReleasedWhenClosed = false
        ignoresMouseEvents = !interactive
        canBecomeKeyValue = interactive
    }

    private var canBecomeKeyValue = true
    override var canBecomeKey: Bool { canBecomeKeyValue }
    override var canBecomeMain: Bool { false }
}

final class PanelController {
    static let width: CGFloat = 312

    private let panel = PrismPanel(size: NSSize(width: PanelController.width, height: 300))
    let viewModel = PanelViewModel()
    private let preview = PreviewBubbleController()
    private var keyMonitor: Any?
    private var resignObserver: NSObjectProtocol?
    private var previousApp: NSRunningApplication?
    private var previewTask: Task<Void, Never>?

    var isVisible: Bool { panel.isVisible }

    init() {
        viewModel.controller = self
        let hosting = NSHostingView(rootView: PanelView(model: viewModel))
        hosting.sizingOptions = []
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide() }
        }
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        let front = NSWorkspace.shared.frontmostApplication
        previousApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? previousApp : front
        viewModel.prepareForOpen()
        positionAtMouse()
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 1
        }
        installKeyMonitor()
    }

    func hide() {
        previewTask?.cancel()
        preview.hide()
        guard panel.isVisible else { return }
        removeKeyMonitor()
        panel.orderOut(nil)
    }

    // MARK: - Position and size

    private func visibleFrame(for point: NSPoint) -> NSRect {
        let screen = NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? NSScreen.main
        return screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }

    /// Puts the top-left corner at the cursor, inside the visible screen area.
    private func positionAtMouse() {
        let mouse = NSEvent.mouseLocation
        let height = PanelViewModel.preferredHeight(for: viewModel.rows)
        var frame = NSRect(x: mouse.x + 2, y: mouse.y - height - 2, width: Self.width, height: height)
        let visible = visibleFrame(for: mouse)
        if frame.maxX > visible.maxX { frame.origin.x = mouse.x - Self.width - 2 }
        if frame.minY < visible.minY { frame.origin.y = min(mouse.y + 2, visible.maxY - height) }
        frame = clamp(frame, to: visible)
        panel.setFrame(frame, display: true)
    }

    private func clamp(_ rect: NSRect, to visible: NSRect) -> NSRect {
        var frame = rect
        frame.origin.x = min(max(frame.minX, visible.minX + 4), visible.maxX - frame.width - 4)
        frame.origin.y = min(max(frame.minY, visible.minY + 4), visible.maxY - frame.height - 4)
        return frame
    }

    /// Adjusts the height while keeping the top edge fixed.
    func updateHeight(_ height: CGFloat) {
        guard panel.isVisible, abs(panel.frame.height - height) > 0.5 else { return }
        var frame = panel.frame
        let top = frame.maxY
        frame.size.height = height
        frame.origin.y = top - height
        frame = clamp(frame, to: visibleFrame(for: NSPoint(x: frame.midX, y: top)))
        panel.setFrame(frame, display: true, animate: false)
        selectedFrameChanged()
    }

    // MARK: - Floating preview

    func selectionChanged() {
        previewTask?.cancel()
        guard panel.isVisible else { return }
        if preview.isVisible {
            // Already visible: update almost instantly so navigation feels fluid.
            previewTask = Task {
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
                showPreview()
            }
        } else {
            previewTask = Task {
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                showPreview()
            }
        }
    }

    func hidePreview() {
        previewTask?.cancel()
        preview.hide()
    }

    func selectedFrameChanged() {
        if preview.isVisible { showPreview() }
    }

    private func showPreview() {
        guard panel.isVisible, let entry = viewModel.selectedEntry else { preview.hide(); return }
        let rowFrame = viewModel.selectedRowFrame
        // Convert from window coordinates (top-left) to screen coordinates.
        let rowTop = panel.frame.maxY - rowFrame.minY
        preview.show(entry: entry, besides: panel.frame, rowTop: rowTop,
                     visible: visibleFrame(for: NSPoint(x: panel.frame.midX, y: panel.frame.midY)))
    }

    // MARK: - Pasting

    /// Pastes `entry`; with `plainText` (⌥↩ / ⌥-click, or the "Always paste as plain text"
    /// setting) formatting is dropped.
    func paste(_ entry: PanelEntry, plainText: Bool = false) {
        switch entry {
        case .clip(let item):
            PasteService.write(item, plainText: plainText || Preferences.shared.alwaysPastePlainText)
            DataStore.shared.touch(item)
        case .snippet(let snippet):
            PasteService.write(text: snippet.content)
        }
        let target = previousApp
        hide()
        PasteService.pasteIntoFrontApp(previousApp: target)
    }

    /// Pastes an item waiting in the paste stack (out of order) and removes it from the stack.
    func pasteStackItem(_ item: StackItem) {
        let target = previousApp
        hide()
        if let target, target != NSRunningApplication.current { target.activate() }
        PasteStack.shared.paste(id: item.id)
    }

    /// Runs a quick action. Text results are pasted (respecting auto-paste) or, with
    /// `copyOnly` (⌥), copied. Informational results are returned for the menu to show.
    /// The history item itself is never modified.
    func perform(_ action: QuickAction, on subject: ActionSubject, copyOnly: Bool) -> String? {
        guard let result = action.run(subject) else {
            HUDController.shared.show(String(localized: "This action doesn’t apply to this item"), symbol: "exclamationmark.circle")
            return nil
        }
        switch result {
        case .info(let text):
            return text
        case .text(let text):
            PasteService.write(text: text)
            let target = previousApp
            hide()
            if copyOnly || !PasteService.pasteIntoFrontApp(previousApp: target) {
                HUDController.shared.show(String(localized: "Copied"), symbol: "doc.on.clipboard")
            }
        case .copy(let text):
            PasteService.write(text: text)
            hide()
            HUDController.shared.show(String(localized: "Copied"), symbol: "doc.on.clipboard")
        case .open(let url):
            hide()
            NSWorkspace.shared.open(url)
        case .reveal(let urls):
            hide()
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
        return nil
    }

    /// Runs an action chosen from the right-click "Actions" submenu (⌥ copies).
    func performFromMenu(_ action: QuickAction, on entry: PanelEntry) {
        let copyOnly = NSEvent.modifierFlags.contains(.option)
        if let info = perform(action, on: PanelViewModel.subject(for: entry), copyOnly: copyOnly) {
            HUDController.shared.show(info, symbol: "number", duration: .milliseconds(2600))
        }
    }

    /// Pins/unpins; pinning a sensitive item asks first (the popup closes for the alert).
    func togglePin(_ item: ClipItem) {
        if item.isSensitive && !item.isPinned {
            hide()
            guard SensitivePinConfirmation.confirm() else { return }
        }
        DataStore.shared.togglePin(item)
    }

    // MARK: - Keyboard

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let self, self.panel.isKeyWindow else { return false }
                return self.handle(keyCode: keyCode, flags: flags, chars: chars)
            }
            return handled ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    private func handle(keyCode: UInt16, flags: NSEvent.ModifierFlags, chars: String) -> Bool {
        let command = flags.contains(.command)

        if viewModel.actionMenu != nil {
            switch keyCode {
            case 53: viewModel.closeActions(); return true                       // esc
            case 125: viewModel.moveActionSelection(1); return true              // ↓
            case 126: viewModel.moveActionSelection(-1); return true             // ↑
            case 36, 76: viewModel.runSelectedAction(copyOnly: flags.contains(.option)); return true
            default:
                if command && chars == "k" { viewModel.closeActions(); return true }
                if command && chars == "w" { hide(); return true }
                return false // typing goes to the action filter field
            }
        }

        switch keyCode {
        case 53: // esc
            if !viewModel.query.isEmpty { viewModel.query = "" } else { hide() }
            return true
        case 125: viewModel.moveSelection(1); return true    // ↓
        case 126: viewModel.moveSelection(-1); return true   // ↑
        case 36, 76: viewModel.activateSelected(plainText: flags.contains(.option)); return true // ↩ / ⌥↩
        case 48: viewModel.jumpToNextSection(); return true  // ⇥
        case 51 where command: viewModel.deleteSelected(); return true // ⌘⌫
        case 123 where command: viewModel.cycleFilter(-1); return true // ⌘←
        case 124 where command: viewModel.cycleFilter(1); return true  // ⌘→
        case 124: return viewModel.expandSelected()   // → (otherwise moves the search field cursor)
        case 123: return viewModel.collapseSelected() // ←
        default: break
        }

        guard command else { return false }
        if let digit = Int(chars), (0...9).contains(digit) {
            viewModel.paste(shortcut: digit)
            return true
        }
        switch chars {
        case "p": viewModel.togglePinSelected(); return true
        case "k": viewModel.toggleActions(); return true
        case ",":
            hide()
            AppDelegate.shared?.openSettings(.general)
            return true
        case "w": hide(); return true
        default: return false
        }
    }
}
