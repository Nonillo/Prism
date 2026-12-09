import AppKit
import Observation

/// A pasteable entry (history item or snippet).
enum PanelEntry: Identifiable {
    case clip(ClipItem)
    case snippet(Snippet)

    var id: UUID {
        switch self {
        case .clip(let item): item.id
        case .snippet(let snippet): snippet.id
        }
    }
}

/// A row in the popup menu.
enum PopupRow: Identifiable {
    case header(String)
    /// `shortcut`: 1…9, 0 for the first ten history items.
    case entry(PanelEntry, shortcut: Int?, indent: Bool)
    case group(id: String, title: String, count: Int, expanded: Bool)
    case folder(SnippetFolder, expanded: Bool)

    var id: String {
        switch self {
        case .header(let title): "hdr-\(title)"
        case .entry(let entry, _, _): "e-\(entry.id.uuidString)"
        case .group(let id, _, _, _): id
        case .folder(let folder, _): "f-\(folder.id.uuidString)"
        }
    }

    var isSelectable: Bool {
        if case .header = self { return false }
        return true
    }

    var isExpandable: Bool {
        switch self {
        case .group, .folder: true
        default: false
        }
    }

    var isExpanded: Bool {
        switch self {
        case .group(_, _, _, let expanded), .folder(_, let expanded): expanded
        default: false
        }
    }

    var isChild: Bool {
        if case .entry(_, _, let indent) = self { return indent }
        return false
    }

    var entry: PanelEntry? {
        if case .entry(let entry, _, _) = self { return entry }
        return nil
    }
}

@Observable
final class PanelViewModel {
    static let rowHeight: CGFloat = 28
    static let headerHeight: CGFloat = 24
    static let chromeHeight: CGFloat = 112
    static let maxHeight: CGFloat = 440
    static let minHeight: CGFloat = 190

    var query = "" { didSet { if oldValue != query { selectFirst() } } }
    var filter: ClipFilter = .all { didSet { if oldValue != filter { expanded.removeAll(); selectFirst() } } }
    var expanded: Set<String> = []
    var selectedID: String? {
        didSet { if oldValue != selectedID { controller?.selectionChanged() } }
    }
    /// Frame of the selected row in window coordinates (top-left origin).
    var selectedRowFrame: CGRect = .zero {
        didSet { if oldValue != selectedRowFrame { controller?.selectedFrameChanged() } }
    }
    var openToken = 0
    var keyboardScrollToken = 0
    /// Live Accessibility status (drives the footer hint and the permission icon).
    var isTrusted: Bool { AccessibilityStatus.shared.isTrusted }

    weak var controller: PanelController?
    private var store: DataStore { .shared }

    // MARK: Building rows

    var rows: [PopupRow] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let base = store.items.filter { filter.matches($0) }
        if !trimmed.isEmpty { return searchRows(base) }

        var rows: [PopupRow] = []
        let pinned = base.filter(\.isPinned)
        let history = filter == .pinned ? [] : base.filter { !$0.isPinned }

