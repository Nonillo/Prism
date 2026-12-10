import Foundation

/// Process-wide access to the history cipher plus decrypted in-memory caches.
///
/// Payloads are decrypted lazily and cached by item id, so search and list rendering work on
/// plaintext in memory while only ciphertext is written to disk.
final class Vault {
    static let shared = Vault()

    /// nil when the Keychain key couldn't be loaded; history then runs in memory only.
    private(set) var cipher: PayloadCipher?
    private(set) var keyError: String?

    private var payloads: [UUID: ClipPayload] = [:]
    private var thumbnails: [UUID: Data] = [:]
    private var strings: [Data: String] = [:]

    private init() {
        #if PRISM_DEMO
        // Demo builds never touch the Keychain: an ephemeral key for the in-memory store.
        cipher = PayloadCipher(key: PayloadCipher.randomKey())
        #else
        do {
            cipher = PayloadCipher(key: try KeychainKey.loadOrCreate(service: AppEnvironment.keychainService))
        } catch {
            keyError = String(describing: error)
            NSLog("Prism: could not load the encryption key from the Keychain: \(error)")
        }
        #endif
    }

    /// Ephemeral key used when the Keychain is unavailable (in-memory history only).
    private lazy var fallbackCipher = PayloadCipher(key: PayloadCipher.randomKey())
    private var activeCipher: PayloadCipher { cipher ?? fallbackCipher }

    // MARK: Sealing

    func seal(_ data: Data?) -> Data? {
        guard let data else { return nil }
        do { return try activeCipher.seal(data) } catch {
            NSLog("Prism: encryption failed: \(error)")
            return nil
        }
    }

    func open(_ sealed: Data?) -> Data? {
        guard let sealed else { return nil }
        return try? activeCipher.open(sealed)
    }

    func seal(string: String) -> Data? { seal(Data(string.utf8)) }

    /// Decrypted string for a sealed blob, cached by the blob itself (used for snippets).
    func string(_ sealed: Data?) -> String? {
        guard let sealed else { return nil }
        if let cached = strings[sealed] { return cached }
        guard let data = open(sealed) else { return nil }
        let value = String(decoding: data, as: UTF8.self)
        if strings.count > 2_000 { strings.removeAll() }
        strings[sealed] = value
        return value
    }

    func contentHash(_ domain: String, _ data: Data) -> String { activeCipher.contentHash(domain, data) }
    func contentHash(_ domain: String, _ string: String) -> String { contentHash(domain, Data(string.utf8)) }

    // MARK: Clip caches

    func payload(for item: ClipItem) -> ClipPayload {
        if let cached = payloads[item.id] { return cached }
        let payload: ClipPayload
        if let sealed = item.sealedPayload, let data = open(sealed), let decoded = try? ClipPayload.decode(data) {
            payload = decoded
        } else {
            payload = item.legacyPayload
        }
        payloads[item.id] = payload
        return payload
    }

    func thumbnail(for item: ClipItem) -> Data? {
        if let cached = thumbnails[item.id] { return cached }
        guard let data = open(item.sealedThumbnail) ?? item.legacyThumbnail else { return nil }
        thumbnails[item.id] = data
        return data
    }

    func store(_ payload: ClipPayload, thumbnail: Data?, for id: UUID) {
        payloads[id] = payload
        thumbnails[id] = thumbnail
    }

    func forget(_ id: UUID) {
        payloads[id] = nil
        thumbnails[id] = nil
    }
}

/// Paths and identifiers that tests can redirect, so test runs never touch the user's
/// real history, preferences or Keychain item:
/// `PRISM_DATA_DIR`, `PRISM_KEYCHAIN_SERVICE`, `PRISM_DEFAULTS_SUITE`.
enum AppEnvironment {
    private static let env = ProcessInfo.processInfo.environment

    static var dataDirectory: URL {
        if let custom = env["PRISM_DATA_DIR"], !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        return URL.applicationSupportDirectory.appending(path: "Prism", directoryHint: .isDirectory)
    }

    static var keychainService: String {
        env["PRISM_KEYCHAIN_SERVICE"].flatMap { $0.isEmpty ? nil : $0 } ?? "dev.local.prism"
    }

    static let defaults: UserDefaults = {
        #if PRISM_DEMO
        // Demo builds use their own throwaway preferences, reset at every launch.
        let suite = "dev.local.prism.demo.prefs"
        UserDefaults.standard.removePersistentDomain(forName: suite)
        if let demo = UserDefaults(suiteName: suite) { return demo }
        #endif
        if let suite = env["PRISM_DEFAULTS_SUITE"], !suite.isEmpty, let custom = UserDefaults(suiteName: suite) {
            return custom
        }
        return .standard
    }()
}
