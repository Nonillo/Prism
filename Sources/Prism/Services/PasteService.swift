import AppKit
import ApplicationServices

/// Writes items to the pasteboard and simulates ⌘V in the previous app.
enum PasteService {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Writes `item` to the pasteboard. With `plainText`, text-like items are written as a
    /// plain string only (RTF/HTML formatting is dropped); images and files are unaffected.
    static func write(_ item: ClipItem, plainText: Bool = false) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if plainText, item.supportsPlainText {
            pb.setString(item.text ?? "", forType: .string)
            ClipboardMonitor.shared.ignoreCurrentChange()
            return
        }
        switch item.kind {
        case .file:
            pb.writeObjects(item.fileURLs as [NSURL])
        case .image:
            if let data = item.imageData ?? item.thumbnailData {
                let type = NSPasteboard.PasteboardType(item.imageUTType ?? NSPasteboard.PasteboardType.png.rawValue)
                pb.setData(data, forType: type)
            }
        case .richText:
            pb.declareTypes([.rtf, .string], owner: nil)
            if let rtf = item.rtfData { pb.setData(rtf, forType: .rtf) }
            pb.setString(item.text ?? "", forType: .string)
        case .link:
            pb.declareTypes([.string, .URL], owner: nil)
            pb.setString(item.text ?? "", forType: .string)
            pb.setString(item.text ?? "", forType: .URL)
        case .text, .color:
            pb.setString(item.text ?? "", forType: .string)
        }
        ClipboardMonitor.shared.ignoreCurrentChange()
    }

    static func write(text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        ClipboardMonitor.shared.ignoreCurrentChange()
    }

    /// Reactivates the previous app and simulates ⌘V if Accessibility access is granted.
    /// Returns `true` if it pasted automatically.
    @discardableResult
    static func pasteIntoFrontApp(previousApp: NSRunningApplication?) -> Bool {
        guard Preferences.shared.autoPaste, isTrusted else { return false }
        if let previousApp, previousApp != NSRunningApplication.current {
            previousApp.activate()
        }
        Task {
            try? await Task.sleep(for: .milliseconds(140))
            postCommandV()
        }
        return true
    }

    private static func postCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKey: CGKeyCode = 9
        let down = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true)
        down?.flags = .maskCommand
        let up = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}
