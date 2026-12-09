import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ExclusionsSettingsView: View {
    @Bindable private var prefs = Preferences.shared
    @State private var selection: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsHeader(symbol: "hand.raised.fill", tint: .red, title: "Apps excluidas",
                           subtitle: "Prism no guardará nada de lo que copies en estas apps.")

            List(selection: $selection) {
                ForEach(prefs.excludedApps) { app in
                    HStack(spacing: 12) {
                        SourceAppIcon(bundleID: app.bundleID, size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(app.name).font(.system(size: 13, weight: .medium))
                            Text(app.bundleID).font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID) == nil {
                            Text("No instalada")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Capsule().fill(.primary.opacity(0.06)))
                        }
                    }
                    .padding(.vertical, 3)
                    .tag(app.bundleID)
                    .contextMenu {
                        Button("Quitar", role: .destructive) { remove([app.bundleID]) }
                    }
                }
                .onDelete { offsets in
                    prefs.excludedApps.remove(atOffsets: offsets)
                }
            }
            .listStyle(.inset)
            .alternatingRowBackgrounds()
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 1))
            .onDeleteCommand { remove(selection) }

            HStack {
                GlassEffectContainer(spacing: 6) {
                    HStack(spacing: 6) {
                        Button { addApp() } label: { Label("Añadir app…", systemImage: "plus") }
                            .buttonStyle(.glass)
                        Button { remove(selection) } label: { Label("Quitar", systemImage: "minus") }
                            .buttonStyle(.glass)
                            .disabled(selection.isEmpty)
                    }
                }
                Spacer()
                Button("Restaurar predeterminadas") {
                    withAnimation { prefs.excludedApps = Preferences.defaultExcludedApps }
                }
                .buttonStyle(.link)
            }

            Text("También se ignoran automáticamente los contenidos marcados como ocultos o temporales (p. ej., contraseñas de gestores compatibles).")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .padding(28)
    }

    private func remove(_ ids: Set<String>) {
        withAnimation { prefs.excludedApps.removeAll { ids.contains($0.bundleID) } }
        selection.removeAll()
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.title = "Elige una app para excluir"
        panel.prompt = "Excluir"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { continue }
            let name = FileManager.default.displayName(atPath: url.path)
                .replacingOccurrences(of: ".app", with: "")
            if !prefs.excludedApps.contains(where: { $0.bundleID == id }) {
                withAnimation { prefs.excludedApps.append(ExcludedApp(bundleID: id, name: name)) }
            }
        }
    }
}
