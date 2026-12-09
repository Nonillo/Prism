import Foundation

/// Conservative, high-precision detection of secrets in copied text (API tokens, private
/// keys, JWTs, password assignments, card numbers). False positives are worse than misses
/// here: every rule anchors on a well-known prefix or validates the candidate.
nonisolated enum SensitiveDataDetector {
    enum Kind: String, Sendable, CaseIterable {
        case githubToken, gitlabToken, awsAccessKey, privateKey, jwt, slackToken, stripeKey,
             aiAPIKey, passwordAssignment, creditCard
    }

    struct Match: Sendable, Equatable {
        let kind: Kind
        /// Range of the secret itself (for assignments, only the value).
        let range: Range<String.Index>
    }

    static let maskDots = "••••••"

    private struct Rule: @unchecked Sendable {
        let kind: Kind
        let regex: NSRegularExpression
        /// Capture group holding the secret (0 = whole match).
        let group: Int
        let validate: @Sendable (String) -> Bool
    }

    private static func rule(_ kind: Kind, _ pattern: String, group: Int = 0,
                             options: NSRegularExpression.Options = [],
                             validate: @escaping @Sendable (String) -> Bool = { _ in true }) -> Rule {
        // The patterns are constants covered by unit tests.
        // swiftlint:disable:next force_try
        Rule(kind: kind, regex: try! NSRegularExpression(pattern: pattern, options: options), group: group,
             validate: validate)
    }

    private static let rules: [Rule] = [
        rule(.privateKey, #"-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY-----(?:[\s\S]*?-----END (?:[A-Z0-9]+ )*PRIVATE KEY-----)?"#),
        rule(.githubToken, #"\b(?:gh[pousr]_[A-Za-z0-9]{36,255}|github_pat_[A-Za-z0-9_]{22,255})\b"#),
        rule(.gitlabToken, #"\bglpat-[A-Za-z0-9_\-]{20,}"#),
        rule(.awsAccessKey, #"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b"#),
        rule(.slackToken, #"\bxox[abposr]-[A-Za-z0-9-]{10,}"#),
        rule(.stripeKey, #"\b(?:sk|rk)_live_[A-Za-z0-9]{16,}\b"#),
        rule(.aiAPIKey, #"\bsk-(?:ant-|proj-|svcacct-|admin-)?[A-Za-z0-9_\-]{20,}"#, validate: hasLettersAndDigits),
        rule(.jwt, #"\beyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}"#, validate: isJWT),
        rule(.passwordAssignment,
             #"(?<![A-Za-z0-9])(?:password|passwd|pwd|secret|client_secret|api_?key|access_?token|auth_?token)["']?\s*(?:=|:(?=\s*["']))\s*["']?([^\s"'`;,]{6,})"#,
             group: 1, options: [.caseInsensitive], validate: isPlausibleSecretValue),
        rule(.creditCard, #"(?<![\d.-])(?:\d[ -]?){12,18}\d(?![\d-])"#, validate: isCardNumber)
    ]

    /// All secrets found in `text`, sorted and non-overlapping.
    static func matches(in text: String) -> [Match] {
        guard !text.isEmpty, text.utf16.count <= 200_000 else { return [] }
        let ns = text as NSString
        var found: [Match] = []
        for rule in rules {
            for result in rule.regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                let nsRange = result.range(at: rule.group)
                guard nsRange.location != NSNotFound, let range = Range(nsRange, in: text) else { continue }
                guard rule.validate(String(text[range])) else { continue }
                found.append(Match(kind: rule.kind, range: range))
            }
        }
        found.sort { $0.range.lowerBound < $1.range.lowerBound }
        var result: [Match] = []
        for match in found where !result.contains(where: { $0.range.overlaps(match.range) }) {
            result.append(match)
        }
        return result
    }

    static func containsSensitiveData(_ text: String) -> Bool { !matches(in: text).isEmpty }

    /// `text` with every secret masked, e.g. `ghp_••••••a3f`, `•••• 4242`.
    static func masked(_ text: String) -> String {
        let found = matches(in: text)
        guard !found.isEmpty else { return text }
        var output = ""
        var cursor = text.startIndex
        for match in found {
            output += text[cursor..<match.range.lowerBound]
            output += mask(String(text[match.range]), kind: match.kind)
            cursor = match.range.upperBound
        }
        output += text[cursor...]
        return output
    }

    static func mask(_ secret: String, kind: Kind) -> String {
        switch kind {
        case .privateKey:
            let firstLine = String(secret.prefix { $0 != "\n" && $0 != "\r" })
            let header = firstLine.hasSuffix("-----") && firstLine.count <= 60 ? firstLine : "-----BEGIN PRIVATE KEY-----"
            return header + " " + maskDots
        case .creditCard:
            let digits = secret.filter(\.isNumber)
            return "•••• " + digits.suffix(4)
        case .passwordAssignment:
            return maskDots
        default:
            let keep = prefixLength(secret, kind: kind)
            let suffix = secret.count >= 16 ? String(secret.suffix(3)) : ""
            return String(secret.prefix(keep)) + maskDots + suffix
        }
    }

    private static func prefixLength(_ secret: String, kind: Kind) -> Int {
        let knownPrefixes = ["github_pat_", "sk-ant-", "sk-proj-", "sk-svcacct-", "sk-admin-", "sk_live_", "rk_live_",
                             "glpat-", "ghp_", "gho_", "ghu_", "ghs_", "ghr_", "sk-", "eyJ"]
        if let known = knownPrefixes.first(where: { secret.hasPrefix($0) }) { return known.count }
        switch kind {
        case .awsAccessKey: return 4
        case .slackToken: return (secret.firstIndex(of: "-").map { secret.distance(from: secret.startIndex, to: $0) } ?? 3) + 1
        default: return 0
        }
    }

    // MARK: Validators

    private static func hasLettersAndDigits(_ s: String) -> Bool {
        s.contains(where: \.isNumber) && s.contains(where: \.isLetter)
    }

    /// The first segment must decode to a JSON object with an `alg` (or `typ`) field.
    private static func isJWT(_ token: String) -> Bool {
        guard let header = token.split(separator: ".").first,
              let data = base64URLDecode(String(header)),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return json["alg"] != nil || json["typ"] != nil
    }

    private static func base64URLDecode(_ s: String) -> Data? {
        var b64 = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        return Data(base64Encoded: b64)
    }

    private static func isPlausibleSecretValue(_ value: String) -> Bool {
        guard let first = value.first, !"$<{*%[(".contains(first) else { return false }
        let lowered = value.lowercased()
        let placeholders = ["password", "changeme", "example", "redacted", "required", "optional", "undefined",
                            "null", "none", "true", "false", "secret"]
        if placeholders.contains(where: { lowered == $0 || lowered == "\($0)s" }) { return false }
        return !value.allSatisfy { $0 == "*" || $0 == "•" || $0 == "x" || $0 == "X" }
    }

    /// 13–19 digits, a known card network prefix and a valid Luhn checksum.
    static func isCardNumber(_ candidate: String) -> Bool {
        let digits = candidate.compactMap(\.wholeNumberValue)
        guard (13...19).contains(digits.count) else { return false }
        // Mixed separators (e.g. "1234-5678 9012…") are unlikely to be a card.
        if candidate.contains(" ") && candidate.contains("-") { return false }
        guard Set(digits).count > 1 else { return false }
        let prefix2 = digits[0] * 10 + digits[1]
        let prefix4 = prefix2 * 100 + digits[2] * 10 + digits[3]
        let network = digits[0] == 4
            || (51...55).contains(prefix2) || (2221...2720).contains(prefix4)
            || prefix2 == 34 || prefix2 == 37
            || prefix4 == 6011 || prefix2 == 65
            || prefix2 == 35 || prefix2 == 36 || prefix2 == 38
        guard network else { return false }
        var sum = 0
        for (index, digit) in digits.reversed().enumerated() {
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }
        return sum % 10 == 0
    }
}
