import SwiftUI

/// Compact Liquid Glass menu of quick actions (⌘K) for the selected popup entry.
/// ↑↓ move, typing filters, ↩ pastes the result, ⌥↩ copies it, esc closes.
struct ActionMenuView: View {
    @Bindable var model: PanelViewModel
    var focused: FocusState<Bool>.Binding

    private var accent: Color { Preferences.shared.accent.color }

    var body: some View {
        let actions = model.filteredActions
        let selection = model.actionMenu?.selection ?? 0
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                TextField("Filter actions", text: Binding(
                    get: { model.actionMenu?.query ?? "" },
                    set: { model.setActionQuery($0) }
                ))
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .focused(focused)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)

            Divider().opacity(0.4)

            if actions.isEmpty {
                Text(model.actionMenu?.actions.isEmpty == true ? "No actions for this item" : "No matching actions")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 1) {
                            ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                                row(action, selected: index == selection)
                                    .id(action.id)
                                    .onHover { if $0 { select(index) } }
                                    .onTapGesture {
                                        select(index)
                                        model.run(action, copyOnly: NSEvent.modifierFlags.contains(.option))
                                    }
                            }
                        }
                        .padding(4)
                    }
                    .onChange(of: selection) { _, new in
                        if actions.indices.contains(new) { proxy.scrollTo(actions[new].id) }
                    }
                }
            }

            if let info = model.actionMenu?.info {
                Divider().opacity(0.4)
                Text(verbatim: info)
                    .font(.system(size: 12, weight: .medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .textSelection(.enabled)
            }

            Divider().opacity(0.4)
            HStack(spacing: 8) {
                hint("↩", "paste")
                hint("⌥↩", "copy")
                hint("esc", "close")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Mostly opaque so the list underneath doesn't compete with the actions.
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color(nsColor: .windowBackgroundColor).opacity(0.97)))
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }

    private func select(_ index: Int) {
        guard var menu = model.actionMenu, menu.selection != index else { return }
        menu.selection = index
        model.actionMenu = menu
    }

    private func row(_ action: QuickAction, selected: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: action.symbol)
                .font(.system(size: 11, weight: .medium))
                .frame(width: 16)
                .foregroundStyle(selected ? AnyShapeStyle(.white) : AnyShapeStyle(accent))
            Text(verbatim: action.title)
                .font(.system(size: 12.5))
                .foregroundStyle(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(height: 25)
        .background {
            if selected {
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(accent.gradient)
            }
        }
        .contentShape(Rectangle())
    }

    private func hint(_ key: String, _ label: LocalizedStringKey) -> some View {
        HStack(spacing: 3) {
            Text(verbatim: key).font(.system(size: 10, weight: .semibold, design: .rounded))
            Text(label).font(.system(size: 10))
        }
        .foregroundStyle(.tertiary)
    }
}
