import SwiftUI

// Pieces shared by the real popup (`PanelView`) and its preview in Settings › Appearance,
// so the preview is drawn by the same code and can't drift from what the popup shows.

/// The popup's Liquid Glass card: tint, rounded clip, glass and hairline border.
struct PopupChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color(nsColor: .windowBackgroundColor).opacity(0.22))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
            )
    }
}

/// "Pinned", "History", "Snippets"… section titles.
struct PopupSectionHeader: View {
    let title: String

    var body: some View {
        Text(verbatim: title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .frame(height: PanelViewModel.headerHeight, alignment: .bottom)
            .padding(.bottom, 2)
    }
}

/// The keyboard hints on the left of the popup footer.
struct PopupFooterHints: View {
    static let height: CGFloat = 26

    /// `true` when ↩ pastes (auto-paste on and allowed), `false` when it only copies.
    let pastes: Bool
    let showsPlainText: Bool

    var body: some View {
        HStack(spacing: 8) {
            hint("↩", pastes ? "paste" : "copy")
            if showsPlainText {
                hint("⌥↩", "plain text")
            }
            hint("⌘K", "actions")
            hint("⌘P", "pin")
        }
    }

    private func hint(_ key: String, _ label: LocalizedStringKey) -> some View {
        HStack(spacing: 3) {
            Text(verbatim: key)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
            Text(label)
                .font(.system(size: 10))
        }
        .foregroundStyle(.tertiary)
    }
}

/// A miniature of the popup for Settings › Appearance, built from the popup's own rows with
/// a fixed set of fictional items (never the user's history).
struct PopupPreview: View {
    @Bindable private var prefs = Preferences.shared
    @Namespace private var namespace

    /// Unsaved sample items: they never belong to a model context, so nothing is stored.
    /// Their content lives in the plain (pre-encryption) fields, which the decrypted
    /// accessors fall back to, so no key is needed to show them.
    private static let samples: [PopupRow] = {
        func item(_ kind: ClipKind, _ text: String, color: String? = nil, from bundleID: String) -> ClipItem {
            let item = ClipItem(kind: kind, contentHash: "preview-\(text)")
            item.legacyText = text
            item.legacyColorHex = color
            item.sourceBundleID = bundleID
            return item
        }
        let clips = [
            item(.text, "Design review moved to Thursday 10:00", from: "com.apple.Notes"),
            item(.link, "https://github.com/Nonillo/Prism", from: "com.apple.Safari"),
            item(.color, "#6B5CF6", color: "#6B5CF6", from: "com.apple.dt.Xcode"),
        ]
        var rows = clips.enumerated().map { index, clip in
            PopupRow.entry(.clip(clip), shortcut: index + 1, indent: false)
        }
        rows.append(.group(id: "preview-group", title: PanelViewModel.groupTitle(start: 10),
                           count: 10, expanded: false))
        return rows
    }()

    var body: some View {
        let accent = prefs.accent.color
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                PopupSectionHeader(title: String(localized: "History"))
                ForEach(Array(Self.samples.enumerated()), id: \.offset) { index, row in
                    PopupRowView(row: row, isSelected: index == 0, accent: accent, namespace: namespace)
                }
            }
            .padding(.horizontal, 5)   // same insets as the popup's list
            .padding(.vertical, 4)
            Divider().opacity(0.4)
            HStack(spacing: 8) {
                PopupFooterHints(pastes: prefs.autoPaste, showsPlainText: !prefs.alwaysPastePlainText)
                Spacer(minLength: 0)
                Image(systemName: "gearshape")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: PopupFooterHints.height)
        }
        .frame(width: PanelController.width)
        .modifier(PopupChrome())
        .tint(accent)
        .allowsHitTesting(false)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Preview"))
    }
}
