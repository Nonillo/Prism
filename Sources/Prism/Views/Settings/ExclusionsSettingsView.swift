import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ExclusionsSettingsView: View {
    @Bindable private var prefs = Preferences.shared
    @State private var selection: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsHeader(symbol: "hand.raised.fill", tint: .red, title: "Excluded Apps",
                           subtitle: "Prism won’t save anything you copy in these apps.")

            List(selection: $selection) {
                ForEach(prefs.excludedApps) { app in
                    HStack(spacing: 12) {
                        SourceAppIcon(bundleID: app.bundleID, size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: app.name).font(.system(size: 13, weight: .medium))
                            Text(verbatim: app.bundleID).font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID) == nil {
                            Text("Not installed")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Capsule().fill(.primary.opacity(0.06)))
                        }
                    }
                    .padding(.vertical, 3)
                    .tag(app.bundleID)
                    .contextMenu {
                        Button("Remove", role: .destructive) { remove([app.bundleID]) }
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
                        Button { addApp() } label: { Label("Add App…", systemImage: "plus") }
                            .buttonStyle(.glass)
                        Button { remove(selection) } label: { Label("Remove", systemImage: "minus") }
                            .buttonStyle(.glass)
                            .disabled(selection.isEmpty)
                    }
                }
                Spacer()
                Button("Restore Defaults") {
                    withAnimation { prefs.excludedApps = Preferences.defaultExcludedApps }
                }
                .buttonStyle(.link)
            }

            Text("Content marked as concealed or transient (e.g. passwords from compatible password managers) is also ignored automatically.")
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
        panel.title = String(localized: "Choose an app to exclude")
        panel.prompt = String(localized: "Exclude")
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
