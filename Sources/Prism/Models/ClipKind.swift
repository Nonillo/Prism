import SwiftUI

/// Kind of content captured from the clipboard.
enum ClipKind: String, CaseIterable, Codable, Sendable {
    case text
    case richText
    case link
    case image
    case color
    case file

    var label: String {
        switch self {
        case .text: String(localized: "Text")
        case .richText: String(localized: "Rich text")
        case .link: String(localized: "Link")
        case .image: String(localized: "Image")
        case .color: String(localized: "Color")
        case .file: String(localized: "File")
        }
    }

    var symbol: String {
        switch self {
        case .text: "text.alignleft"
        case .richText: "textformat"
        case .link: "link"
        case .image: "photo"
        case .color: "paintpalette"
        case .file: "doc"
        }
    }

    var tint: Color {
        switch self {
        case .text: .blue
        case .richText: .indigo
        case .link: .teal
        case .image: .pink
        case .color: .orange
        case .file: .green
        }
    }
}

/// Popup filters.
enum ClipFilter: String, CaseIterable, Identifiable, Sendable {
    case all, text, images, links, colors, files, pinned

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: String(localized: "All")
        case .text: String(localized: "Text")
        case .images: String(localized: "Images")
        case .links: String(localized: "Links")
        case .colors: String(localized: "Colors")
        case .files: String(localized: "Files")
        case .pinned: String(localized: "Pinned")
        }
    }

    var symbol: String {
        switch self {
        case .all: "square.grid.2x2"
        case .text: "text.alignleft"
        case .images: "photo"
        case .links: "link"
        case .colors: "paintpalette"
        case .files: "doc"
        case .pinned: "pin"
        }
    }

    var filledSymbol: String {
        switch self {
        case .text, .links: symbol
        default: symbol + ".fill"
        }
    }

    func matches(_ item: ClipItem) -> Bool {
        switch self {
        case .all: true
        case .text: item.kind == .text || item.kind == .richText
        case .images: item.kind == .image
        case .links: item.kind == .link
        case .colors: item.kind == .color
        case .files: item.kind == .file
        case .pinned: item.isPinned
        }
    }
}
