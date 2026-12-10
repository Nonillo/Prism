import AppKit

/// A copied item held by the paste stack. A value copy of the capture, so it survives
/// history changes (deletion, limits, sensitive auto-delete) and is never persisted.
struct StackItem: Identifiable, Equatable {
    let id = UUID()
    var kind: ClipKind
    var text: String?
    var rtfData: Data?
    var imageData: Data?
    var imageUTType: String?
    var filePaths: [String] = []
    var isSensitive = false

    /// One-line label for the popup and menu (masked when sensitive).
    var displayText: String {
        switch kind {
        case .image: return String(localized: "Image")
        case .file:
            let names = filePaths.map { ($0 as NSString).lastPathComponent }
            return names.joined(separator: ", ")
        default:
            let raw = (text ?? "").split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            let line = raw.trimmingCharacters(in: .whitespaces)
            return isSensitive ? SensitiveDataDetector.masked(line) : line
        }
    }

    /// Writes the item to `pasteboard` (cleared first). With `plainText`, text-like items lose
    /// their formatting.
    func write(to pasteboard: NSPasteboard, plainText: Bool = false) {
        pasteboard.clearContents()
        switch kind {
        case .file:
            pasteboard.writeObjects(filePaths.map { URL(fileURLWithPath: $0) as NSURL })
        case .image:
            if let imageData {
                pasteboard.setData(imageData, forType: NSPasteboard.PasteboardType(imageUTType ?? NSPasteboard.PasteboardType.png.rawValue))
            }
        case .richText where !plainText:
            pasteboard.declareTypes([.rtf, .string], owner: nil)
            if let rtfData { pasteboard.setData(rtfData, forType: .rtf) }
            pasteboard.setString(text ?? "", forType: .string)
        case .link where !plainText:
            pasteboard.declareTypes([.string, .URL], owner: nil)
            pasteboard.setString(text ?? "", forType: .string)
            pasteboard.setString(text ?? "", forType: .URL)
        default:
            pasteboard.setString(text ?? "", forType: .string)
        }
    }
}

/// Ordered stack contents. First copied first by default; `reverse` pastes the newest first.
struct StackQueue: Equatable {
    private(set) var items: [StackItem] = []

    var count: Int { items.count }
    var isEmpty: Bool { items.isEmpty }

    mutating func append(_ item: StackItem) { items.append(item) }

    /// Items in the order they'll be pasted.
    func ordered(reverse: Bool) -> [StackItem] { reverse ? items.reversed() : items }

    func peek(reverse: Bool) -> StackItem? { reverse ? items.last : items.first }

    mutating func popNext(reverse: Bool) -> StackItem? {
        guard !items.isEmpty else { return nil }
        return reverse ? items.removeLast() : items.removeFirst()
    }

    @discardableResult
    mutating func remove(id: UUID) -> StackItem? {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return nil }
        return items.remove(at: index)
    }

    mutating func removeAll() { items.removeAll() }
}

/// Every item and every type on a pasteboard, so it can be put back exactly (including
/// concealed/transient markers).
struct PasteboardSnapshot {
    let items: [[(type: NSPasteboard.PasteboardType, data: Data)]]

    init(_ pasteboard: NSPasteboard) {
        items = (pasteboard.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in item.data(forType: type).map { (type: type, data: $0) } }
        }
    }

    var isEmpty: Bool { items.allSatisfy(\.isEmpty) }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let objects = items.filter { !$0.isEmpty }.map { pairs -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for pair in pairs { item.setData(pair.data, forType: pair.type) }
            return item
        }
        if !objects.isEmpty { pasteboard.writeObjects(objects) }
    }
}

/// Pastes stack items without disturbing the user's clipboard: saves the pasteboard, writes
/// the item, simulates ⌘V and puts the saved contents back afterwards. ⌘C/⌘V themselves are
/// never intercepted.
///
/// - Rapid presses reuse the first snapshot, so the restore always brings back what the user
///   copied, not a previous stack item.
/// - The restore only happens if the pasteboard still holds our write; if the user copied
///   something meanwhile, their copy wins.
/// - Concealed/transient/auto-generated content (passwords, one-time codes) and copies from
///   excluded apps are never snapshotted: after the paste the pasteboard is cleared instead,
///   so a password manager's auto-clear can't be undone by a restore.
/// - A snapshot lives only until its restore (≈0.5 s), is dropped when the stack stops and
///   is never restored once older than `maxSnapshotAge`.
final class StackPaster {
    /// What to do with the pasteboard after the simulated ⌘V.
    enum Pending {
        case restore(PasteboardSnapshot)
        /// The previous contents were private: leave the pasteboard empty.
        case clear
    }

