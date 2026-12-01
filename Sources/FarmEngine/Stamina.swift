/// How worn out the farmer is, from the share of stamina left.
public enum Fatigue: Int, Comparable, Sendable {
    /// More than half left.
    case rested
    /// Half or less.
    case tired
    /// A quarter or less.
    case weary
    /// Nothing left: the farmer passes out.
    case exhausted

    public static func < (lhs: Fatigue, rhs: Fatigue) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// The farmer's energy for the day.
///
/// Every swing of a tool costs some (`Tool.staminaCost`). At zero the
/// farmer passes out and the day ends. A night's sleep gives it back: all
/// of it after going to bed before midnight, less after a late night, and
/// only half after passing out (see `Game.sleep()`).
public struct Stamina: Equatable, Sendable, Codable {
    public internal(set) var current: Int
    public internal(set) var maximum: Int

    public init(maximum: Int = 100) {
        precondition(maximum > 0, "a farmer needs some stamina")
        self.maximum = maximum
        current = maximum
    }

    public var fatigue: Fatigue {
        Self.fatigue(current: current, maximum: maximum)
    }

    static func fatigue(current: Int, maximum: Int) -> Fatigue {
        if current <= 0 { return .exhausted }
        let percent = current * 100 / maximum
        if percent > 50 { return .rested }
        if percent > 25 { return .tired }
        return .weary
    }

    /// Spends `amount`; returns the new fatigue if it changed.
    @discardableResult
    public mutating func spend(_ amount: Int) -> Fatigue? {
        let before = fatigue
        current = max(0, current - amount)
        return fatigue == before ? nil : fatigue
    }

    /// Brings stamina up to at least `percent` of the maximum (never down).
    public mutating func restore(toPercent percent: Int) {
        current = max(current, min(maximum, maximum * percent / 100))
    }
}
