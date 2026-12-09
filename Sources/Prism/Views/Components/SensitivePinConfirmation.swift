import AppKit

/// Confirmation shown before pinning an item that contains a secret
/// (pinned items are never deleted automatically).
enum SensitivePinConfirmation {
    static func confirm() -> Bool {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = String(localized: "Pin sensitive item?")
        alert.informativeText = String(localized: "This item looks like a password, key or token. Pinned items are kept until you delete them, instead of being removed automatically.")
        alert.alertStyle = .warning
        alert.addButton(withTitle: String(localized: "Pin"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        return alert.runModal() == .alertFirstButtonReturn
    }
}
