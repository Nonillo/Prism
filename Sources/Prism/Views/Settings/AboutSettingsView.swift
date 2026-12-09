import SwiftUI
import AppKit

struct AboutSettingsView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return String(localized: "Version \(short) (\(build))")
    }

    var body: some View {
        // Scrolls only when the window is too short; otherwise the content stays centered.
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var content: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 128, height: 128)
                .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
            VStack(spacing: 4) {
                Text(verbatim: "Prism")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                Text(version)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            if UpdateChecker.isConfigured {
                UpdateSection()
            }
            Text("A native clipboard manager for macOS.\nYour history, snippets and colors, one shortcut away.")
                .font(.system(size: 13))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    stat(DataStore.shared.items.count, "in history", "clock")
                    stat(DataStore.shared.items.filter(\.isPinned).count, "pinned", "pin")
                    stat(DataStore.shared.folders.reduce(0) { $0 + $1.snippets.count }, "snippets", "text.quote")
                }
            }
            .padding(.top, 6)

            Spacer()
            Text("Made with SwiftUI, SwiftData and Liquid Glass · No external dependencies")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .padding()
    }

    private func stat(_ value: Int, _ label: LocalizedStringKey, _ symbol: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Preferences.shared.accent.color)
            Text(verbatim: "\(value)").font(.system(size: 20, weight: .bold, design: .rounded))
            Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .frame(width: 110, height: 86)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// "Check for Updates": only visible when `PrismUpdateFeedURL` is set.
private struct UpdateSection: View {
    private var checker: UpdateChecker { .shared }

    var body: some View {
        VStack(spacing: 6) {
            switch checker.state {
            case .idle:
                checkButton("Check for Updates")
            case .checking:
                ProgressView().controlSize(.small)
            case .upToDate:
                Label("You’re up to date", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.green)
                checkButton("Check Again")
            case .available(let version, let url, let notes):
                Label("Prism \(version) is available", systemImage: "arrow.down.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Preferences.shared.accent.color)
                if let notes, !notes.isEmpty {
                    Text(verbatim: notes)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .frame(maxWidth: 340)
                }
                Button("Open Download Page") { NSWorkspace.shared.open(url) }
                    .buttonStyle(.glassProminent)
                    .controlSize(.small)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                checkButton("Try Again")
            }
        }
    }

    private func checkButton(_ title: LocalizedStringKey) -> some View {
        Button(title) { Task { await checker.check() } }
            .buttonStyle(.glass)
            .controlSize(.small)
    }
}
