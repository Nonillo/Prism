import SwiftUI
import Combine

struct GeneralSettingsView: View {
    @Bindable private var prefs = Preferences.shared
    @State private var trusted = PasteService.isTrusted
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var loginError: String?
    @State private var showClearConfirm = false

    private let limits = [50, 100, 200, 500, 1000]
    private let timer = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                permissionCard
            }

            Section {
                Picker("Elementos a conservar", selection: $prefs.historyLimit) {
                    ForEach(limits, id: \.self) { Text("\($0)").tag($0) }
                }
                .onChange(of: prefs.historyLimit) { DataStore.shared.enforceLimit() }
                Toggle("Capturar imágenes", isOn: $prefs.captureImages)
                Toggle("Pausar captura", isOn: $prefs.isPaused)
                LabeledContent("Elementos guardados") {
                    HStack {
                        Text("\(DataStore.shared.items.count)").foregroundStyle(.secondary)
                        Button("Borrar historial…") { showClearConfirm = true }
                    }
                }
            } header: {
                Text("Historial")
            } footer: {
                Text("Los elementos fijados nunca se eliminan automáticamente.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Panel") {
                Picker("Atajo global", selection: $prefs.hotKey) {
                    ForEach(HotKeyPreset.allCases) { preset in
                        Text(preset.display).tag(preset)
                    }
                }
                .onChange(of: prefs.hotKey) { AppDelegate.shared?.registerHotKey() }
                LabeledContent("Abrir Prism") {
                    HStack(spacing: 3) {
                        ForEach(prefs.hotKey.keys, id: \.self) { KeyCap(text: $0) }
                    }
                }
                Toggle("Pegar automáticamente en la app activa", isOn: $prefs.autoPaste)
                Toggle("Mostrar vista previa", isOn: $prefs.showPreview)
            }

            Section("Sistema") {
                Toggle("Abrir Prism al iniciar sesión", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        guard newValue != LaunchAtLogin.isEnabled else { return }
                        loginError = LaunchAtLogin.set(newValue)
                        launchAtLogin = LaunchAtLogin.isEnabled
                    }
                if let loginError {
                    Label(loginError, systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange)
                } else if LaunchAtLogin.requiresApproval {
                    Label("Aprueba Prism en Ajustes del Sistema › General › Ítems de inicio.",
                          systemImage: "info.circle")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onReceive(timer) { _ in trusted = PasteService.isTrusted }
        .confirmationDialog("¿Borrar el historial?", isPresented: $showClearConfirm) {
            Button("Borrar historial", role: .destructive) { DataStore.shared.clearHistory() }
        } message: {
            Text("Se eliminarán todos los elementos excepto los fijados.")
        }
    }

    private var permissionCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: trusted ? "checkmark.shield.fill" : "hand.raised.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill((trusted ? Color.green : Color.orange).gradient))
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: 6) {
                Text(trusted ? "Pegado automático activo" : "Permite el pegado automático")
                    .font(.system(size: 14, weight: .semibold))
                Text(trusted
                     ? "Prism puede pegar directamente en la app en la que estabas trabajando."
                     : "Prism necesita permiso de Accesibilidad para simular ⌘V. Mientras tanto, los elementos se copian al portapapeles y puedes pegarlos tú mismo.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !trusted {
                    HStack {
                        Button("Solicitar permiso") { PasteService.requestAccessibility() }
                            .buttonStyle(.glassProminent)
                        Button("Abrir Accesibilidad") { PasteService.openAccessibilitySettings() }
                            .buttonStyle(.glass)
                    }
                    .padding(.top, 2)
                    Text("Si recompilas la app, puede que tengas que quitarla y volver a añadirla en la lista.")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: trusted)
    }
}
