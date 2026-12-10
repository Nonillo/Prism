import Carbon.HIToolbox
import AppKit

/// Prism's global shortcuts. Each slot has its own Carbon registration.
enum HotKeySlot: UInt32, CaseIterable, Sendable {
    /// Opens/closes the popup.
    case popup = 1
    /// Starts/stops the paste stack.
    case stackToggle = 2
    /// Pastes the next paste stack item (registered only while the stack is active).
    case stackPaste = 3

    var defaultHotKey: HotKey {
        switch self {
        case .popup: .default
        case .stackToggle: HotKey(keyCode: UInt32(kVK_ANSI_C), carbonModifiers: UInt32(controlKey | shiftKey))
        case .stackPaste: HotKey(keyCode: UInt32(kVK_ANSI_V), carbonModifiers: UInt32(controlKey | cmdKey))
        }
    }
}

/// Global shortcuts via `RegisterEventHotKey` (Carbon), no external dependencies.
final class HotKeyManager {
    static let shared = HotKeyManager()

    private var refs: [HotKeySlot: EventHotKeyRef] = [:]
    private var actions: [HotKeySlot: () -> Void] = [:]
    private var handlerRef: EventHandlerRef?
    private static let signature: OSType = 0x5052_534D // 'PRSM'

    private init() {}

    /// Registers `hotKey` for `slot`, replacing that slot's previous shortcut. Returns the
    /// Carbon status. Carbon accepts duplicates across apps; system shortcuts are checked
    /// separately (`HotKey.isReservedBySystem`).
    @discardableResult
    func register(_ hotKey: HotKey, for slot: HotKeySlot, action: @escaping () -> Void) -> OSStatus {
        installHandlerIfNeeded()
        unregister(slot)
        actions[slot] = action
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: slot.rawValue)
        let status = RegisterEventHotKey(hotKey.keyCode, hotKey.carbonModifiers, id,
                                         GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref {
            refs[slot] = ref
        } else {
            NSLog("Prism: could not register the hotkey \(hotKey.display) (\(status))")
        }
        return status
    }

    func unregister(_ slot: HotKeySlot) {
        if let ref = refs.removeValue(forKey: slot) { UnregisterEventHotKey(ref) }
    }

    func unregisterAll() {
        HotKeySlot.allCases.forEach(unregister)
    }

    func isRegistered(_ slot: HotKeySlot) -> Bool { refs[slot] != nil }

    fileprivate func fire(_ rawID: UInt32) {
        guard let slot = HotKeySlot(rawValue: rawID), refs[slot] != nil else { return }
        actions[slot]?()
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), prismHotKeyHandler, 1, &spec, nil, &handlerRef)
    }
}

/// Carbon C callback. Runs on the main thread.
private nonisolated func prismHotKeyHandler(_ next: EventHandlerCallRef?, _ event: EventRef?,
                                            _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                   nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
    guard status == noErr else { return status }
    let id = hotKeyID.id
    MainActor.assumeIsolated {
        HotKeyManager.shared.fire(id)
    }
    return noErr
}
