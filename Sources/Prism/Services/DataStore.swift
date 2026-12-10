import Foundation
import SwiftData
import Observation
import SQLite3

/// SwiftData container plus history and snippet operations.
@Observable
final class DataStore {
    static let shared = DataStore()

    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    /// False when the store couldn't be opened or the encryption key is unavailable.
    private(set) var isPersistent = true

    /// History, most recent first.
    private(set) var items: [ClipItem] = []
    private(set) var folders: [SnippetFolder] = []
    /// Bumped on every snippet change so views refresh.
    private(set) var snippetRevision = 0

    @ObservationIgnored private var expiryTimer: Timer?

    private init() {
        let schema = Schema([ClipItem.self, SnippetFolder.self, Snippet.self])
        let dir = AppEnvironment.dataDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let storeURL = dir.appending(path: "Prism.store")
        let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        #if PRISM_DEMO
        // Demo builds keep a fictional history in memory and never open the real store.
        // swiftlint:disable:next force_try
        container = try! ModelContainer(for: schema, configurations: [memory])
        context.autosaveEnabled = true
        reloadItems()
        reloadFolders()
        seedSnippetsIfNeeded()
        #else
        if Vault.shared.cipher == nil {
            // Without the Keychain key nothing can be read or written safely: keep history in memory.
            NSLog("Prism: encryption key unavailable; history is kept in memory only this session.")
            isPersistent = false
            // swiftlint:disable:next force_try
            container = try! ModelContainer(for: schema, configurations: [memory])
        } else {
            do {
                if Self.migrateLegacyPlaintext(schema: schema, storeURL: storeURL) {
                    Self.compact(storeURL)
                }
                container = try ModelContainer(for: schema,
                                               configurations: [ModelConfiguration(schema: schema, url: storeURL)])
            } catch {
                NSLog("Prism: could not open the persistent store (\(error)); falling back to memory.")
                isPersistent = false
                // swiftlint:disable:next force_try
                container = try! ModelContainer(for: schema, configurations: [memory])
            }
        }
        context.autosaveEnabled = true
        reloadItems()
        reloadFolders()
        seedSnippetsIfNeeded()
        purgeExpiredSensitiveItems()
        let timer = Timer(timeInterval: 30, repeats: true) { _ in
            MainActor.assumeIsolated { DataStore.shared.purgeExpiredSensitiveItems() }
        }
        RunLoop.main.add(timer, forMode: .common)
        expiryTimer = timer
        #endif
    }

    // MARK: - Encryption migration

