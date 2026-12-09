import Foundation
import SwiftData
import Observation

/// Contenedor de SwiftData y operaciones sobre historial y snippets.
@Observable
final class DataStore {
    static let shared = DataStore()

    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    /// Historial ordenado (más reciente primero).
    private(set) var items: [ClipItem] = []
    private(set) var folders: [SnippetFolder] = []
    /// Se incrementa con cada cambio en snippets para refrescar vistas.
    private(set) var snippetRevision = 0

    private init() {
        let schema = Schema([ClipItem.self, SnippetFolder.self, Snippet.self])
        let dir = URL.applicationSupportDirectory.appending(path: "Prism", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let config = ModelConfiguration(schema: schema, url: dir.appending(path: "Prism.store"))
        do {
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            NSLog("Prism: no se pudo abrir el almacén persistente (\(error)); usando memoria.")
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            // swiftlint:disable:next force_try
            container = try! ModelContainer(for: schema, configurations: [memory])
        }
        context.autosaveEnabled = true
        reloadItems()
        reloadFolders()
        seedSnippetsIfNeeded()
    }

    // MARK: - Historial

    func reloadItems() {
        let descriptor = FetchDescriptor<ClipItem>(sortBy: [SortDescriptor(\.lastUsedAt, order: .reverse)])
        items = (try? context.fetch(descriptor)) ?? []
    }

    /// Inserta un elemento nuevo o, si ya existe (mismo hash), lo mueve arriba.
    func record(_ capture: CapturedClip) {
        if let existing = items.first(where: { $0.contentHash == capture.hash }) {
            existing.lastUsedAt = .now
            existing.copyCount += 1
            if let bundle = capture.sourceBundleID {
                existing.sourceBundleID = bundle
                existing.sourceAppName = capture.sourceAppName
            }
        } else {
            let item = ClipItem(kind: capture.kind, contentHash: capture.hash)
            item.text = capture.text
            item.rtfData = capture.rtfData
            item.imageData = capture.imageData
            item.imageUTType = capture.imageUTType
            item.thumbnailData = capture.thumbnailData
            item.imageWidth = capture.imageSize.width
            item.imageHeight = capture.imageSize.height
            item.filePaths = capture.filePaths
            if capture.filePaths.isEmpty { item.filePathsRaw = nil }
            item.colorHex = capture.colorHex
            item.sourceBundleID = capture.sourceBundleID
            item.sourceAppName = capture.sourceAppName
            context.insert(item)
        }
        save()
        reloadItems()
        enforceLimit()
    }

    func touch(_ item: ClipItem) {
        item.lastUsedAt = .now
        save()
        reloadItems()
    }

    func togglePin(_ item: ClipItem) {
        item.isPinned.toggle()
        save()
        reloadItems()
        enforceLimit()
    }

    func delete(_ item: ClipItem) {
        context.delete(item)
        save()
        reloadItems()
    }

    /// Borra el historial conservando los elementos fijados.
    func clearHistory() {
        for item in items where !item.isPinned { context.delete(item) }
        save()
        reloadItems()
    }

    func enforceLimit() {
        let limit = max(10, Preferences.shared.historyLimit)
        let unpinned = items.filter { !$0.isPinned }
        guard unpinned.count > limit else { return }
        for item in unpinned.dropFirst(limit) { context.delete(item) }
        save()
        reloadItems()
    }

    // MARK: - Snippets

    func reloadFolders() {
        let descriptor = FetchDescriptor<SnippetFolder>(sortBy: [SortDescriptor(\.order), SortDescriptor(\.name)])
        folders = (try? context.fetch(descriptor)) ?? []
        snippetRevision += 1
    }

    @discardableResult
    func addFolder(name: String = "Nueva carpeta") -> SnippetFolder {
        let folder = SnippetFolder(name: name, order: (folders.map(\.order).max() ?? -1) + 1)
        context.insert(folder)
        save()
        reloadFolders()
        return folder
    }

    func deleteFolder(_ folder: SnippetFolder) {
        context.delete(folder)
        save()
        reloadFolders()
    }

    @discardableResult
    func addSnippet(to folder: SnippetFolder) -> Snippet {
        let snippet = Snippet(title: "Nuevo snippet", content: "",
                              order: (folder.snippets.map(\.order).max() ?? -1) + 1)
        context.insert(snippet)
        snippet.folder = folder
        save()
        reloadFolders()
        return snippet
    }

    func deleteSnippet(_ snippet: Snippet) {
        context.delete(snippet)
        save()
        reloadFolders()
    }

    func snippetsChanged() {
        save()
        snippetRevision += 1
    }

    private func seedSnippetsIfNeeded() {
        guard folders.isEmpty, !UserDefaults.standard.bool(forKey: "seededSnippets") else { return }
        UserDefaults.standard.set(true, forKey: "seededSnippets")
        let general = SnippetFolder(name: "General", symbol: "star", order: 0)
        context.insert(general)
        let samples = [
            ("Saludo", "¡Hola! Gracias por escribir. Te respondo en cuanto pueda."),
            ("Firma de correo", "Un saludo,\n—\nTu nombre\nTu puesto · Tu empresa"),
            ("Dirección", "Calle Ejemplo 123, 28001 Madrid")
        ]
        for (index, sample) in samples.enumerated() {
            let snippet = Snippet(title: sample.0, content: sample.1, order: index)
            context.insert(snippet)
            snippet.folder = general
        }
        save()
        reloadFolders()
    }

    func save() {
        do { try context.save() } catch { NSLog("Prism: error al guardar: \(error)") }
    }
}
