import Foundation

/// What a quick action works on (decoupled from `ClipItem` so it stays pure and testable).
nonisolated enum ActionSubject: Equatable, Sendable {
    case text(String)
    case url(String)
    case color(hex: String)
    case files([String])
    case none
}

/// What running an action produces.
nonisolated enum QuickActionResult: Equatable, Sendable {
    /// Pasted (or copied with ⌥), like any item.
    case text(String)
    /// Always copied, never pasted ("Copy Path", "Copy Domain").
    case copy(String)
    /// Shown in the action menu, not pasted (word count).
    case info(String)
    case open(URL)
    case reveal([URL])
}

nonisolated enum QuickAction: String, CaseIterable, Identifiable, Sendable {
    case uppercase, lowercase, titleCase, camelCase, snakeCase, kebabCase
    case trim, singleLine, sortLines, removeDuplicateLines, counts
    case prettyJSON, minifyJSON
    case colorHex, colorRGB, colorHSL, colorSwiftUI, colorHexLiteral
    case openURL, removeTracking, copyDomain
    case base64Encode, base64Decode, urlEncode, urlDecode
    case revealInFinder, copyPath, copyFileName

    var id: String { rawValue }

    /// Actions offered for `subject`, in menu order. Decoders only appear when they'd succeed.
    static func actions(for subject: ActionSubject) -> [QuickAction] {
        switch subject {
        case .text(let text):
            var list: [QuickAction] = []
            if Transform.isJSON(text) { list += [.prettyJSON, .minifyJSON] }
            list += [.uppercase, .lowercase, .titleCase, .camelCase, .snakeCase, .kebabCase,
                     .trim, .singleLine, .sortLines, .removeDuplicateLines, .counts, .base64Encode]
            if Transform.base64Decode(text) != nil { list.append(.base64Decode) }
            list.append(.urlEncode)
            if Transform.urlDecode(text) != nil { list.append(.urlDecode) }
            return list
        case .url(let url):
            var list: [QuickAction] = [.openURL]
            if Transform.hasTrackingParameters(url) { list.append(.removeTracking) }
            if Transform.domain(url) != nil { list.append(.copyDomain) }
            list.append(.urlEncode)
            if Transform.urlDecode(url) != nil { list.append(.urlDecode) }
            return list
        case .color(let hex):
            guard Transform.rgb(fromHex: hex) != nil else { return [] }
            return [.colorHex, .colorRGB, .colorHSL, .colorSwiftUI, .colorHexLiteral]
        case .files(let paths):
            return paths.isEmpty ? [] : [.revealInFinder, .copyPath, .copyFileName]
        case .none:
            return []
        }
    }

    /// Runs the action. nil when it doesn't apply (e.g. invalid JSON).
    func run(_ subject: ActionSubject) -> QuickActionResult? {
        switch subject {
        case .text(let s): runText(s)
        case .url(let s): runURL(s) ?? runText(s)
        case .color(let hex): runColor(hex)
        case .files(let paths): runFiles(paths)
        case .none: nil
        }
    }

    private func runText(_ s: String) -> QuickActionResult? {
        switch self {
        case .uppercase: .text(Transform.uppercase(s))
        case .lowercase: .text(Transform.lowercase(s))
        case .titleCase: .text(Transform.titleCase(s))
        case .camelCase: .text(Transform.camelCase(s))
        case .snakeCase: .text(Transform.snakeCase(s))
        case .kebabCase: .text(Transform.kebabCase(s))
        case .trim: .text(Transform.trimWhitespace(s))
        case .singleLine: .text(Transform.singleLine(s))
        case .sortLines: .text(Transform.sortLines(s))
        case .removeDuplicateLines: .text(Transform.removeDuplicateLines(s))
        case .counts:
            .info(Self.countsDescription(Transform.counts(s)))
        case .prettyJSON: Transform.prettyJSON(s).map(QuickActionResult.text)
        case .minifyJSON: Transform.minifyJSON(s).map(QuickActionResult.text)
        case .base64Encode: .text(Transform.base64Encode(s))
        case .base64Decode: Transform.base64Decode(s).map(QuickActionResult.text)
        case .urlEncode: .text(Transform.urlEncode(s))
        case .urlDecode: Transform.urlDecode(s).map(QuickActionResult.text)
        default: nil
        }
    }

    private func runURL(_ s: String) -> QuickActionResult? {
        switch self {
        case .openURL:
            guard let url = URL(string: Transform.trimWhitespace(s)), url.scheme != nil else { return nil }
            return .open(url)
        case .removeTracking: return Transform.removeTrackingParameters(s).map(QuickActionResult.text)
        case .copyDomain: return Transform.domain(s).map(QuickActionResult.copy)
        default: return nil
        }
    }

    private func runColor(_ hex: String) -> QuickActionResult? {
        guard let c = Transform.rgb(fromHex: hex) else { return nil }
        switch self {
        case .colorHex: return .text(Transform.hexString(c))
        case .colorRGB: return .text(Transform.rgbFunction(c))
        case .colorHSL: return .text(Transform.hslFunction(c))
        case .colorSwiftUI: return .text(Transform.swiftUIColor(c))
        case .colorHexLiteral: return .text(Transform.hexLiteral(c))
        default: return nil
        }
    }

    private func runFiles(_ paths: [String]) -> QuickActionResult? {
        guard !paths.isEmpty else { return nil }
        switch self {
        case .revealInFinder: return .reveal(paths.map { URL(fileURLWithPath: $0) })
        case .copyPath: return .copy(paths.joined(separator: "\n"))
        case .copyFileName: return .copy(paths.map(Transform.fileName).joined(separator: "\n"))
        default: return nil
        }
    }

    static func countsDescription(_ c: Transform.Counts) -> String {
        String(localized: "Words: \(c.words) · Characters: \(c.characters) · Lines: \(c.lines)")
    }

    // MARK: Presentation

    var title: String {
        switch self {
        case .uppercase: String(localized: "UPPERCASE")
        case .lowercase: String(localized: "lowercase")
        case .titleCase: String(localized: "Title Case")
        case .camelCase: String(localized: "camelCase")
        case .snakeCase: String(localized: "snake_case")
        case .kebabCase: String(localized: "kebab-case")
        case .trim: String(localized: "Trim Whitespace")
        case .singleLine: String(localized: "Join into One Line")
        case .sortLines: String(localized: "Sort Lines")
        case .removeDuplicateLines: String(localized: "Remove Duplicate Lines")
        case .counts: String(localized: "Count Words and Characters")
        case .prettyJSON: String(localized: "Format JSON")
        case .minifyJSON: String(localized: "Minify JSON")
        case .colorHex: String(localized: "Paste as HEX")
        case .colorRGB: String(localized: "Paste as rgb()")
        case .colorHSL: String(localized: "Paste as hsl()")
        case .colorSwiftUI: String(localized: "Paste as SwiftUI Color")
        case .colorHexLiteral: String(localized: "Paste as 0xRRGGBB")
        case .openURL: String(localized: "Open in Browser")
        case .removeTracking: String(localized: "Remove Tracking Parameters")
        case .copyDomain: String(localized: "Copy Domain")
        case .base64Encode: String(localized: "Base64 Encode")
        case .base64Decode: String(localized: "Base64 Decode")
        case .urlEncode: String(localized: "URL Encode")
        case .urlDecode: String(localized: "URL Decode")
        case .revealInFinder: String(localized: "Reveal in Finder")
        case .copyPath: String(localized: "Copy Path")
        case .copyFileName: String(localized: "Copy File Name")
        }
    }

    var symbol: String {
        switch self {
        case .uppercase: "textformat.size.larger"
        case .lowercase: "textformat.size.smaller"
        case .titleCase: "textformat"
        case .camelCase, .snakeCase, .kebabCase: "chevron.left.forwardslash.chevron.right"
        case .trim: "scissors"
        case .singleLine: "arrow.right.to.line"
        case .sortLines: "arrow.up.arrow.down"
        case .removeDuplicateLines: "line.3.horizontal.decrease"
        case .counts: "number"
        case .prettyJSON: "curlybraces"
        case .minifyJSON: "curlybraces.square"
        case .colorHex, .colorRGB, .colorHSL, .colorSwiftUI, .colorHexLiteral: "paintpalette"
        case .openURL: "safari"
        case .removeTracking: "eye.slash"
        case .copyDomain: "globe"
        case .base64Encode, .base64Decode: "lock.doc"
        case .urlEncode, .urlDecode: "percent"
        case .revealInFinder: "folder"
        case .copyPath: "doc.on.doc"
        case .copyFileName: "doc.text"
        }
    }
}
