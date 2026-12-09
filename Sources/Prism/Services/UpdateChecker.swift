import AppKit
import Observation

/// Comprobación manual de actualizaciones a partir de un JSON publicado en una URL.
///
/// Acepta dos formatos (se detectan automáticamente, ver README):
/// - Propio: `{ "version": "1.1.0", "url": "https://…/Prism-1.1.0.dmg", "notes": "Novedades…" }`
/// - API de GitHub `releases/latest`: `tag_name`, `html_url`, `body`, `assets[].browser_download_url`.
///
/// Solo está activa si `PrismUpdateFeedURL` (Info.plist) contiene una URL.
@Observable
final class UpdateChecker {
    static let shared = UpdateChecker()

    /// Formato propio.
    struct Feed: Decodable {
        let version: String
        let url: String
        let notes: String?
    }

    /// Respuesta de `GET /repos/{owner}/{repo}/releases/latest`.
    struct GitHubRelease: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
        }
        let tag_name: String
        let html_url: String
        let body: String?
        let assets: [Asset]?
    }

    /// Información normalizada de la última versión publicada.
    struct LatestRelease: Equatable {
        let version: String
        let url: URL
        let notes: String?
    }

    enum State {
        case idle
        case checking
        case upToDate
        case available(version: String, url: URL, notes: String?)
        case failed(String)
    }

    private(set) var state: State = .idle

    private init() {}

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    static var feedURL: URL? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "PrismUpdateFeedURL") as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed), url.scheme != nil else { return nil }
        return url
    }

    static var isConfigured: Bool { feedURL != nil }

    func check() async {
        guard let feedURL = Self.feedURL else { return }
        state = .checking
        do {
            var request = URLRequest(url: feedURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 15
            request.setValue("Prism/\(Self.currentVersion)", forHTTPHeaderField: "User-Agent")
            request.setValue("application/vnd.github+json, application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                state = .failed(Self.message(for: http))
                return
            }
            guard let latest = Self.parse(data) else {
                state = .failed("El archivo de actualizaciones no tiene el formato esperado.")
                return
            }
            if Self.compare(latest.version, Self.currentVersion) == .orderedDescending {
                state = .available(version: latest.version, url: latest.url, notes: latest.notes)
            } else {
                state = .upToDate
            }
        } catch let error as URLError where error.code == .notConnectedToInternet {
            state = .failed("Sin conexión a Internet.")
        } catch {
            state = .failed("No se pudo comprobar: \(error.localizedDescription)")
        }
    }

    /// Detecta el formato (GitHub o propio) y normaliza.
    static func parse(_ data: Data) -> LatestRelease? {
        let decoder = JSONDecoder()
        if let release = try? decoder.decode(GitHubRelease.self, from: data) {
            let version = release.tag_name.hasPrefix("v") || release.tag_name.hasPrefix("V")
                ? String(release.tag_name.dropFirst()) : release.tag_name
            // Preferimos el DMG adjunto; si no hay, la página de la release.
            let dmg = release.assets?.first { $0.name.lowercased().hasSuffix(".dmg") }
            guard let url = URL(string: dmg?.browser_download_url ?? release.html_url) else { return nil }
            return LatestRelease(version: version, url: url, notes: release.body)
        }
        if let feed = try? decoder.decode(Feed.self, from: data), let url = URL(string: feed.url) {
            return LatestRelease(version: feed.version, url: url, notes: feed.notes)
        }
        return nil
    }

    private static func message(for response: HTTPURLResponse) -> String {
        switch response.statusCode {
        case 404:
            return "Todavía no hay ninguna versión publicada."
        case 403, 429:
            if response.value(forHTTPHeaderField: "X-RateLimit-Remaining") == "0" || response.statusCode == 429 {
                return "GitHub ha limitado las consultas. Inténtalo de nuevo en un rato."
            }
            return "El servidor rechazó la consulta (\(response.statusCode))."
        default:
            return "El servidor respondió \(response.statusCode)."
        }
    }

    /// Compara versiones numéricas tipo "1.2.10" componente a componente.
    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        func parts(_ s: String) -> [Int] {
            s.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        }
        let a = parts(lhs), b = parts(rhs)
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
            if x != y { return x < y ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }
}
