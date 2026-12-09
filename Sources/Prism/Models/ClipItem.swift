import Foundation
import SwiftData

/// A clipboard history item.
///
/// Content (text, RTF, image bytes, thumbnail, file paths, color) is stored encrypted
/// (`sealed*`, AES-GCM, see `Vault`). Only non-sensitive metadata is kept in clear:
/// kind, dates, source app, pinned/sensitive flags, sizes and a keyed (HMAC) content hash.
@Model
final class ClipItem {
    var id: UUID = UUID()
    /// Last time it was copied (determines ordering).
    var lastUsedAt: Date = Date.now
    var createdAt: Date = Date.now
    var kindRaw: String = ClipKind.text.rawValue
    var imageUTType: String?
    var imageWidth: Int = 0
    var imageHeight: Int = 0
    var sourceBundleID: String?
    var sourceAppName: String?
    var isPinned: Bool = false
    /// HMAC-SHA256 of the content (keyed, so it reveals nothing without the key).
    var contentHash: String = ""
    var copyCount: Int = 1
    /// Plaintext size in bytes (text + RTF + image).
    var byteSize: Int = 0
    /// Contains a token, key, password or card number (see `SensitiveDataDetector`).
    var isSensitive: Bool = false
    /// When an existing item was flagged during the upgrade migration: its auto-delete
    /// countdown starts here instead of at `lastUsedAt`, so upgrading never deletes old items at once.
    var sensitiveSince: Date?

    /// When an unpinned sensitive item is deleted automatically.
    func sensitiveExpiry(minutes: Int) -> Date {
        max(lastUsedAt, sensitiveSince ?? lastUsedAt).addingTimeInterval(Double(minutes) * 60)
    }

    // MARK: Encrypted content
    @Attribute(.externalStorage) var sealedPayload: Data?
    @Attribute(.externalStorage) var sealedImage: Data?
    @Attribute(.externalStorage) var sealedThumbnail: Data?

    // MARK: Legacy plaintext columns (v1.0.0); migrated to `sealed*` and cleared on launch.
    @Attribute(originalName: "text") var legacyText: String?
    @Attribute(.externalStorage, originalName: "rtfData") var legacyRTF: Data?
    @Attribute(.externalStorage, originalName: "imageData") var legacyImage: Data?
    @Attribute(.externalStorage, originalName: "thumbnailData") var legacyThumbnail: Data?
    @Attribute(originalName: "filePathsRaw") var legacyFilePaths: String?
    @Attribute(originalName: "colorHex") var legacyColorHex: String?

    init(kind: ClipKind, contentHash: String) {
        self.kindRaw = kind.rawValue
        self.contentHash = contentHash
    }

    var kind: ClipKind {
        get { ClipKind(rawValue: kindRaw) ?? .text }
        set { kindRaw = newValue.rawValue }
    }

    var hasLegacyContent: Bool {
        legacyText != nil || legacyRTF != nil || legacyImage != nil || legacyThumbnail != nil
            || legacyFilePaths != nil || legacyColorHex != nil
    }

    var legacyPayload: ClipPayload {
        ClipPayload(text: legacyText, rtfData: legacyRTF,
                    filePaths: legacyFilePaths?.split(separator: "\n").map(String.init) ?? [],
                    colorHex: legacyColorHex)
    }

    // MARK: Decrypted accessors (cached in memory by `Vault`)
    // (Main-actor only: `Vault` and its caches live on the main actor.)

    @MainActor var payload: ClipPayload { Vault.shared.payload(for: self) }
    @MainActor var text: String? { payload.text }
    @MainActor var rtfData: Data? { payload.rtfData }
    @MainActor var filePaths: [String] { payload.filePaths }
    @MainActor var colorHex: String? { payload.colorHex }
    @MainActor var thumbnailData: Data? { Vault.shared.thumbnail(for: self) }
    /// Full image bytes, decrypted on demand (not cached).
    @MainActor var imageData: Data? { Vault.shared.open(sealedImage) ?? legacyImage }

    @MainActor var fileURLs: [URL] { filePaths.map { URL(fileURLWithPath: $0) } }

    @MainActor var url: URL? {
        guard kind == .link, let text else { return nil }
        return URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Encrypts and stores the content, replacing any legacy plaintext.
    @MainActor func seal(_ payload: ClipPayload, image: Data?, thumbnail: Data?) {
        let vault = Vault.shared
        sealedPayload = (try? payload.encoded()).flatMap { vault.seal($0) }
        sealedImage = vault.seal(image)
        sealedThumbnail = vault.seal(thumbnail)
        byteSize = payload.byteCount + (image?.count ?? 0)
        legacyText = nil
        legacyRTF = nil
        legacyImage = nil
        legacyThumbnail = nil
        legacyFilePaths = nil
        legacyColorHex = nil
        vault.store(payload, thumbnail: thumbnail, for: id)
    }

    /// Plain text with secrets masked when the item is sensitive.
    @MainActor var displayText: String? {
        guard let text else { return nil }
        return isSensitive ? SensitiveDataDetector.masked(text) : text
    }

    /// Text used for searching (masked for sensitive items, so secrets can't be searched for).
    @MainActor var searchableText: String {
        var parts: [String] = []
        if let displayText { parts.append(displayText) }
        if kind == .file { parts.append(contentsOf: filePaths.map { ($0 as NSString).lastPathComponent }) }
        if let sourceAppName { parts.append(sourceAppName) }
        if kind == .image { parts.append(String(localized: "image")) }
        return parts.joined(separator: " ")
    }

    /// Short title for menus.
    @MainActor var menuTitle: String {
        switch kind {
        case .image: return String(localized: "Image \(imageWidth)×\(imageHeight)")
        case .file:
            let names = filePaths.map { ($0 as NSString).lastPathComponent }
            return names.count > 1
                ? String(localized: "\(names[0]) and \(names.count - 1) more")
                : (names.first ?? String(localized: "File"))
        default:
            let single = (displayText ?? "")
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return single.count > 48 ? String(single.prefix(48)) + "…" : single
        }
    }

    /// Whether pasting as plain text differs from a normal paste.
    var supportsPlainText: Bool { kind == .richText || kind == .link || kind == .text || kind == .color }
}