    let pasteboard: NSPasteboard
    /// Simulates ⌘V in the frontmost app.
    var postPaste: () async -> Void
    /// Called after each of our own writes so the clipboard monitor doesn't capture them.
    var onOwnWrite: () -> Void
    /// Whether the current pasteboard contents come from an excluded app.
    var isFromExcludedApp: () -> Bool
    var now: () -> Date
    var restoreDelay: Duration
    var maxSnapshotAge: TimeInterval = 5

    private(set) var pending: Pending?
    private var pendingSince: Date?
    private var ownChangeCount: Int?
    private(set) var pendingRestore: Task<Void, Never>?

    init(pasteboard: NSPasteboard = .general,
         restoreDelay: Duration = .milliseconds(450),
         onOwnWrite: @escaping () -> Void = { ClipboardMonitor.shared.ignoreCurrentChange() },
         isFromExcludedApp: @escaping () -> Bool = { ClipboardMonitor.shared.currentChangeIsFromExcludedApp() },
         now: @escaping () -> Date = { Date() },
         postPaste: @escaping () async -> Void = { await StackPaster.postCommandV() }) {
        self.pasteboard = pasteboard
        self.restoreDelay = restoreDelay
        self.onOwnWrite = onOwnWrite
        self.isFromExcludedApp = isFromExcludedApp
        self.now = now
        self.postPaste = postPaste
    }

    /// True when the pasteboard carries concealed/transient/auto-generated markers.
    static func hasPrivacyMarkers(_ pasteboard: NSPasteboard) -> Bool {
        let markers = ClipboardMonitor.privacyMarkers
        if let types = pasteboard.types, types.contains(where: markers.contains) { return true }
        return pasteboard.pasteboardItems?.contains { $0.types.contains(where: markers.contains) } ?? false
    }

    /// Writes `item`. With `simulatePaste`, sends ⌘V and then restores the previous contents
    /// (or clears them if they were private); without it (no Accessibility), the item simply
    /// stays on the clipboard and nothing is saved.
    func paste(_ item: StackItem, simulatePaste: Bool, plainText: Bool = false) {
        pendingRestore?.cancel()
        pendingRestore = nil
        // Keep the original state while our own previous write is still on the pasteboard.
        if pending == nil || pasteboard.changeCount != ownChangeCount {
            if !simulatePaste {
                pending = nil
            } else if Self.hasPrivacyMarkers(pasteboard) || isFromExcludedApp() {
                pending = .clear
            } else {
                pending = .restore(PasteboardSnapshot(pasteboard))
            }
            pendingSince = now()
        }
        item.write(to: pasteboard, plainText: plainText)
        ownChangeCount = pasteboard.changeCount
        onOwnWrite()

        guard simulatePaste else {
            discard()
            return
        }
        pendingRestore = Task { [weak self] in
            guard let self else { return }
            await self.postPaste()
            try? await Task.sleep(for: self.restoreDelay)
            guard !Task.isCancelled else { return }
            self.restoreNow()
        }
    }

    /// Puts the saved contents back (or clears private ones) if the pasteboard still holds
    /// our write and the snapshot is fresh. The snapshot is dropped either way.
    func restoreNow() {
        let action = pending
        let fresh = pendingSince.map { now().timeIntervalSince($0) <= maxSnapshotAge } ?? false
        let untouched = pasteboard.changeCount == ownChangeCount
        pending = nil
        pendingSince = nil
        ownChangeCount = nil
        pendingRestore = nil
        guard let action, untouched, fresh else { return }
        switch action {
        case .restore(let snapshot): snapshot.restore(to: pasteboard)
        case .clear: pasteboard.clearContents()
        }
        onOwnWrite()
    }

    /// Forgets any saved clipboard contents and cancels a pending restore (stack stopped).
    func discard() {
        pendingRestore?.cancel()
        pendingRestore = nil
        pending = nil
        pendingSince = nil
        ownChangeCount = nil
    }

    /// Waits (up to ~1 s) for ⌃/⌥/⇧ from the stack shortcut to be released, then posts a
    /// plain ⌘V so the target app doesn't see extra modifiers.
    static func postCommandV() async {
        let others: CGEventFlags = [.maskControl, .maskAlternate, .maskShift]
        for _ in 0..<50 {
            if CGEventSource.flagsState(.combinedSessionState).intersection(others).isEmpty { break }
            try? await Task.sleep(for: .milliseconds(20))
        }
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
