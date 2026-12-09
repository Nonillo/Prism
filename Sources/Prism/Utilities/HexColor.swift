import SwiftUI

enum HexColor {
    /// Returns uppercase "#RRGGBB" if the text is a hex color (#RGB or #RRGGBB).
    static func normalized(_ string: String) -> String? {
        guard string.hasPrefix("#") else { return nil }
        let hex = String(string.dropFirst())
        guard hex.allSatisfy(\.isHexDigit) else { return nil }
        switch hex.count {
        case 6: return "#" + hex.uppercased()
        case 3: return "#" + hex.map { "\($0)\($0)" }.joined().uppercased()
        default: return nil
        }
    }

    static func components(_ hex: String) -> (r: Double, g: Double, b: Double)? {
        let clean = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard clean.count == 6, let value = UInt32(clean, radix: 16) else { return nil }
        return (Double((value >> 16) & 0xFF) / 255, Double((value >> 8) & 0xFF) / 255, Double(value & 0xFF) / 255)
    }

    static func color(_ hex: String) -> Color {
        guard let c = components(hex) else { return .gray }
        return Color(red: c.r, green: c.g, blue: c.b)
    }

    static func rgbString(_ hex: String) -> String {
        guard let c = components(hex) else { return "" }
        return "rgb(\(Int(c.r * 255)), \(Int(c.g * 255)), \(Int(c.b * 255)))"
    }

    static func hslString(_ hex: String) -> String {
        guard let c = components(hex) else { return "" }
        let maxV = max(c.r, c.g, c.b), minV = min(c.r, c.g, c.b)
        let l = (maxV + minV) / 2
        var h = 0.0, s = 0.0
        let d = maxV - minV
        if d > 0 {
            s = l > 0.5 ? d / (2 - maxV - minV) : d / (maxV + minV)
            switch maxV {
            case c.r: h = (c.g - c.b) / d + (c.g < c.b ? 6 : 0)
            case c.g: h = (c.b - c.r) / d + 2
            default: h = (c.r - c.g) / d + 4
            }
            h /= 6
        }
        return "hsl(\(Int(h * 360)), \(Int(s * 100))%, \(Int(l * 100))%)"
    }

    /// Is the color light? (used to pick a contrasting text color).
    static func isLight(_ hex: String) -> Bool {
        guard let c = components(hex) else { return false }
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.6
    }
}
