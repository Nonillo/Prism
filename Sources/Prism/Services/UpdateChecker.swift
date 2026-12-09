import AppKit
import Observation

/// Manual update check against a JSON document published at a URL.
///
/// Two formats are accepted (detected automatically, see README):
/// - Custom: `{ "version": "1.1.0", "url": "https://…/Prism-1.1.0.dmg", "notes": "What's new…" }`
/// - GitHub API `releases/latest`: `tag_name`, `html_url`, `body`, `assets[].browser_download_url`.
///
/// Only active when `PrismUpdateFeedURL` (Info.plist) contains a URL.
@Observable
final class UpdateChecker {
    static let shared = UpdateChecker()

    /// Custom format.
    struct Feed: Decodable {
        let version: String
        let url: String
        let notes: String?
    }

    /// Response of `GET /repos/{owner}/{repo}/releases/latest`.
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

    /// Normalized info about the latest published version.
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
                state = .failed(String(localized: "The update feed is not in the expected format."))
                return
            }
            if Self.compare(latest.version, Self.currentVersion) == .orderedDescending {
                state = .available(version: latest.version, url: latest.url, notes: latest.notes)
            } else {
                state = .upToDate
            }
        } catch let error as URLError where error.code == .notConnectedToInternet {
            state = .failed(String(localized: "No internet connection."))
        } catch {
            state = .failed(String(localized: "Couldn’t check for updates: \(error.localizedDescription)"))
        }
    }

    /// Detects the format (GitHub or custom) and normalizes it.
    static func parse(_ data: Data) -> LatestRelease? {
        let decoder = JSONDecoder()
        if let release = try? decoder.decode(GitHubRelease.self, from: data) {
            let version = release.tag_name.hasPrefix("v") || release.tag_name.hasPrefix("V")
                ? String(release.tag_name.dropFirst()) : release.tag_name
            // Prefer the attached DMG; otherwise fall back to the release page.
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
            return String(localized: "No version has been published yet.")
        case 403, 429:
            if response.value(forHTTPHeaderField: "X-RateLimit-Remaining") == "0" || response.statusCode == 429 {
                return String(localized: "GitHub is rate-limiting requests. Try again in a while.")
            }
            return String(localized: "The server refused the request (\(response.statusCode)).")
        default:
            return String(localized: "The server responded with \(response.statusCode).")
        }
    }

    /// Compares numeric versions like "1.2.10" component by component.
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
