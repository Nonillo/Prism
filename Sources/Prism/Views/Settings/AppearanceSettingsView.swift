import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable private var prefs = Preferences.shared
    @Namespace private var ns

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SettingsHeader(symbol: "paintbrush.fill", tint: .pink, title: "Apariencia",
                               subtitle: "Elige el color de acento del panel y los ajustes.")

                VStack(alignment: .leading, spacing: 12) {
                    Text("Color de acento").font(.system(size: 13, weight: .semibold))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 12)], spacing: 12) {
                        ForEach(AccentChoice.allCases) { choice in
                            accentButton(choice)
                        }
                    }
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.primary.opacity(0.04)))

                VStack(alignment: .leading, spacing: 12) {
                    Text("Vista previa").font(.system(size: 13, weight: .semibold))
                    previewCard
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.primary.opacity(0.04)))

                Text("El panel usa Liquid Glass y se adapta automáticamente al modo claro u oscuro del sistema.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(28)
        }
    }

    private func accentButton(_ choice: AccentChoice) -> some View {
        let selected = prefs.accent == choice
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { prefs.accent = choice }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    if selected {
                        Circle()
                            .strokeBorder(choice.color, lineWidth: 2.5)
                            .frame(width: 46, height: 46)
                            .matchedGeometryEffect(id: "ring", in: ns)
                    }
                    Circle()
                        .fill(choice.gradient)
                        .frame(width: 36, height: 36)
                        .shadow(color: choice.color.opacity(0.4), radius: 5, y: 2)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .frame(width: 48, height: 48)
                Text(choice.label)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var previewCard: some View {
        let accent = prefs.accent.color
        return VStack(spacing: 0) {
            Text("Historial")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.bottom, 4)
            PopupRowView(row: .group(id: "demo-1", title: "1 – 10", count: 10, expanded: false),
                         isSelected: true, accent: accent, namespace: ns)
            PopupRowView(row: .group(id: "demo-2", title: "11 – 20", count: 10, expanded: false),
                         isSelected: false, accent: accent, namespace: ns)
        }
        .padding(6)
        .frame(width: 300)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
