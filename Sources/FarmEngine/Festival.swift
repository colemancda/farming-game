/// Special days on the calendar. Each one bends a single rule for that day.
public enum Festival: Equatable, Sendable {
    /// Every Saturday: everything shipped that day pays a quarter more.
    case marketDay
    /// Fall 22: pumpkins shipped that day pay triple.
    case pumpkinWeighIn
    /// Winter 25: that night every animal gains 10 affection.
    case midwinterFeast

    /// The festival on `date`, if any. The fixed festivals win over a
    /// Saturday's market.
    public static func on(_ date: GameDate) -> Festival? {
        if date.season == .fall && date.day == 22 { return .pumpkinWeighIn }
        if date.season == .winter && date.day == 25 { return .midwinterFeast }
        if date.weekday == .saturday { return .marketDay }
        return nil
    }
}
