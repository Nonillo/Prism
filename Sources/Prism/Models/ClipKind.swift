import SwiftUI

/// Tipo de contenido capturado del portapapeles.
enum ClipKind: String, CaseIterable, Codable, Sendable {
    case text
    case richText
    case link
    case image
    case color
    case file

    var label: String {
        switch self {
        case .text: "Texto"
        case .richText: "Texto enriquecido"
        case .link: "Enlace"
        case .image: "Imagen"
        case .color: "Color"
        case .file: "Archivo"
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

/// Filtros del panel.
enum ClipFilter: String, CaseIterable, Identifiable, Sendable {
    case all, text, images, links, colors, files, pinned

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: "Todo"
        case .text: "Texto"
        case .images: "Imágenes"
        case .links: "Enlaces"
        case .colors: "Colores"
        case .files: "Archivos"
        case .pinned: "Fijados"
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
