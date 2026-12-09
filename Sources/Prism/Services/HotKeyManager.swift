import Carbon.HIToolbox
import AppKit

/// Global shortcut via `RegisterEventHotKey` (Carbon), no external dependencies.
final class HotKeyManager {
    static let shared = HotKeyManager()

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var action: (() -> Void)?
    private static let signature: OSType = 0x5052_534D // 'PRSM'

    private init() {}

    /// Registers `hotKey`, replacing the current one. Returns the Carbon status.
    /// Carbon accepts duplicates across apps; system shortcuts are checked separately
    /// (`HotKey.isReservedBySystem`).
    @discardableResult
    func register(_ hotKey: HotKey, action: @escaping () -> Void) -> OSStatus {
        self.action = action
        installHandlerIfNeeded()
        unregister()
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        let status = RegisterEventHotKey(hotKey.keyCode, hotKey.carbonModifiers, id,
                                         GetApplicationEventTarget(), 0, &hotKeyRef)
        if status != noErr {
            hotKeyRef = nil
            NSLog("Prism: could not register the hotkey \(hotKey.display) (\(status))")
        }
        return status
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
    }

    fileprivate func fire() { action?() }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), prismHotKeyHandler, 1, &spec, nil, &handlerRef)
    }
}

/// Carbon C callback. Runs on the main thread.
private nonisolated func prismHotKeyHandler(_ next: EventHandlerCallRef?, _ event: EventRef?,
                                            _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    MainActor.assumeIsolated {
        HotKeyManager.shared.fire()
    }
    return noErr
}
