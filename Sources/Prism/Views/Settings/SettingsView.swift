import SwiftUI

struct SettingsView: View {
    @Bindable var router: SettingsRouter

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: Binding(
                get: { router.section },
                set: { if let value = $0 { router.section = value } }
            )) { section in
                Label {
                    Text(section.label)
                } icon: {
                    Image(systemName: section.symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(section.tint.gradient))
                }
                .tag(section)
                .padding(.vertical, 2)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 200, max: 240)
        } detail: {
            Group {
                switch router.section {
                case .general: GeneralSettingsView()
                case .appearance: AppearanceSettingsView()
                case .exclusions: ExclusionsSettingsView()
                case .snippets: SnippetsSettingsView()
                case .about: AboutSettingsView()
                }
            }
            .navigationTitle(router.section.label)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: SettingsWindowController.minSize.width, minHeight: SettingsWindowController.minSize.height)
        .tint(Preferences.shared.accent.color)
    }
}

/// Large reusable header for each section.
struct SettingsHeader: View {
    let symbol: String
    let tint: Color
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tint.gradient))
                .shadow(color: tint.opacity(0.35), radius: 8, y: 3)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 18, weight: .semibold))
                Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}
