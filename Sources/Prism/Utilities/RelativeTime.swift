import Foundation

/// Short relative timestamps ("now", "5 min. ago", "yesterday") in the app's UI language.
enum RelativeTime {
    static func string(for date: Date, now: Date = .now) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 45 { return String(localized: "now", comment: "Relative time for something copied seconds ago") }
        if seconds >= 604_800 {
            return date.formatted(.dateTime.day().month(.abbreviated).locale(AppLocale.current))
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = AppLocale.current
        formatter.unitsStyle = .abbreviated
        formatter.dateTimeStyle = .named
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

/// The locale matching the localization the app is actually running in
/// (follows the in-app language override, unlike `Locale.current`).
enum AppLocale {
    static var current: Locale {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        if Locale.current.language.languageCode?.identifier == language { return .current }
        return Locale(identifier: language)
    }
}
