import SwiftUI

/// Menú emergente compacto de Prism.
struct PanelView: View {
    /// Espacio de coordenadas = ventana del panel (origen arriba a la izquierda).
    nonisolated static let coordinateSpace = "prism.popup"
    @Bindable var model: PanelViewModel
    @FocusState private var searchFocused: Bool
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
        .onChange(of: PanelViewModel.preferredHeight(for: rows), initial: true) { _, height in
            model.controller?.updateHeight(height)
        }
        .onChange(of: model.openToken) { searchFocused = true }
        .onAppear { searchFocused = true }
    }

    private func resolvedSelection(in rows: [PopupRow]) -> String? {
        if let id = model.selectedID, rows.contains(where: { $0.id == id }) { return id }
        return rows.first(where: \.isSelectable)?.id
    }

    // MARK: Buscador

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField("Buscar", text: $model.query)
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

    // MARK: Filtros (solo iconos)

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

    // MARK: Lista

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
                    // Ocultar la vista previa mientras se desplaza la lista.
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
        if case .header(let title) = row {
            Text(title)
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
                    model.activateSelected()
                }
                .contextMenu { contextMenu(for: row) }
        }
    }

    @ViewBuilder
    private func contextMenu(for row: PopupRow) -> some View {
        if let entry = row.entry {
            Button(model.isTrusted && prefs.autoPaste ? "Pegar" : "Copiar") { model.controller?.paste(entry) }
            if case .clip(let item) = entry {
                Button(item.isPinned ? "Desfijar" : "Fijar") { DataStore.shared.togglePin(item) }
                Divider()
                Button("Eliminar", role: .destructive) { DataStore.shared.delete(item) }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: model.query.isEmpty ? "clipboard" : "magnifyingglass")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(prefs.accent.gradient)
            Text(model.query.isEmpty ? "Nada por aquí todavía" : "Sin resultados")
                .font(.system(size: 13, weight: .medium))
            Text(model.query.isEmpty ? "Copia algo y aparecerá aquí." : "Prueba con otra búsqueda.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Pie

    private var footer: some View {
        HStack(spacing: 8) {
            hint("↩", model.isTrusted && prefs.autoPaste ? "pegar" : "copiar")
            hint("⌘P", "fijar")
            hint("⌘⌫", "borrar")
            Spacer(minLength: 0)
            if !model.isTrusted && prefs.autoPaste {
                Button {
                    PasteService.openAccessibilitySettings()
                    model.controller?.hide()
                } label: {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
                .help("Activa Accesibilidad para pegar automáticamente. Sin permiso, Prism solo copia.")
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
            .help("Ajustes (⌘,)")
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
    }

    private func hint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
            Text(label)
                .font(.system(size: 10))
        }
        .foregroundStyle(.tertiary)
    }
}
