import AppKit
import SwiftUI

/// A small, non-interactive glass capsule shown near the pointer for a moment.
final class HUDController {
    static let shared = HUDController()

    private let panel = PrismPanel(size: NSSize(width: 260, height: 40), interactive: false)
    private var hideTask: Task<Void, Never>?
    private var escMonitors: [Any] = []
    /// Called when Esc is pressed while the HUD is visible.
    var onEscape: (() -> Void)?

    var isVisible: Bool { panel.isVisible }

    private init() {
        panel.level = .statusBar
    }

    func show(_ message: String, symbol: String, duration: Duration = .milliseconds(1600)) {
        hideTask?.cancel()
        let hosting = NSHostingView(rootView: HUDView(message: message, symbol: symbol))
        var size = hosting.fittingSize
        size.width = max(size.width, 60)
        size.height = max(size.height, 30)
        hosting.frame = NSRect(origin: .zero, size: size)
        panel.contentView = hosting

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var origin = NSPoint(x: mouse.x + 14, y: mouse.y - size.height - 14)
        origin.x = min(max(origin.x, visible.minX + 6), visible.maxX - size.width - 6)
        origin.y = min(max(origin.y, visible.minY + 6), visible.maxY - size.height - 6)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)

        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.12
                panel.animator().alphaValue = 1
            }
        }
        installEscMonitors()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }

    func hide() {
        hideTask?.cancel()
        removeEscMonitors()
        guard panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            panel.animator().alphaValue = 0
        } completionHandler: { [panel] in
            MainActor.assumeIsolated { panel.orderOut(nil) }
        }
    }

    /// Esc while the HUD is up stops the stack. The global monitor is passive (it never
    /// swallows Esc from the front app) and, like any global key monitor, only receives events
    /// when Prism has Accessibility access.
    private func installEscMonitors() {
        guard escMonitors.isEmpty, onEscape != nil else { return }
        let handler: (NSEvent) -> Void = { [weak self] event in
            guard event.keyCode == 53 else { return }
            MainActor.assumeIsolated { self?.onEscape?() }
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: handler) {
            escMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { handler($0); return $0 }) {
            escMonitors.append(local)
        }
    }

    private func removeEscMonitors() {
        escMonitors.forEach(NSEvent.removeMonitor)
        escMonitors.removeAll()
    }
}

private struct HUDView: View {
    let message: String
    let symbol: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Preferences.shared.accent.gradient)
            Text(verbatim: message)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(maxWidth: 320)
        .glassEffect(.regular, in: Capsule())
        .padding(2)
    }
}
