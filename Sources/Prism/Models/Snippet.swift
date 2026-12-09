import Foundation
import SwiftData

@Model
final class SnippetFolder {
    var id: UUID = UUID()
    var name: String = "Carpeta"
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

@Model
final class Snippet {
    var id: UUID = UUID()
    var title: String = ""
    var content: String = ""
    var order: Int = 0
    var createdAt: Date = Date.now
    var folder: SnippetFolder?

    init(title: String, content: String, order: Int = 0) {
        self.title = title
        self.content = content
        self.order = order
    }
}
