import SwiftUI
import AppKit
import Carbon.HIToolbox

/// Click, then press a key combination. Esc cancels, ⌫ resets to the slot's default.
struct HotKeyRecorder: View {
    let slot: HotKeySlot
    let label: LocalizedStringKey
    @State private var model: HotKeyRecorderModel
    private var prefs: Preferences { .shared }

    init(slot: HotKeySlot = .popup, label: LocalizedStringKey = "Global shortcut") {
        self.slot = slot
        self.label = label
        _model = State(initialValue: HotKeyRecorderModel(slot: slot))
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Button {
                model.isRecording ? model.cancel() : model.start()
            } label: {
                HStack(spacing: 3) {
                    if model.isRecording {
                        if model.liveModifiers == 0 {
                            Text("Type shortcut…")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(HotKey.modifierSymbols(model.liveModifiers), id: \.self) { KeyCap(text: $0) }
                        }
                    } else {
                        ForEach(prefs.hotKey(for: slot).keys, id: \.self) { KeyCap(text: $0) }
                    }
                }
                .frame(minWidth: 110, minHeight: 22)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(.primary.opacity(model.isRecording ? 0.02 : 0.05)))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(model.isRecording ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.12)),
                                  lineWidth: model.isRecording ? 1.5 : 0.5))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Text("Click to record a new shortcut"))
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text(verbatim: prefs.hotKey(for: slot).display))

            if model.isRecording {
                Text("Esc to cancel · ⌫ to reset to \(slot.defaultHotKey.display)")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            if let message = model.message {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.trailing)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: model.isRecording)
        .onDisappear { model.cancel() }
        #if PRISM_DEMO
        .onAppear { if slot == .popup, DemoDirector.shared.recordShortcut { model.start() } }
        #endif
    }
}

@Observable
final class HotKeyRecorderModel {
    let slot: HotKeySlot
    private(set) var isRecording = false
    private(set) var liveModifiers: UInt32 = 0
    private(set) var message: String?

    @ObservationIgnored private var monitor: Any?

    init(slot: HotKeySlot) {
        self.slot = slot
    }

    func start() {
        guard !isRecording else { return }
        message = nil
        liveModifiers = 0
        isRecording = true
        // The current shortcut must not fire (or be swallowed by Carbon) while recording.
        AppDelegate.shared?.suspendHotKeys()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            let isKeyDown = event.type == .keyDown
            let keyCode = event.keyCode
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let self, self.isRecording else { return false }
                return self.handle(isKeyDown: isKeyDown, keyCode: keyCode, flags: flags)
            }
            return handled ? nil : event
        }
    }


    func cancel() {
        guard isRecording else { return }
        finish()
        AppDelegate.shared?.registerHotKeys()
    }

    private func finish() {
        isRecording = false
        liveModifiers = 0
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func handle(isKeyDown: Bool, keyCode: UInt16, flags: NSEvent.ModifierFlags) -> Bool {
        let candidate = HotKey(keyCode: keyCode, flags: flags)
        guard isKeyDown else {
            liveModifiers = candidate.carbonModifiers
            return false
        }
        let noModifiers = candidate.carbonModifiers == 0
        if noModifiers && Int(keyCode) == kVK_Escape {
            cancel()
            return true
        }
        if noModifiers && (Int(keyCode) == kVK_Delete || Int(keyCode) == kVK_ForwardDelete) {
            apply(slot.defaultHotKey)
            return true
        }
        guard candidate.isValid else {
            message = String(localized: "Use at least one of ⌘, ⌃ or ⌥.")
            return true
        }
        apply(candidate)
        return true
    }

    private func apply(_ hotKey: HotKey) {
        finish()
        let prefs = Preferences.shared
        if HotKeySlot.allCases.contains(where: { $0 != slot && prefs.hotKey(for: $0) == hotKey }) {
            AppDelegate.shared?.registerHotKeys()
            message = String(localized: "\(hotKey.display) is already used by another Prism shortcut.")
        } else if hotKey != slot.defaultHotKey, hotKey.isReservedBySystem {
            AppDelegate.shared?.registerHotKeys()
            message = String(localized: "\(hotKey.display) is already used by a macOS shortcut. Try a different one.")
        } else if AppDelegate.shared?.applyHotKey(hotKey, for: slot) == false {
            message = String(localized: "Prism couldn’t register \(hotKey.display). Try a different shortcut.")
        } else {
            message = nil
        }
    }
}
