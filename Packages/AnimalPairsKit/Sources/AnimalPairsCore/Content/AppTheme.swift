import Foundation

/// The look of the menus and game board.
public enum AppTheme: String, Codable, Sendable, CaseIterable {
    /// The Normal cream-and-lavender look of version 1.0.
    case classic
    /// Snowy backgrounds, the friends in Santa costumes on Home, Christmas
    /// card backs, decorations and Christmas music.
    case christmas
}

/// What the family chose in Parents › Settings › Look (or with Home's
/// snowflake button). Saved on the device.
public enum ThemePreference: String, Codable, Sendable, CaseIterable {
    /// Christmas during `ChristmasSeason.standard`, Normal the rest of the
    /// year. The default for every install.
    case automatic
    /// Always the Normal look, until Automatic is chosen again.
    case classic
    /// Always the Christmas look, until Automatic is chosen again.
    case christmas

    /// The manual choice that shows `theme`.
    public init(manual theme: AppTheme) {
        self = theme == .christmas ? .christmas : .classic
    }
}

/// A day of the year (no year), e.g. 1 December.
public struct MonthDay: Equatable, Comparable, Sendable {
    public let month: Int
    public let day: Int

    public init(month: Int, day: Int) {
        self.month = month
        self.day = day
    }

    public static func < (lhs: MonthDay, rhs: MonthDay) -> Bool {
        (lhs.month, lhs.day) < (rhs.month, rhs.day)
    }
}

/// The yearly Christmas window, worked out on the device from its own
/// clock and the bundled time-zone rules: no network, no remote switch.
/// The window may run over New Year (1 December – 6 January).
public struct ChristmasSeason: Equatable, Sendable {
    /// First day of the season (inclusive).
    public let start: MonthDay
    /// Last day of the season (inclusive).
    public let end: MonthDay
    /// Days start and end at midnight in this time zone, wherever the
    /// device is.
    public let timeZone: TimeZone

    public init(start: MonthDay, end: MonthDay, timeZone: TimeZone) {
        self.start = start
        self.end = end
        self.timeZone = timeZone
    }

    /// 1 December 00:00 to 6 January 23:59:59, Thailand time (Asia/Bangkok,
    /// UTC+7, no daylight saving): from the start of Advent-season
    /// decorations to Epiphany, after the New Year holidays.
    public static let standard = ChristmasSeason(
        start: MonthDay(month: 12, day: 1),
        end: MonthDay(month: 1, day: 6),
        timeZone: TimeZone(identifier: "Asia/Bangkok") ?? TimeZone(secondsFromGMT: 7 * 3600)!)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// Whether `date` falls inside the season.
    public func contains(_ date: Date) -> Bool {
        let parts = calendar.dateComponents([.month, .day], from: date)
        let today = MonthDay(month: parts.month ?? 1, day: parts.day ?? 1)
        if start <= end {
            return start <= today && today <= end
        }
        return today >= start || today <= end        // runs over New Year
    }

    /// The next moment after `date` when the season starts or ends (a
    /// midnight in `timeZone`). Used to switch an Automatic look on time
    /// while the app stays open.
    public func nextChange(after date: Date) -> Date {
        let calendar = self.calendar
        let inside = contains(date)
        var day = calendar.startOfDay(for: date)
        for _ in 0..<400 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
            if contains(day) != inside { return day }
        }
        return date.addingTimeInterval(24 * 3600)
    }
}

/// Which look to show. Pure, so it is tested on its own.
public enum ThemeResolver {
    /// - Parameters:
    ///   - preference: the family's choice (Automatic unless they picked one).
    ///   - date: now, from the device clock.
    ///   - christmasAvailable: the build offers the Christmas look
    ///     (`AP_CHRISTMAS_LOOK`); when false it is always the Normal look.
    public static func theme(preference: ThemePreference, date: Date,
                             season: ChristmasSeason = .standard,
                             christmasAvailable: Bool = true) -> AppTheme {
        guard christmasAvailable else { return .classic }
        switch preference {
        case .classic: return .classic
        case .christmas: return .christmas
        case .automatic: return season.contains(date) ? .christmas : .classic
        }
    }
}
