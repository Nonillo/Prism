import Foundation
import SwiftData

/// Elemento del historial del portapapeles.
@Model
final class ClipItem {
    var id: UUID = UUID()
    /// Fecha de la última vez que se copió (determina el orden).
    var lastUsedAt: Date = Date.now
    var createdAt: Date = Date.now
    var kindRaw: String = ClipKind.text.rawValue
    /// Texto plano (texto, enlace, color o rutas legibles).
    var text: String?
    @Attribute(.externalStorage) var rtfData: Data?
    @Attribute(.externalStorage) var imageData: Data?
    var imageUTType: String?
    @Attribute(.externalStorage) var thumbnailData: Data?
    var imageWidth: Int = 0
    var imageHeight: Int = 0
    /// Rutas de archivo separadas por salto de línea.
    var filePathsRaw: String?
    var colorHex: String?
    var sourceBundleID: String?
    var sourceAppName: String?
    var isPinned: Bool = false
    var contentHash: String = ""
    var copyCount: Int = 1

    init(kind: ClipKind, contentHash: String) {
        self.kindRaw = kind.rawValue
        self.contentHash = contentHash
    }

    var kind: ClipKind {
        get { ClipKind(rawValue: kindRaw) ?? .text }
        set { kindRaw = newValue.rawValue }
    }

    var filePaths: [String] {
        get { filePathsRaw?.split(separator: "\n").map(String.init) ?? [] }
        set { filePathsRaw = newValue.joined(separator: "\n") }
    }

    var fileURLs: [URL] { filePaths.map { URL(fileURLWithPath: $0) } }

    var url: URL? {
        guard kind == .link, let text else { return nil }
        return URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Texto usado para búsqueda.
    var searchableText: String {
        var parts: [String] = []
        if let text { parts.append(text) }
        if kind == .file { parts.append(contentsOf: filePaths.map { ($0 as NSString).lastPathComponent }) }
        if let sourceAppName { parts.append(sourceAppName) }
        if kind == .image { parts.append("imagen") }
        return parts.joined(separator: " ")
    }

    /// Título corto para menús.
    var menuTitle: String {
        switch kind {
        case .image: return "Imagen \(imageWidth)×\(imageHeight)"
        case .file:
            let names = filePaths.map { ($0 as NSString).lastPathComponent }
            return names.count > 1 ? "\(names[0]) y \(names.count - 1) más" : (names.first ?? "Archivo")
        default:
            let single = (text ?? "")
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return single.count > 48 ? String(single.prefix(48)) + "…" : single
        }
    }
}
