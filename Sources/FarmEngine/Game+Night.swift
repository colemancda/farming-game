/// The summary of one night, shown in the morning.
public struct DayReport: Equatable, Sendable {
    /// The new day.
    public var date: GameDate
    /// The new day's festival, if any.
    public var festival: Festival?
    public var weather: Weather
    public var forecast: Weather
    /// What the shipping bin paid.
    public var earnings: Int
    public var field: FieldNight
    public var barn: BarnNight
    /// Crops a storm washed away this morning.
    public var stormLosses: Int
    /// The share of stamina the night gave back (100, 70 or 50).
    public var restedPercent: Int
    /// Dry tiles the sprinklers watered this morning.
    public var sprinkled: Int
    /// The year just ended, when this night was the last of winter.
    public var yearEnded: YearTally?
}

/// What the farm did in one year.
public struct YearTally: Equatable, Sendable, Codable {
    /// The year it counts (1, 2, …).
    public var year = 1
    public var shipped = 0
    /// What the shipping bin paid.
    public var earned = 0
    public var harvested = 0
    /// Of the harvested, how many were fine (★).
    public var fineHarvests = 0
    /// Eggs and milk collected at the barn.
    public var animalProducts = 0
    /// Things bought at the stall: seeds, tools, animals, buildings.
    public var purchases = 0

    public init(year: Int = 1) {
        self.year = year
    }
}

extension Game {
    /// Ends the day and starts the next one. In order:
    ///
    /// 1. The shipping bin pays for what was put in it (with the day's
    ///    festival bonus, if any).
    /// 2. The field passes the night (`FarmMap.passNight`): growth,
    ///    withering at the season's end, weeds.
    /// 3. The animals pass the night (`Barn.passNight`): eggs, affection,
    ///    sickness, growing up, calves and chicks. After the Midwinter Feast every animal gains
    ///    10 affection.
    /// 4. Rest: in bed before midnight gives full stamina back, a late night
    ///    70 %, passing out only 50 %.
    /// 5. The calendar turns; the forecast becomes today's weather and
    ///    tomorrow's is rolled.
    /// 6. Morning: rain or a storm waters all the soil; a storm may wash
    ///    young crops away.
    /// 7. Each sprinkler waters the soil around it.
    /// 8. The farmer wakes up at 6:00 at the door of the house.
    ///
    /// After the last night of winter the year's tally is handed over in
    /// the report and a new one starts.
    @discardableResult
    public mutating func sleep() -> DayReport {
        let today = Festival.on(date)
        let earnings = bin.empty(festival: today)
        player.money += earnings
        year.earned += earnings
        var yearEnded: YearTally?
        if date.season == .winter && date.day == GameDate.daysPerSeason {
            yearEnded = year
            year = YearTally(year: date.year + 1)
        }

        let tomorrow = date.next()
        let field = farm.passNight(today: date.season, tomorrow: tomorrow.season, dice: &dice)
        let barnNight = barn.passNight(pen: farm.pen, dice: &dice)
        if today == .midwinterFeast { barn.cheer(by: 10) }

        let rest = passedOut ? 50 : (clock < .midnight ? 100 : 70)
        player.stamina.restore(toPercent: rest)

        date = tomorrow
        weather = forecast
        forecast = Weather.roll(for: date.next(), dice: &dice)

        var stormLosses = 0
        if weather.watersSoil { farm.waterAllSoil() }
        if weather == .stormy { stormLosses = farm.stormDamage(dice: &dice) }
        let sprinkled = farm.runSprinklers()

        clock = .wakeUp
        mustSleep = false
        passedOut = false
        player.position = farm.doorstep
        player.facing = .down

        return DayReport(
            date: date,
            festival: Festival.on(date),
            weather: weather,
            forecast: forecast,
            earnings: earnings,
            field: field,
            barn: barnNight,
            stormLosses: stormLosses,
            restedPercent: rest,
            sprinkled: sprinkled,
            yearEnded: yearEnded
        )
    }
}
