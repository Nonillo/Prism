import SwiftUI

struct GeneralSettingsView: View {
    @Bindable private var prefs = Preferences.shared
    private var accessibility = AccessibilityStatus.shared
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var loginError: String?
    @State private var showClearConfirm = false
    @State private var language = AppLanguage.current
    @State private var pendingLanguage: AppLanguage?

    private let limits = [50, 100, 200, 500, 1000]

    var body: some View {
        Form {
            Section {
                if accessibility.isTrusted {
                    autoPasteEnabledRow
                } else {
                    permissionCard
                }
            }

            Section {
                Picker("Items to keep", selection: $prefs.historyLimit) {
                    ForEach(limits, id: \.self) { Text(verbatim: "\($0)").tag($0) }
                }
                .onChange(of: prefs.historyLimit) { DataStore.shared.enforceLimit() }
                Toggle("Capture images", isOn: $prefs.captureImages)
                Toggle("Pause capture", isOn: $prefs.isPaused)
                LabeledContent("Saved items") {
                    HStack {
                        Text(verbatim: "\(DataStore.shared.items.count)").foregroundStyle(.secondary)
                        Button("Clear History…") { showClearConfirm = true }
                    }
                }
            } header: {
                Text("History")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if !DataStore.shared.isPersistent {
                        Label("History is unavailable: Prism couldn’t open its encrypted store or read its key from the Keychain. Saved history is untouched; new copies are kept only until Prism quits.",
                              systemImage: "lock.trianglebadge.exclamationmark")
                            .foregroundStyle(.orange)
                    }
                    Text("Pinned items are never removed automatically.")
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
            }

            Section("Popup") {
                LabeledContent("Global shortcut") {
                    HotKeyRecorder()
                }
                Toggle("Paste automatically into the active app", isOn: $prefs.autoPaste)
                Toggle("Always paste as plain text", isOn: $prefs.alwaysPastePlainText)
                Toggle("Show preview", isOn: $prefs.showPreview)
            }

            Section {
                LabeledContent("Start or stop") {
                    HotKeyRecorder(slot: .stackToggle, label: "Start or stop")
                }
                LabeledContent("Paste next item") {
                    HotKeyRecorder(slot: .stackPaste, label: "Paste next item")
                }
                Toggle("Reverse order (last copied first)", isOn: $prefs.stackReverseOrder)
                Picker("Stop after inactivity", selection: $prefs.stackIdleMinutes) {
                    ForEach(Preferences.stackIdleChoices, id: \.self) { minutes in
                        if minutes == 0 {
                            Text("Never").tag(minutes)
                        } else {
                            Text("\(minutes) min").tag(minutes)
                        }
                    }
                }
            } header: {
                Text("Paste Stack")
            } footer: {
                Text("Start the stack, copy several things, then paste them one by one with the “Paste next item” shortcut. Your clipboard is put back after each paste, so ⌘C and ⌘V keep working as usual. The stack is kept in memory only.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Toggle("Detect sensitive data", isOn: $prefs.detectSensitiveData)
                Picker("Delete sensitive items after", selection: $prefs.sensitiveExpiryMinutes) {
                    ForEach(Preferences.sensitiveExpiryChoices, id: \.self) { minutes in
                        if minutes == 0 {
                            Text("Never").tag(minutes)
                        } else {
                            Text("\(minutes) min").tag(minutes)
                        }
                    }
                }
                .disabled(!prefs.detectSensitiveData)
                .onChange(of: prefs.sensitiveExpiryMinutes) { DataStore.shared.purgeExpiredSensitiveItems() }
            } header: {
                Text("Privacy")
            } footer: {
                Text("Tokens, keys, passwords and card numbers are masked and deleted automatically unless pinned. History is encrypted on disk with a key stored in your Keychain.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("System") {
                Picker("Language", selection: Binding(
                    get: { language },
                    set: { newValue in if newValue != language { pendingLanguage = newValue } }
                )) {
                    ForEach(AppLanguage.allCases) { option in
                        option.title.tag(option)
                    }
                }
                Toggle("Open Prism at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        guard newValue != LaunchAtLogin.isEnabled else { return }
                        loginError = LaunchAtLogin.set(newValue)
                        launchAtLogin = LaunchAtLogin.isEnabled
                    }
                if let loginError {
                    Label(loginError, systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange)
                } else if LaunchAtLogin.requiresApproval {
                    Label("Approve Prism in System Settings › General › Login Items.",
                          systemImage: "info.circle")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Clear the history?", isPresented: $showClearConfirm) {
            Button("Clear History", role: .destructive) { DataStore.shared.clearHistory() }
        } message: {
            Text("All items except pinned ones will be removed.")
        }
        .alert("Prism will restart to apply the language",
               isPresented: Binding(get: { pendingLanguage != nil }, set: { if !$0 { pendingLanguage = nil } })) {
            Button("Restart Now") {
                guard let pendingLanguage else { return }
                language = pendingLanguage
                self.pendingLanguage = nil
                AppLanguage.apply(pendingLanguage)
            }
            Button("Cancel", role: .cancel) { pendingLanguage = nil }
        }
    }

    /// Calm single-line status shown once auto-paste works.
    private var autoPasteEnabledRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text("Auto-paste enabled")
            Spacer()
            Button("Open Accessibility Settings") { accessibility.openSystemSettings() }
                .buttonStyle(.link)
                .font(.system(size: 12))
        }
    }

    /// Shown while Prism lacks Accessibility access.
    private var permissionCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "command")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(.primary.opacity(0.06)))
            VStack(alignment: .leading, spacing: 6) {
                Text("Enable auto-paste")
                    .font(.system(size: 14, weight: .semibold))
                Text("Allow Prism in Accessibility so it can paste into the app you were using. Until then, items are copied and you paste them yourself.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Grant Access") { accessibility.requestAccess() }
                        .buttonStyle(.glassProminent)
                    Button("Open Settings") { accessibility.openSystemSettings() }
                        .buttonStyle(.glass)
                        .tint(nil)
                }
                .padding(.top, 2)
                if accessibility.showTroubleshooting {
                    Text("Already enabled? Remove Prism from the list with − and add it again.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .animation(.easeInOut(duration: 0.2), value: accessibility.showTroubleshooting)
    }
}
