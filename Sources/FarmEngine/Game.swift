/// A whole game: the farm, the farmer, the animals, the calendar and the
/// weather.
///
/// The game moves forward in three ways only:
///
/// - `perform(_:)`: the farmer does something (walk, swing a tool...).
/// - `passTime(minutes:)`: the clock runs (a screen calls it in real time).
/// - `sleep()`: the night, when crops grow, animals make things, the
///   shipping bin pays and tomorrow's weather is decided.
///
/// Nothing else changes the state, and all chance comes from one seeded
/// `Dice`, so a game is fully determined by its seed and its inputs.
public struct Game: Sendable, Codable {
    public internal(set) var date: GameDate
    public internal(set) var clock: Clock
    public internal(set) var weather: Weather
    /// Tomorrow's weather, already decided.
    public internal(set) var forecast: Weather
    public internal(set) var farm: FarmMap
    public internal(set) var player: Player
    public internal(set) var barn: Barn
    public internal(set) var bin: ShippingBin
    /// The day is over (bed, or passed out): only `sleep()` moves on.
    public internal(set) var mustSleep = false
    /// The day ended by passing out (recovers less stamina).
    public internal(set) var passedOut = false
    /// The stall's opening hours, by the wall clock.
    public static let stallHours = 9..<17

    var dice: Dice
    /// This year's tally; saved under its own key so older saves load.
    private var storedYear: YearTally?

    /// What the farm has done since the year began (see `YearTally`).
    public internal(set) var year: YearTally {
        get { storedYear ?? YearTally() }
        set { storedYear = newValue }
    }

    public init(seed: UInt64) {
        var dice = Dice(seed: seed)
        let farm = FarmMap.starter(dice: &dice)
        let date = GameDate()
        self.date = date
        clock = .wakeUp
        weather = Weather.roll(for: date, dice: &dice)
        forecast = Weather.roll(for: date.next(), dice: &dice)
        self.farm = farm
        var inventory = Inventory()
        inventory.add(.seeds(.turnip), count: 6)
        inventory.add(.fodder, count: 6)
        inventory.add(.milkPail)
        player = Player(
            position: farm.doorstep,
            facing: .down,
            stamina: Stamina(maximum: 100),
            money: 300,
            inventory: inventory,
            water: 20
        )
        let pen = farm.pen
        barn = Barn(animals: [
            Animal(id: 1, species: .chicken, position: Point(pen.x, pen.y)),
            Animal(id: 2, species: .chicken, position: Point(pen.x + 2, pen.y + 1)),
            Animal(id: 3, species: .cow, position: Point(pen.x + 3, pen.y + 2)),
        ])
        bin = ShippingBin()
        self.dice = dice
    }

    /// Does `action`. Throws (and changes nothing) when it can't be done.
    @discardableResult
    public mutating func perform(_ action: Action) throws(ActionError) -> [Event] {
        guard !mustSleep else { throw .mustSleep }
        switch action {
        case .walk(let direction): return try walk(direction)
        case .turn(let direction):
            player.facing = direction
            return [.turned(direction)]
        case .use(let tool): return try use(tool)
        case .sow(let crop): return try sow(crop)
        case .interact: return try interact()
        case .buy(let offer): return try buy(offer)
        case .place(let item): return try place(item)
        case .milk: return try milk()
        case .incubate: return try incubate()
        }
    }

    /// Runs the clock. The animals wander every ten minutes. At 2:00 the
    /// farmer passes out and the day is over.
    @discardableResult
    public mutating func passTime(minutes: Int) -> [Event] {
        guard !mustSleep else { return [] }
        for _ in 0..<minutes {
            clock = clock.adding(minutes: 1)
            if clock.minutes % 10 == 0 {
                barn.wander(in: farm.pen, avoiding: player.position, dice: &dice)
            }
            if clock >= .passOut {
                mustSleep = true
                passedOut = true
                return [.passedOut]
            }
        }
        return []
    }

    /// Whether the stall is open now.
    public var isStallOpen: Bool {
        clock < .midnight && Self.stallHours.contains(clock.hour)
    }
}
