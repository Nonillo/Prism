import SwiftUI
import AppKit

struct AboutSettingsView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Versión \(short) (\(build))"
    }

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 128, height: 128)
                .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
            VStack(spacing: 4) {
                Text("Prism")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                Text(version)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            if UpdateChecker.isConfigured {
                UpdateSection()
            }
            Text("Un gestor de portapapeles nativo para macOS.\nTodo tu historial, snippets y colores, a un atajo de distancia.")
                .font(.system(size: 13))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    stat("\(DataStore.shared.items.count)", "en el historial", "clock")
                    stat("\(DataStore.shared.items.filter(\.isPinned).count)", "fijados", "pin")
                    stat("\(DataStore.shared.folders.reduce(0) { $0 + $1.snippets.count })", "snippets", "text.quote")
                }
            }
            .padding(.top, 6)

            Spacer()
            Text("Hecho con SwiftUI, SwiftData y Liquid Glass · Sin dependencias externas")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .padding()
    }

    private func stat(_ value: String, _ label: String, _ symbol: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Preferences.shared.accent.color)
            Text(value).font(.system(size: 20, weight: .bold, design: .rounded))
            Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .frame(width: 110, height: 86)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// "Buscar actualizaciones": solo visible si hay `PrismUpdateFeedURL`.
private struct UpdateSection: View {
    private var checker: UpdateChecker { .shared }

    var body: some View {
        VStack(spacing: 6) {
            switch checker.state {
            case .idle:
                checkButton("Buscar actualizaciones")
            case .checking:
                ProgressView().controlSize(.small)
            case .upToDate:
                Label("Tienes la última versión", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.green)
                checkButton("Volver a comprobar")
            case .available(let version, let url, let notes):
                Label("Prism \(version) disponible", systemImage: "arrow.down.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Preferences.shared.accent.color)
                if let notes, !notes.isEmpty {
                    Text(notes)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .frame(maxWidth: 340)
                }
                Button("Abrir página de descarga") { NSWorkspace.shared.open(url) }
                    .buttonStyle(.glassProminent)
                    .controlSize(.small)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                checkButton("Reintentar")
            }
        }
    }

    private func checkButton(_ title: String) -> some View {
        Button(title) { Task { await checker.check() } }
            .buttonStyle(.glass)
            .controlSize(.small)
    }
}
