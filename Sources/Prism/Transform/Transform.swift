import Foundation

/// Pure text transforms behind the quick actions (⌘K). Strings in, strings out: no AppKit,
/// no pasteboard, no store, so every function is unit-tested in isolation.
nonisolated enum Transform {

    // MARK: - Case

    static func uppercase(_ s: String) -> String { s.uppercased() }
    static func lowercase(_ s: String) -> String { s.lowercased() }

    /// "hello wORLD-example" → "Hello World-Example" (each word capitalized, rest lowercased).
    static func titleCase(_ s: String) -> String { s.capitalized }

    /// "Hello world_example" → "helloWorldExample".
    static func camelCase(_ s: String) -> String {
        let words = words(in: s)
        guard let first = words.first else { return "" }
        return first.lowercased() + words.dropFirst().map { $0.lowercased().capitalizedFirst }.joined()
    }

    /// "Hello worldExample" → "hello_world_example".
    static func snakeCase(_ s: String) -> String { words(in: s).map { $0.lowercased() }.joined(separator: "_") }

    /// "Hello worldExample" → "hello-world-example".
    static func kebabCase(_ s: String) -> String { words(in: s).map { $0.lowercased() }.joined(separator: "-") }

    /// Splits on anything that isn't a letter or digit, and on camelCase / acronym boundaries
    /// ("parseHTTPResponse2xx" → parse, HTTP, Response2xx).
    static func words(in s: String) -> [String] {
        var words: [String] = []
        var current: [Character] = []
        func flush() { if !current.isEmpty { words.append(String(current)); current.removeAll() } }
        let chars = Array(s)
        for (i, c) in chars.enumerated() {
            guard c.isLetter || c.isNumber else { flush(); continue }
            if let prev = current.last {
                let next = i + 1 < chars.count ? chars[i + 1] : nil
                let lowerToUpper = (prev.isLowercase || prev.isNumber) && c.isUppercase
                let acronymEnd = prev.isUppercase && c.isUppercase && (next?.isLowercase ?? false)
                if lowerToUpper || acronymEnd { flush() }
            }
            current.append(c)
        }
        flush()
        return words
    }

    // MARK: - Whitespace and lines

    static func trimWhitespace(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Collapses every run of spaces, tabs and line breaks into a single space, on one line.
    static func singleLine(_ s: String) -> String {
        s.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
    }

    static func lines(_ s: String) -> [String] {
        s.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
    }

    /// Sorts lines with a localized, case-insensitive, numeric-aware comparison.
    static func sortLines(_ s: String) -> String {
        lines(s).sorted { $0.localizedStandardCompare($1) == .orderedAscending }.joined(separator: "\n")
    }

    /// Removes repeated lines, keeping the first occurrence and the original order.
    static func removeDuplicateLines(_ s: String) -> String {
        var seen = Set<String>()
        return lines(s).filter { seen.insert($0).inserted }.joined(separator: "\n")
    }

    struct Counts: Equatable, Sendable {
        var words: Int
        var characters: Int
        var lines: Int
    }

    static func counts(_ s: String) -> Counts {
        var words = 0
        s.enumerateSubstrings(in: s.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in
            words += 1
        }
        return Counts(words: words, characters: s.count, lines: s.isEmpty ? 0 : lines(s).count)
    }

    // MARK: - JSON

    /// True when `s` is a JSON object or array (not a bare string/number).
    static func isJSON(_ s: String) -> Bool {
        let trimmed = trimWhitespace(s)
        guard let first = trimmed.first, first == "{" || first == "[",
              let data = trimmed.data(using: .utf8) else { return false }
        return (try? JSONSerialization.jsonObject(with: data)) != nil
    }

    /// Re-indents with 2 spaces. Works on tokens, so key order and number literals
    /// (`1.10`, `1e3`) are kept exactly. nil if `s` isn't a JSON object/array.
    static func prettyJSON(_ s: String) -> String? {
        guard isJSON(s) else { return nil }
        var out = ""
        var depth = 0
        var inString = false
        var escaped = false
        let chars = Array(trimWhitespace(s))
        func newline() { out += "\n" + String(repeating: "  ", count: depth) }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if inString {
                out.append(c)
                if escaped { escaped = false } else if c == "\\" { escaped = true } else if c == "\"" { inString = false }
                i += 1
                continue
            }
            switch c {
            case "\"":
                inString = true
                out.append(c)
            case "{", "[":
                // Keep empty containers on one line: {} and [].
                var j = i + 1
                while j < chars.count, chars[j].isWhitespace || chars[j].isNewline { j += 1 }
                if j < chars.count, chars[j] == (c == "{" ? "}" : "]") {
                    out += String(c) + String(chars[j])
                    i = j
                } else {
                    out.append(c)
                    depth += 1
                    newline()
                }
            case "}", "]":
                depth -= 1
                newline()
                out.append(c)
            case ",":
                out.append(c)
                newline()
            case ":":
                out += ": "
            default:
                if !(c.isWhitespace || c.isNewline) { out.append(c) }
            }
            i += 1
        }
        return out
    }

    /// Removes all whitespace outside strings. nil if `s` isn't a JSON object/array.
    static func minifyJSON(_ s: String) -> String? {
        guard isJSON(s) else { return nil }
        var out = ""
        var inString = false
        var escaped = false
        for c in s {
            if inString {
                out.append(c)
                if escaped { escaped = false } else if c == "\\" { escaped = true } else if c == "\"" { inString = false }
            } else if c == "\"" {
                inString = true
                out.append(c)
            } else if !(c.isWhitespace || c.isNewline) {
                out.append(c)
            }
        }
        return out
    }

    // MARK: - Color

    struct RGB: Equatable, Sendable {
        var r: Int, g: Int, b: Int
    }

    /// Parses "#RGB", "#RRGGBB", "RRGGBB" or "0xRRGGBB".
    static func rgb(fromHex hex: String) -> RGB? {
        var clean = trimWhitespace(hex)
        if clean.hasPrefix("#") { clean.removeFirst() } else if clean.lowercased().hasPrefix("0x") { clean.removeFirst(2) }
        guard clean.allSatisfy(\.isHexDigit) else { return nil }
        if clean.count == 3 { clean = clean.map { "\($0)\($0)" }.joined() }
        guard clean.count == 6, let value = UInt32(clean, radix: 16) else { return nil }
        return RGB(r: Int(value >> 16 & 0xFF), g: Int(value >> 8 & 0xFF), b: Int(value & 0xFF))
    }

    static func hexString(_ c: RGB) -> String { String(format: "#%02X%02X%02X", c.r, c.g, c.b) }
    static func rgbFunction(_ c: RGB) -> String { "rgb(\(c.r), \(c.g), \(c.b))" }
    static func hexLiteral(_ c: RGB) -> String { String(format: "0x%02X%02X%02X", c.r, c.g, c.b) }

    static func swiftUIColor(_ c: RGB) -> String {
        func f(_ v: Int) -> String { String(format: "%.3f", Double(v) / 255) }
        return "Color(red: \(f(c.r)), green: \(f(c.g)), blue: \(f(c.b)))"
    }

    /// CSS `hsl()` with whole degrees and percentages.
    static func hslFunction(_ c: RGB) -> String {
        let r = Double(c.r) / 255, g = Double(c.g) / 255, b = Double(c.b) / 255
        let maxV = max(r, g, b), minV = min(r, g, b)
        let l = (maxV + minV) / 2
        var h = 0.0, s = 0.0
        let d = maxV - minV
        if d > 0 {
            s = l > 0.5 ? d / (2 - maxV - minV) : d / (maxV + minV)
            switch maxV {
            case r: h = (g - b) / d + (g < b ? 6 : 0)
            case g: h = (b - r) / d + 2
            default: h = (r - g) / d + 4
            }
            h *= 60
        }
        return "hsl(\(Int(h.rounded()) % 360), \(Int((s * 100).rounded()))%, \(Int((l * 100).rounded()))%)"
    }

    // MARK: - URL

    /// Query parameters that only exist to track clicks.
    static let trackingParameters: Set<String> = [
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "yclid", "twclid", "ttclid",
        "mc_eid", "mc_cid", "igshid", "igsh", "li_fat_id", "_hsenc", "_hsmi", "mkt_tok",
        "oly_anon_id", "oly_enc_id", "vero_id", "vero_conv", "rb_clickid", "s_cid", "_openstat"
    ]

    static func isTrackingParameter(_ name: String) -> Bool {
        let lower = name.lowercased()
        return lower.hasPrefix("utm_") || trackingParameters.contains(lower)
    }

    /// Removes `utm_*`, `fbclid`, `gclid`… keeping the other parameters (in order, with their
    /// original encoding) and the fragment. nil if `s` isn't a URL with a scheme and host.
    static func removeTrackingParameters(_ s: String) -> String? {
        guard var components = URLComponents(string: trimWhitespace(s)), components.host != nil else { return nil }
        guard let items = components.percentEncodedQueryItems else { return components.string }
        let kept = items.filter { !isTrackingParameter($0.name) }
        components.percentEncodedQueryItems = kept.isEmpty ? nil : kept
        return components.string
    }

    static func hasTrackingParameters(_ s: String) -> Bool {
        URLComponents(string: trimWhitespace(s))?.percentEncodedQueryItems?.contains { isTrackingParameter($0.name) } ?? false
    }

    /// "https://www.example.co.uk/path" → "example.co.uk".
    static func domain(_ s: String) -> String? {
        guard let host = URLComponents(string: trimWhitespace(s))?.host, !host.isEmpty else { return nil }
        return host.lowercased().hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    // MARK: - Encoding

    static func base64Encode(_ s: String) -> String { Data(s.utf8).base64EncodedString() }

    /// Accepts standard and URL-safe alphabets, missing padding and line breaks. nil unless
    /// the bytes are valid UTF-8 text.
    static func base64Decode(_ s: String) -> String? {
        var clean = s.filter { !($0.isWhitespace || $0.isNewline) }
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        guard !clean.isEmpty, clean.count % 4 != 1 else { return nil }
        clean += String(repeating: "=", count: (4 - clean.count % 4) % 4)
        guard let data = Data(base64Encoded: clean), !data.isEmpty,
              let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }

    /// Percent-encodes everything except RFC 3986 unreserved characters.
    static func urlEncode(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn: Unicode.Scalar(0)...Unicode.Scalar(127)))
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    /// nil if there's nothing to decode or the escapes are invalid.
    static func urlDecode(_ s: String) -> String? {
        guard s.contains("%"), let decoded = s.removingPercentEncoding, decoded != s else { return nil }
        return decoded
    }

    // MARK: - Files

    static func fileName(_ path: String) -> String { (path as NSString).lastPathComponent }
}

private extension String {
    nonisolated var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
