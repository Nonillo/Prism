import Foundation
import SwiftData

@Model
final class SnippetFolder {
    var id: UUID = UUID()
    var name: String = "Folder"
    var symbol: String = "folder"
    var order: Int = 0
    @Relationship(deleteRule: .cascade, inverse: \Snippet.folder)
    var snippets: [Snippet] = []

    init(name: String, symbol: String = "folder", order: Int = 0) {
        self.name = name
        self.symbol = symbol
        self.order = order
    }

    var sortedSnippets: [Snippet] {
        snippets.sorted { $0.order == $1.order ? $0.createdAt < $1.createdAt : $0.order < $1.order }
    }
}

/// A saved text. Title and content are stored encrypted, like history items.
@Model
final class Snippet {
    var id: UUID = UUID()
    var order: Int = 0
    var createdAt: Date = Date.now
    var folder: SnippetFolder?

    var sealedTitle: Data?
    var sealedContent: Data?
    // Legacy plaintext columns (v1.0.0); migrated and cleared on launch.
    @Attribute(originalName: "title") var legacyTitle: String = ""
    @Attribute(originalName: "content") var legacyContent: String = ""

    @MainActor
    init(title: String, content: String, order: Int = 0) {
        self.order = order
        self.title = title
        self.content = content
    }

    @MainActor var title: String {
        get { Vault.shared.string(sealedTitle) ?? legacyTitle }
        set { sealedTitle = Vault.shared.seal(string: newValue); legacyTitle = "" }
    }

    @MainActor var content: String {
        get { Vault.shared.string(sealedContent) ?? legacyContent }
        set { sealedContent = Vault.shared.seal(string: newValue); legacyContent = "" }
    }

    var hasLegacyContent: Bool {
        (sealedTitle == nil && !legacyTitle.isEmpty) || (sealedContent == nil && !legacyContent.isEmpty)
    }

    @MainActor func migrateLegacyContent() {
        let plainTitle = legacyTitle, plainContent = legacyContent
        title = plainTitle
        content = plainContent
    }
}
