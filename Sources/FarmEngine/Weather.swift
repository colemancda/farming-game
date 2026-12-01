/// The weather of one day.
///
/// Tomorrow's weather is decided the night before (`Game.forecast`), so the
/// farmer can plan: rain waters every tilled tile in the morning, a storm
/// does that too but can wash young crops away.
public enum Weather: Sendable, Equatable, Codable {
    case sunny, rainy, stormy, snowy

    /// Rain and storms water all the soil when the day starts.
    public var watersSoil: Bool {
        self == .rainy || self == .stormy
    }

    /// Rolls the weather for `date`.
    ///
    /// - The first day of every season is sunny, so planting day is never
    ///   lost.
    /// - Each season has its own odds (in percent): spring is mild, summer
    ///   brings storms, fall is dry, and winter snows instead of raining.
    public static func roll(for date: GameDate, dice: inout Dice) -> Weather {
        if date.day == 1 { return .sunny }
        switch date.season {
        case .spring:
            return dice.pick([(Weather.sunny, 70), (.rainy, 30)])
        case .summer:
            return dice.pick([(Weather.sunny, 62), (.rainy, 28), (.stormy, 10)])
        case .fall:
            return dice.pick([(Weather.sunny, 75), (.rainy, 22), (.stormy, 3)])
        case .winter:
            return dice.pick([(Weather.sunny, 55), (.snowy, 45)])
        }
    }
}
