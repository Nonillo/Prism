import SwiftUI
import AppKit

/// Single-line row (~28 pt), styled like a native menu.
struct PopupRowView: View {
    let row: PopupRow
    let isSelected: Bool
    let accent: Color
    let namespace: Namespace.ID

    private var primary: AnyShapeStyle { isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary) }
    private var secondary: AnyShapeStyle {
        isSelected ? AnyShapeStyle(.white.opacity(0.75)) : AnyShapeStyle(.secondary)
    }

    var body: some View {
        HStack(spacing: 8) {
            icon
                .frame(width: 18, height: 18)
            title
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.leading, row.isChild ? 22 : 8)
        .padding(.trailing, 8)
        .frame(height: PanelViewModel.rowHeight)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(accent.gradient)
                    .matchedGeometryEffect(id: "selection", in: namespace)
            }
        }
        .contentShape(Rectangle())
    }

    // MARK: Icon

    @ViewBuilder
    private var icon: some View {
        switch row {
        case .group(_, _, _, let expanded):
            Image(systemName: expanded ? "folder.fill" : "folder")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(accent))
        case .folder(let folder, _):
            Image(systemName: folder.symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(Color.purple))
        case .entry(let entry, _, _):
            entryIcon(entry)
        case .stackItem(let item, let position):
            Text(verbatim: "\(position)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(accent))
                .frame(width: 18, height: 18)
                .background(Circle().fill(isSelected ? AnyShapeStyle(.white.opacity(0.2)) : AnyShapeStyle(accent.opacity(0.14))))
                .accessibilityLabel(Text(item.kind.label))
        case .stackHint:
            Image(systemName: "doc.on.doc")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        case .header, .stackHeader:
            EmptyView()
        }
    }

    @ViewBuilder
    private func entryIcon(_ entry: PanelEntry) -> some View {
        switch entry {
        case .snippet:
            kindSymbol("text.quote", tint: .purple)
        case .clip(let item):
            switch item.kind {
            case .color:
                Circle()
                    .fill(HexColor.color(item.colorHex ?? "#000000"))
                    .frame(width: 13, height: 13)
                    .overlay(Circle().strokeBorder(.white.opacity(isSelected ? 0.9 : 0.25), lineWidth: 1))
                    .shadow(color: .black.opacity(0.15), radius: 1, y: 0.5)
            case .image:
                if let data = item.thumbnailData, let image = NSImage(data: data) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
                } else {
                    kindSymbol(item.kind.symbol, tint: item.kind.tint)
                }
            case .file:
                if let path = item.filePaths.first {
                    Image(nsImage: AppIconCache.shared.fileIcon(for: path))
                        .resizable()
                        .frame(width: 18, height: 18)
                } else {
                    kindSymbol(item.kind.symbol, tint: item.kind.tint)
                }
            default:
                kindSymbol(item.kind.symbol, tint: item.kind.tint)
            }
        }
    }

    private func kindSymbol(_ symbol: String, tint: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(tint))
    }

    // MARK: Title

    @ViewBuilder
    private var title: some View {
        switch row {
        case .group(_, let title, _, _):
            Text(verbatim: title).font(.system(size: 13)).foregroundStyle(primary)
        case .folder(let folder, _):
            Text(folder.name.isEmpty ? String(localized: "Untitled") : folder.name)
                .font(.system(size: 13)).foregroundStyle(primary).lineLimit(1)
        case .entry(let entry, _, _):
            Text(singleLine(entry))
                .font(.system(size: 13, design: isColor(entry) ? .monospaced : .default))
                .foregroundStyle(primary)
                .lineLimit(1)
                .truncationMode(.tail)
        case .stackItem(let item, _):
            Text(verbatim: item.displayText)
                .font(.system(size: 13))
                .foregroundStyle(primary)
                .lineLimit(1)
                .truncationMode(.tail)
        case .stackHint:
            Text("Copy something to add it to the stack")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        case .header, .stackHeader:
            EmptyView()
        }
    }

    private func isColor(_ entry: PanelEntry) -> Bool {
        if case .clip(let item) = entry { return item.kind == .color }
        return false
    }

    private func singleLine(_ entry: PanelEntry) -> String {
        let raw: String
        switch entry {
        case .snippet(let snippet): raw = snippet.title.isEmpty ? snippet.content : snippet.title
        case .clip(let item) where item.isSensitive:
            raw = item.displayText ?? ""
        case .clip(let item):
            switch item.kind {
            case .image: raw = String(localized: "Image \(item.imageWidth)×\(item.imageHeight)")
            case .file: raw = item.menuTitle
            case .color: raw = item.colorHex ?? ""
            case .link:
                let host = item.url?.host() ?? ""
                let path = item.url?.path() ?? ""
                raw = path.count > 1 ? host + path : (host.isEmpty ? item.text ?? "" : host)
            default: raw = item.text ?? ""
            }
        }
        return raw.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ⏎ ")
    }

    // MARK: Trailing side

    @ViewBuilder
    private func disclosure(count: Int, expanded: Bool) -> some View {
        Text(verbatim: "\(count)")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundStyle(secondary)
        Image(systemName: "chevron.right")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(secondary)
            .rotationEffect(.degrees(expanded ? 90 : 0))
    }

    @ViewBuilder
    private var trailing: some View {
        switch row {
        case .group(_, _, let count, let expanded):
            disclosure(count: count, expanded: expanded)
        case .folder(let folder, let expanded):
            disclosure(count: folder.snippets.count, expanded: expanded)
        case .entry(let entry, let shortcut, _):
            if case .clip(let item) = entry {
                if item.isSensitive {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
                        .help(Text("Sensitive: masked and deleted automatically"))
                        .accessibilityLabel(Text("Sensitive"))
                }
                if item.isPinned && !row.isChild && shortcut == nil {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(accent))
                        .rotationEffect(.degrees(35))
                }
                if let icon = AppIconCache.shared.icon(for: item.sourceBundleID) {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 13, height: 13)
                        .opacity(isSelected ? 1 : 0.85)
                }
            }
            if let shortcut {
                Text(verbatim: "\(shortcut)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondary)
                    .frame(width: 16, height: 16)
                    .background(RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isSelected ? AnyShapeStyle(.white.opacity(0.2)) : AnyShapeStyle(.primary.opacity(0.07))))
            }
        case .stackItem(let item, _):
            if item.isSensitive {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
                    .accessibilityLabel(Text("Sensitive"))
            }
        case .header, .stackHeader, .stackHint:
            EmptyView()
        }
    }
}
