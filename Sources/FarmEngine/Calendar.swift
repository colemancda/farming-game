/// The four seasons. Every crop belongs to one of them, and the weather
/// follows them.
public enum Season: Int, CaseIterable, Sendable, Codable {
    case spring, summer, fall, winter

    public var next: Season {
        Season(rawValue: (rawValue + 1) % 4)!
    }
}

public enum Weekday: Int, CaseIterable, Sendable {
    case monday, tuesday, wednesday, thursday, friday, saturday, sunday
}

/// A day of the game: year, season and day of the season.
///
/// A year has four seasons of `daysPerSeason` days. The first day of the
/// game (year 1, spring 1) is a Monday.
public struct GameDate: Equatable, Comparable, Sendable, Codable {
    public static let daysPerSeason = 28

    public var year: Int
    public var season: Season
    /// 1 ... `daysPerSeason`.
    public var day: Int

    public init(year: Int = 1, season: Season = .spring, day: Int = 1) {
        precondition(year >= 1 && day >= 1 && day <= Self.daysPerSeason, "no such date")
        self.year = year
        self.season = season
        self.day = day
    }

    /// Days since the first morning of the game (which is day 0).
    public var daysSinceStart: Int {
        let seasons = (year - 1) * 4 + season.rawValue
        return seasons * Self.daysPerSeason + (day - 1)
    }

    public var weekday: Weekday {
        Weekday(rawValue: daysSinceStart % 7)!
    }

    /// The day after this one: the next season after the last day of a
    /// season, and the next year after the last day of winter.
    public func next() -> GameDate {
        if day < Self.daysPerSeason {
            return GameDate(year: year, season: season, day: day + 1)
        }
        if season == .winter {
            return GameDate(year: year + 1, season: .spring, day: 1)
        }
        return GameDate(year: year, season: season.next, day: 1)
    }

    public static func < (lhs: GameDate, rhs: GameDate) -> Bool {
        lhs.daysSinceStart < rhs.daysSinceStart
    }
}

/// The time of day, in minutes since midnight.
///
/// A day starts at 6:00 when the farmer wakes up. Past midnight the clock
/// keeps counting (25:30 is half past one in the morning) so that a late
/// night still belongs to the day it started on. At 2:00 (`passOut`) the
/// farmer falls asleep wherever they stand.
public struct Clock: Equatable, Comparable, Sendable, Codable {
    public var minutes: Int

    public init(hour: Int, minute: Int = 0) {
        minutes = hour * 60 + minute
    }

    public static let wakeUp = Clock(hour: 6)
    public static let dusk = Clock(hour: 18)
    public static let midnight = Clock(hour: 24)
    public static let passOut = Clock(hour: 26)

    /// 0 ... 23, as a wall clock shows it.
    public var hour: Int { (minutes / 60) % 24 }
    public var minute: Int { minutes % 60 }

    public func adding(minutes: Int) -> Clock {
        var clock = self
        clock.minutes += minutes
        return clock
    }

    public static func < (lhs: Clock, rhs: Clock) -> Bool {
        lhs.minutes < rhs.minutes
    }
}
