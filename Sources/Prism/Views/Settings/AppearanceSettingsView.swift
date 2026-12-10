import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable private var prefs = Preferences.shared
    @Namespace private var ns

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SettingsHeader(symbol: "paintbrush.fill", tint: .pink, title: "Appearance",
                               subtitle: "Choose the accent color for the popup and Settings.")

                VStack(alignment: .leading, spacing: 12) {
                    Text("Accent color").font(.system(size: 13, weight: .semibold))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 12)], spacing: 12) {
                        ForEach(AccentChoice.allCases) { choice in
                            accentButton(choice)
                        }
                    }
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.primary.opacity(0.04)))

                VStack(alignment: .leading, spacing: 12) {
                    Text("Preview").font(.system(size: 13, weight: .semibold))
                    PopupPreview()
                        .frame(maxWidth: .infinity)
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.primary.opacity(0.04)))

                Text("The popup uses Liquid Glass and automatically adapts to the system’s light or dark mode.")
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
}
