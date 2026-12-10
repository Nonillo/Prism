import AppKit
import ApplicationServices
import Observation

/// Single source of truth for the Accessibility permission (needed for auto-paste).
///
/// `AXIsProcessTrusted()` is re-checked at launch, whenever the app becomes active,
/// when the Settings window becomes key, and every second while polling is active.
/// Polling only runs while Settings is visible or after the user clicks "Grant access"
/// (or opens System Settings from Prism), and it stops as soon as access is granted, so the UI updates live
/// when the user flips the switch in System Settings.
@Observable
final class AccessibilityStatus {
    static let shared = AccessibilityStatus()

    /// Whether Prism can post ⌘V into other apps.
    #if PRISM_DEMO
    private(set) var isTrusted = true
    #else
    private(set) var isTrusted: Bool = AXIsProcessTrusted()
    #endif
    /// The user asked for access but we're still untrusted ~10 s later
    /// (typically a stale entry from an older signature in the Accessibility list).
    private(set) var showTroubleshooting = false

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var settingsVisible = false
    @ObservationIgnored private var requestedAt: Date?
    @ObservationIgnored private var watching = false
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    private init() {
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { AccessibilityStatus.shared.refresh() }
        })
    }

    /// Re-reads the permission and stops polling once it's granted.
    func refresh() {
        #if PRISM_DEMO
        let trusted = AXIsProcessTrusted() || DemoDirector.showsGrantedAccess
        #else
        let trusted = AXIsProcessTrusted()
        #endif
        if trusted != isTrusted { isTrusted = trusted }
        if trusted {
            requestedAt = nil
            watching = false
            if showTroubleshooting { showTroubleshooting = false }
        } else if let requestedAt, Date.now.timeIntervalSince(requestedAt) >= 10, !showTroubleshooting {
            showTroubleshooting = true
        }
        updatePolling()
    }

    /// Shows the system prompt (or adds Prism to the list) and starts watching for the change.
    func requestAccess() {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        if requestedAt == nil { requestedAt = .now }
        watching = true
        refresh()
    }

    func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        watching = true
        refresh()
    }

    /// Called by the Settings window when it is shown, becomes key, or closes.
    func setSettingsVisible(_ visible: Bool) {
        settingsVisible = visible
        refresh()
    }

    private func updatePolling() {
        let shouldPoll = !isTrusted && (settingsVisible || watching)
        if shouldPoll, timer == nil {
            let timer = Timer(timeInterval: 1, repeats: true) { _ in
                MainActor.assumeIsolated { AccessibilityStatus.shared.refresh() }
            }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else if !shouldPoll, let timer {
            timer.invalidate()
            self.timer = nil
        }
    }
}