        if !pinned.isEmpty {
            rows.append(.header(String(localized: "Pinned")))
            rows += pinned.map { .entry(.clip($0), shortcut: nil, indent: false) }
        }
        if !history.isEmpty {
            rows.append(.header(String(localized: "History")))
            for (index, item) in history.prefix(10).enumerated() {
                rows.append(.entry(.clip(item), shortcut: (index + 1) % 10, indent: false))
            }
            var start = 10
            while start < history.count {
                let end = min(start + 10, history.count)
                let id = "g-\(start)"
                let isOpen = expanded.contains(id)
                rows.append(.group(id: id, title: "\(start + 1) – \(start + 10)", count: end - start, expanded: isOpen))
                if isOpen {
                    rows += history[start..<end].map { .entry(.clip($0), shortcut: nil, indent: true) }
                }
                start = end
            }
        }
        if filter == .all {
            _ = store.snippetRevision
            let folders = store.folders.filter { !$0.snippets.isEmpty }
            if !folders.isEmpty {
                rows.append(.header(String(localized: "Snippets")))
                for folder in folders {
                    let id = "f-\(folder.id.uuidString)"
                    let isOpen = expanded.contains(id)
                    rows.append(.folder(folder, expanded: isOpen))
                    if isOpen {
                        rows += folder.sortedSnippets.map { .entry(.snippet($0), shortcut: nil, indent: true) }
                    }
                }
            }
        }
        return rows
    }

    private func searchRows(_ base: [ClipItem]) -> [PopupRow] {
        var rows: [PopupRow] = []
        let clips = rank(base, text: \.searchableText).prefix(60)
        if !clips.isEmpty {
            rows.append(.header(String(localized: "Results")))
            for (index, item) in clips.enumerated() {
                rows.append(.entry(.clip(item), shortcut: index < 10 ? (index + 1) % 10 : nil, indent: false))
            }
        }
        if filter == .all {
            _ = store.snippetRevision
            let snippets = rank(store.folders.flatMap(\.sortedSnippets)) {
                "\($0.title) \($0.content) \($0.folder?.name ?? "")"
            }
            if !snippets.isEmpty {
                rows.append(.header(String(localized: "Snippets")))
                rows += snippets.prefix(30).map { .entry(.snippet($0), shortcut: nil, indent: false) }
            }
        }
        return rows
    }

    private func rank<T>(_ list: [T], text: (T) -> String) -> [T] {
        var scored: [(score: Int, offset: Int)] = []
        for (offset, element) in list.enumerated() {
            if let score = FuzzyMatch.score(query, in: text(element)) {
                scored.append((score: score, offset: offset))
            }
        }
        scored.sort { (lhs: (score: Int, offset: Int), rhs: (score: Int, offset: Int)) -> Bool in
            if lhs.score == rhs.score { return lhs.offset < rhs.offset }
            return lhs.score > rhs.score
        }
        return scored.map { list[$0.offset] }
    }

    /// Preferred popup height for its content.
    static func preferredHeight(for rows: [PopupRow]) -> CGFloat {
        let content = rows.reduce(CGFloat(0)) { sum, row in
            if case .header = row { return sum + headerHeight }
            return sum + rowHeight
        }
        return min(maxHeight, max(minHeight, chromeHeight + content))
    }

    // MARK: Selection

    var selectedRow: PopupRow? {
        let list = rows
        if let selectedID, let row = list.first(where: { $0.id == selectedID }) { return row }
        return list.first(where: \.isSelectable)
    }

    var selectedEntry: PanelEntry? { selectedRow?.entry }

    func selectFirst() {
        selectedID = rows.first(where: \.isSelectable)?.id
        keyboardScrollToken += 1
    }

    func prepareForOpen() {
        query = ""
        filter = .all
        expanded.removeAll()
        AccessibilityStatus.shared.refresh()
        selectFirst()
        openToken += 1
    }

    func moveSelection(_ delta: Int) {
        let selectable = rows.filter(\.isSelectable)
        guard !selectable.isEmpty else { return }
        let current = selectable.firstIndex { $0.id == selectedRow?.id } ?? 0
        let next = min(max(current + delta, 0), selectable.count - 1)
        selectedID = selectable[next].id
        keyboardScrollToken += 1
    }

    /// Jumps to the first row of the next section (⇥).
    func jumpToNextSection() {
        let list = rows
        guard let currentIndex = list.firstIndex(where: { $0.id == selectedRow?.id }) else { return }
        let after = list[(currentIndex + 1)...]
        if let header = after.firstIndex(where: { if case .header = $0 { return true }; return false }),
           let target = list[header...].first(where: \.isSelectable) {
            selectedID = target.id
        } else {
            selectedID = list.first(where: \.isSelectable)?.id
        }
        keyboardScrollToken += 1
    }

    // MARK: Expand / collapse

    func toggleExpanded(_ id: String) {
        if expanded.contains(id) { expanded.remove(id) } else { expanded.insert(id) }
    }

    /// → : expands the selected group and moves into it. Returns whether it was handled.
    func expandSelected() -> Bool {
        guard let row = selectedRow, row.isExpandable else { return false }
        if !row.isExpanded { expanded.insert(row.id) }
        let list = rows
        if let index = list.firstIndex(where: { $0.id == row.id }), list.indices.contains(index + 1),
           list[index + 1].isChild {
            selectedID = list[index + 1].id
        }
        keyboardScrollToken += 1
        return true
    }

    /// ← : collapses the group (or returns to the parent group). Returns whether it was handled.
    func collapseSelected() -> Bool {
        guard let row = selectedRow else { return false }
        if row.isExpandable, row.isExpanded {
            expanded.remove(row.id)
            return true
        }
        guard row.isChild else { return false }
        let list = rows
        guard let index = list.firstIndex(where: { $0.id == row.id }),
              let parent = list[..<index].last(where: \.isExpandable) else { return false }
        expanded.remove(parent.id)
        selectedID = parent.id
        keyboardScrollToken += 1
        return true
    }

    // MARK: Actions

    func activateSelected(plainText: Bool = false) {
        guard let row = selectedRow else { return }
        if row.isExpandable {
            _ = row.isExpanded ? collapseSelected() : expandSelected()
        } else if let entry = row.entry {
            controller?.paste(entry, plainText: plainText)
        }
    }

    /// ⌘1…⌘9, ⌘0
    func paste(shortcut: Int) {
        for row in rows {
            if case .entry(let entry, let key, _) = row, key == shortcut {
                controller?.paste(entry)
                return
            }
        }
    }

    func togglePinSelected() {
        guard case .clip(let item) = selectedEntry else { return }
        controller?.togglePin(item)
        selectedID = "e-\(item.id.uuidString)"
    }

    func deleteSelected() {
        guard let entry = selectedEntry else { return }
        let selectable = rows.filter(\.isSelectable)
        let index = selectable.firstIndex { $0.id == selectedRow?.id } ?? 0
        switch entry {
        case .clip(let item): store.delete(item)
        case .snippet(let snippet): store.deleteSnippet(snippet)
        }
        let remaining = rows.filter(\.isSelectable)
        selectedID = remaining.isEmpty ? nil : remaining[min(index, remaining.count - 1)].id
    }

    func cycleFilter(_ delta: Int) {
        let all = ClipFilter.allCases
        let index = all.firstIndex(of: filter) ?? 0
        filter = all[(index + delta + all.count) % all.count]
    }
}
