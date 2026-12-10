import SwiftUI

/// Prism's compact popup menu.
struct PanelView: View {
    /// Coordinate space = the popup window (top-left origin).
    nonisolated static let coordinateSpace = "prism.popup"
    @Bindable var model: PanelViewModel
    @FocusState private var searchFocused: Bool
    @FocusState private var actionFieldFocused: Bool
    @Namespace private var selectionNamespace
    @Namespace private var filterNamespace

    private var prefs: Preferences { .shared }
    private var accent: Color { prefs.accent.color }

    var body: some View {
        let rows = model.rows
        let selectedID = resolvedSelection(in: rows)
        VStack(spacing: 0) {
            searchField
                .padding(.horizontal, 8)
                .padding(.top, 8)
            filterBar
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            Divider().opacity(0.4)
            list(rows, selectedID: selectedID)
                .overlay {
                    if model.actionMenu != nil {
                        ActionMenuView(model: model, focused: $actionFieldFocused)
                            .padding(6)
                            .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                    }
                }
            Divider().opacity(0.4)
            footer
        }
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
        )
        .coordinateSpace(.named(PanelView.coordinateSpace))
        .tint(accent)
        .animation(.spring(response: 0.22, dampingFraction: 0.86), value: selectedID)
        .animation(.spring(response: 0.26, dampingFraction: 0.88), value: model.expanded)
        .animation(.easeOut(duration: 0.14), value: model.actionMenu != nil)
        .onChange(of: model.preferredHeight(for: rows), initial: true) { _, height in
            model.controller?.updateHeight(height)
        }
        .onChange(of: model.actionMenu != nil) { _, open in
            if open { actionFieldFocused = true } else { searchFocused = true }
        }
        .onChange(of: model.openToken) { searchFocused = true }
        .onAppear { searchFocused = true }
    }

    private func resolvedSelection(in rows: [PopupRow]) -> String? {
        if let id = model.selectedID, rows.contains(where: { $0.id == id }) { return id }
        return rows.first(where: \.isSelectable)?.id
    }

    // MARK: Search

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField("Search", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($searchFocused)
            if !model.query.isEmpty {
                Button {
                    model.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.primary.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
            .strokeBorder(searchFocused ? accent.opacity(0.45) : .primary.opacity(0.06), lineWidth: 1))
    }

    // MARK: Filters (icons only)

    private var filterBar: some View {
        HStack(spacing: 2) {
            ForEach(ClipFilter.allCases) { filter in
                let selected = model.filter == filter
                Button {
                    model.filter = filter
                } label: {
                    Image(systemName: selected ? filter.filledSymbol : filter.symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                        .frame(maxWidth: .infinity)
                        .frame(height: 22)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(accent.gradient)
                                    .matchedGeometryEffect(id: "filter", in: filterNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(filter.label)
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: model.filter)
    }

    // MARK: List

    @ViewBuilder
    private func list(_ rows: [PopupRow], selectedID: String?) -> some View {
        if rows.isEmpty {
            emptyState
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(rows) { row in
                            rowView(row, isSelected: row.id == selectedID)
                                .id(row.id)
                        }
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.automatic)
                .onScrollPhaseChange { _, phase in
                    // Hide the preview while the list scrolls.
                    if phase.isScrolling { model.controller?.hidePreview() }
                    else if phase == .idle { model.controller?.selectionChanged() }
                }
                .onChange(of: model.keyboardScrollToken) {
                    guard let id = model.selectedID else { return }
                    proxy.scrollTo(id)
                }
                .onChange(of: model.openToken) {
                    if let first = rows.first?.id { proxy.scrollTo(first, anchor: .top) }
                }
            }
        }
    }

    @ViewBuilder
    private func rowView(_ row: PopupRow, isSelected: Bool) -> some View {
        if case .stackHeader(let count) = row {
            HStack(spacing: 6) {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accent)
                Text("Paste Stack · \(count) items")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Button("Stop") { PasteStack.shared.stop() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(accent)
                    .help(Text("Stop Paste Stack"))
            }
            .padding(.horizontal, 8)
            .frame(height: PanelViewModel.headerHeight, alignment: .bottom)
            .padding(.bottom, 2)
        } else if case .header(let title) = row {
            Text(verbatim: title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .frame(height: PanelViewModel.headerHeight, alignment: .bottom)
                .padding(.bottom, 2)
        } else {
            PopupRowView(row: row, isSelected: isSelected, accent: accent, namespace: selectionNamespace)
                .onGeometryChange(for: CGRect?.self) { proxy in
                    isSelected ? proxy.frame(in: .named(PanelView.coordinateSpace)) : nil
                } action: { frame in
                    if let frame { model.selectedRowFrame = frame }
                }
                .onHover { hovering in
                    if hovering { model.selectedID = row.id }
                }
                .onTapGesture {
                    model.selectedID = row.id
                    model.activateSelected(plainText: NSEvent.modifierFlags.contains(.option))
                }
                .contextMenu { contextMenu(for: row) }
        }
    }

    @ViewBuilder
    private func contextMenu(for row: PopupRow) -> some View {
        if let item = row.stackItem {
            Button(model.isTrusted && prefs.autoPaste ? "Paste" : "Copy") { model.controller?.pasteStackItem(item) }
            Button("Remove from Stack") { PasteStack.shared.remove(item.id) }
            Divider()
            Button("Stop Paste Stack") { PasteStack.shared.stop() }
        }
        if let entry = row.entry {
            let actions = QuickAction.actions(for: PanelViewModel.subject(for: entry))
            if !actions.isEmpty {
                Menu("Actions") {
                    ForEach(actions) { action in
                        Button {
                            model.controller?.performFromMenu(action, on: entry)
                        } label: {
                            Label(action.title, systemImage: action.symbol)
                        }
                    }
                }
                Divider()
            }
            Button(model.isTrusted && prefs.autoPaste ? "Paste" : "Copy") { model.controller?.paste(entry) }
            if case .clip(let item) = entry, item.supportsPlainText, !prefs.alwaysPastePlainText {
                Button("Paste as Plain Text") { model.controller?.paste(entry, plainText: true) }
            }
            if case .clip(let item) = entry {
                Button(item.isPinned ? "Unpin" : "Pin") { model.controller?.togglePin(item) }
                Divider()
                Button("Delete", role: .destructive) { DataStore.shared.delete(item) }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: model.query.isEmpty ? "clipboard" : "magnifyingglass")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(prefs.accent.gradient)
            Text(model.query.isEmpty ? "Nothing here yet" : "No results")
                .font(.system(size: 13, weight: .medium))
            Text(model.query.isEmpty ? "Copy something and it will show up here." : "Try a different search.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 8) {
            hint("↩", model.isTrusted && prefs.autoPaste ? "paste" : "copy")
            if !prefs.alwaysPastePlainText {
                hint("⌥↩", "plain text")
            }
            hint("⌘K", "actions")
            hint("⌘P", "pin")
            Spacer(minLength: 0)
            if !model.isTrusted && prefs.autoPaste {
                Button {
                    AccessibilityStatus.shared.openSystemSettings()
                    model.controller?.hide()
                } label: {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
                .help("Allow Prism in Accessibility to paste automatically. Without it, Prism only copies.")
            }
            Button {
                model.controller?.hide()
                AppDelegate.shared?.openSettings(nil)
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Settings (⌘,)")
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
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