    /// Encrypts v1.0.0 plaintext items and snippets in place. Runs in its own container so the
    /// store can be compacted afterwards. Returns whether anything was migrated.
    private static func migrateLegacyPlaintext(schema: Schema, storeURL: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: storeURL.path) else { return false }
        var migrated = 0
        do {
            let container = try ModelContainer(for: schema,
                                               configurations: [ModelConfiguration(schema: schema, url: storeURL)])
            let context = ModelContext(container)
            let vault = Vault.shared
            for item in try context.fetch(FetchDescriptor<ClipItem>()) where item.hasLegacyContent {
                let payload = item.legacyPayload
                let image = item.legacyImage
                let thumbnail = item.legacyThumbnail
                item.contentHash = Self.hash(kind: item.kind, payload: payload, image: image)
                if !item.isSensitive, payload.text.map(SensitiveDataDetector.containsSensitiveData) == true {
                    item.isSensitive = true
                    item.sensitiveSince = .now
                }
                item.seal(payload, image: image, thumbnail: thumbnail)
                vault.forget(item.id)
                migrated += 1
            }
            for snippet in try context.fetch(FetchDescriptor<Snippet>()) where snippet.hasLegacyContent {
                snippet.migrateLegacyContent()
                migrated += 1
            }
            if migrated > 0 { try context.save() }
        } catch {
            NSLog("Prism: encryption migration failed: \(error)")
        }
        if migrated > 0 { NSLog("Prism: encrypted \(migrated) existing items at rest.") }
        return migrated > 0
    }

    /// Checkpoints the WAL and VACUUMs the store so freed pages no longer hold the old plaintext.
    private static func compact(_ storeURL: URL) {
        var db: OpaquePointer?
        guard sqlite3_open_v2(storeURL.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            sqlite3_close(db)
            return
        }
        defer { sqlite3_close(db) }
        for statement in ["PRAGMA wal_checkpoint(TRUNCATE);", "VACUUM;", "PRAGMA wal_checkpoint(TRUNCATE);"] {
            if sqlite3_exec(db, statement, nil, nil, nil) != SQLITE_OK {
                NSLog("Prism: \(statement) failed: \(String(cString: sqlite3_errmsg(db)))")
            }
        }
    }

    /// Keyed hash used to detect duplicates (same domains as `ClipboardMonitor`).
    static func hash(kind: ClipKind, payload: ClipPayload, image: Data?) -> String {
        let vault = Vault.shared
        switch kind {
        case .file: return vault.contentHash("file", payload.filePaths.joined(separator: "\n"))
        case .image: return vault.contentHash("image", image ?? Data())
        case .color: return vault.contentHash("color", payload.colorHex ?? "")
        case .link: return vault.contentHash("link", payload.text ?? "")
        case .text, .richText: return vault.contentHash("text", payload.text ?? "")
        }
    }

    // MARK: - History

    func reloadItems() {
        let descriptor = FetchDescriptor<ClipItem>(sortBy: [SortDescriptor(\.lastUsedAt, order: .reverse)])
        items = (try? context.fetch(descriptor)) ?? []
    }

    /// Inserts a new item or, if it already exists (same hash), moves it to the top.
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
            item.imageUTType = capture.imageUTType
            item.imageWidth = capture.imageSize.width
            item.imageHeight = capture.imageSize.height
            item.isSensitive = capture.isSensitive
            item.seal(ClipPayload(text: capture.text, rtfData: capture.rtfData,
                                  filePaths: capture.filePaths, colorHex: capture.colorHex),
                      image: capture.imageData, thumbnail: capture.thumbnailData)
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
        Vault.shared.forget(item.id)
        context.delete(item)
        save()
        reloadItems()
    }

    /// Clears the history, keeping pinned items.
    func clearHistory() {
        for item in items where !item.isPinned {
            Vault.shared.forget(item.id)
            context.delete(item)
        }
        save()
        reloadItems()
    }

    /// Deletes unpinned sensitive items older than the configured lifetime.
    func purgeExpiredSensitiveItems(now: Date = .now) {
        let minutes = Preferences.shared.sensitiveExpiryMinutes
        guard minutes > 0, Preferences.shared.detectSensitiveData else { return }
        let expired = items.filter { $0.isSensitive && !$0.isPinned && $0.sensitiveExpiry(minutes: minutes) <= now }
        guard !expired.isEmpty else { return }
        for item in expired {
            Vault.shared.forget(item.id)
            context.delete(item)
        }
        save()
        reloadItems()
    }

    func enforceLimit() {
        let limit = max(10, Preferences.shared.historyLimit)
        let unpinned = items.filter { !$0.isPinned }
        guard unpinned.count > limit else { return }
        for item in unpinned.dropFirst(limit) {
            Vault.shared.forget(item.id)
            context.delete(item)
        }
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
    func addFolder(name: String = String(localized: "New folder")) -> SnippetFolder {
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
        let snippet = Snippet(title: String(localized: "New snippet"), content: "",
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
        let defaults = AppEnvironment.defaults
        guard folders.isEmpty, !defaults.bool(forKey: "seededSnippets") else { return }
        defaults.set(true, forKey: "seededSnippets")
        // Sample snippets are created once, in the UI language active at first launch.
        let general = SnippetFolder(name: String(localized: "General"),
                                    symbol: "star", order: 0)
        context.insert(general)
        let samples = [
            (String(localized: "Greeting", comment: "Sample snippet title"),
             String(localized: "Hi! Thanks for reaching out. I'll get back to you as soon as I can.",
                    comment: "Sample snippet content")),
            (String(localized: "Email signature", comment: "Sample snippet title"),
             String(localized: "Best regards,\n—\nYour name\nYour role · Your company", comment: "Sample snippet content")),
            (String(localized: "Address", comment: "Sample snippet title"),
             String(localized: "123 Example Street, Springfield 12345", comment: "Sample snippet content"))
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
        do { try context.save() } catch { NSLog("Prism: failed to save: \(error)") }
    }
}
