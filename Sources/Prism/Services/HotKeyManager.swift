import Carbon.HIToolbox
import AppKit

/// Atajo global mediante `RegisterEventHotKey` (Carbon), sin dependencias externas.
final class HotKeyManager {
    static let shared = HotKeyManager()

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var action: (() -> Void)?
    private static let signature: OSType = 0x5052_534D // 'PRSM'

    private init() {}

    func register(_ preset: HotKeyPreset, action: @escaping () -> Void) {
        self.action = action
        installHandlerIfNeeded()
        unregister()
        let (keyCode, modifiers) = Self.carbonKeys(for: preset)
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        let status = RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &hotKeyRef)
        if status != noErr { NSLog("Prism: no se pudo registrar el atajo (\(status))") }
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

    private static func carbonKeys(for preset: HotKeyPreset) -> (UInt32, UInt32) {
        switch preset {
        case .cmdShiftV: (UInt32(kVK_ANSI_V), UInt32(cmdKey | shiftKey))
        case .optCmdV: (UInt32(kVK_ANSI_V), UInt32(cmdKey | optionKey))
        case .ctrlCmdV: (UInt32(kVK_ANSI_V), UInt32(cmdKey | controlKey))
        case .cmdShiftC: (UInt32(kVK_ANSI_C), UInt32(cmdKey | shiftKey))
        }
    }
}

/// Callback C de Carbon. Se ejecuta en el hilo principal.
private nonisolated func prismHotKeyHandler(_ next: EventHandlerCallRef?, _ event: EventRef?,
                                            _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    MainActor.assumeIsolated {
        HotKeyManager.shared.fire()
    }
    return noErr
}
