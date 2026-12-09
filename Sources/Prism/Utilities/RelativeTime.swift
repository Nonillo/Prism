import Foundation

enum RelativeTime {
    static func string(for date: Date, now: Date = .now) -> String {
        let seconds = Int(now.timeIntervalSince(date))
        switch seconds {
        case ..<45: return "ahora"
        case ..<3600: return "hace \(max(1, seconds / 60)) min"
        case ..<86_400: return "hace \(seconds / 3600) h"
        case ..<172_800: return "ayer"
        case ..<604_800: return "hace \(seconds / 86_400) días"
        default:
            return date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "es_ES")))
        }
    }
}
