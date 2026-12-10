import AppKit
import Observation

/// Collect several copies, then paste them one after another with a separate shortcut.
///
/// Off by default and memory-only. While active, every capture that reaches history is also
/// appended here; ⌃⌘V (by default) pastes the next one and puts the user's clipboard back,
/// so normal ⌘C/⌘V keep working exactly as before.
@Observable
final class PasteStack {
    static let shared = PasteStack()

    private(set) var isActive = false
    private(set) var queue = StackQueue()

    @ObservationIgnored private let paster = StackPaster()
    @ObservationIgnored private var lastActivity = Date.now
    @ObservationIgnored private var idleTimer: Timer?
    @ObservationIgnored private var hud: HUDController { .shared }

    private var prefs: Preferences { .shared }

    /// Items in pasting order.
    var items: [StackItem] { queue.ordered(reverse: prefs.stackReverseOrder) }
    var count: Int { queue.count }

    private init() {}

    // MARK: Lifecycle

    func toggle() { isActive ? stop() : start() }

    func start() {
        guard !isActive else { return }
        queue.removeAll()
        isActive = true
        touch()
        AppDelegate.shared?.stackDidChangeState()
        let paste = prefs.stackPasteHotKey.display
        hud.onEscape = { [weak self] in self?.stop() }
        hud.show(String(localized: "Paste Stack on: copy items, then press \(paste) to paste them in order"),
                 symbol: "square.stack.3d.up", duration: .milliseconds(2600))
        let timer = Timer(timeInterval: 15, repeats: true) { _ in
            MainActor.assumeIsolated { PasteStack.shared.checkIdle() }
        }
        RunLoop.main.add(timer, forMode: .common)
        idleTimer = timer
    }

    enum StopReason { case user, finished, idle }

    func stop(_ reason: StopReason = .user) {
        guard isActive else { return }
        isActive = false
        queue.removeAll()
        idleTimer?.invalidate()
        idleTimer = nil
        hud.onEscape = nil
        // Never keep the user's clipboard contents around once the stack is off. When the
        // stack just ran out (.finished), the restore for that last paste is still due in
        // ~0.5 s and drops the snapshot itself.
        if reason != .finished { paster.discard() }
        AppDelegate.shared?.stackDidChangeState()
        switch reason {
        case .user: hud.show(String(localized: "Paste Stack stopped"), symbol: "stop.circle")
        case .finished: hud.show(String(localized: "Last item pasted · Paste Stack finished"), symbol: "checkmark.circle")
        case .idle: hud.show(String(localized: "Paste Stack stopped after inactivity"), symbol: "clock")
        }
    }

    // MARK: Collecting

    /// Called by the clipboard monitor for every capture that passed the exclusion rules.
    func collect(_ clip: CapturedClip) {
        guard isActive else { return }
        queue.append(StackItem(clip))
        touch()
        AppDelegate.shared?.stackDidChangeCount()
    }

    func remove(_ id: UUID) {
        queue.remove(id: id)
        touch()
        AppDelegate.shared?.stackDidChangeCount()
    }

    // MARK: Pasting

    /// ⌃⌘V: pastes the next item (or copies it when Prism can't simulate ⌘V).
    func pasteNext() {
        guard isActive else { return }
        guard let item = queue.popNext(reverse: prefs.stackReverseOrder) else {
            hud.show(String(localized: "Paste Stack is empty. Copy something first."), symbol: "tray")
            return
        }
        paste(item)
    }

    /// Pastes a specific item (chosen in the popup) and removes it from the stack.
    func paste(id: UUID) {
        guard let item = queue.remove(id: id) else { return }
        paste(item)
    }

    private func paste(_ item: StackItem) {
        touch()
        let simulate = prefs.autoPaste && PasteService.isTrusted
        paster.paste(item, simulatePaste: simulate, plainText: prefs.alwaysPastePlainText)
        AppDelegate.shared?.stackDidChangeCount()
        let left = queue.count
        if left == 0 {
            if !simulate {
                hud.show(String(localized: "Last item copied, press ⌘V · Paste Stack finished"), symbol: "doc.on.clipboard")
                stopQuietly()
            } else {
                stop(.finished)
            }
        } else if simulate {
            hud.show(String(localized: "\(left) left"), symbol: "square.stack.3d.up")
        } else {
            hud.show(String(localized: "Next item copied, press ⌘V · \(left) left"), symbol: "doc.on.clipboard")
        }
    }

    private func stopQuietly() {
        paster.discard()
        isActive = false
        queue.removeAll()
        idleTimer?.invalidate()
        idleTimer = nil
        hud.onEscape = nil
        AppDelegate.shared?.stackDidChangeState()
    }

    #if PRISM_DEMO
    /// Demo only: shows the stack without the pasteboard or global shortcuts being involved.
    func demoActivate() {
        isActive = true
        queue.removeAll()
    }

    func demoPopNext() -> StackItem? {
        queue.popNext(reverse: prefs.stackReverseOrder)
    }
    #endif

    // MARK: Inactivity

    private func touch() { lastActivity = .now }

    private func checkIdle() {
        let minutes = prefs.stackIdleMinutes
        guard isActive, minutes > 0, Date.now.timeIntervalSince(lastActivity) > Double(minutes) * 60 else { return }
        stop(.idle)
    }
}

extension StackItem {
    init(_ clip: CapturedClip) {
        self.init(kind: clip.kind, text: clip.text, rtfData: clip.rtfData, imageData: clip.imageData,
                  imageUTType: clip.imageUTType, filePaths: clip.filePaths, isSensitive: clip.isSensitive)
    }
}
