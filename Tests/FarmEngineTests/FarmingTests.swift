@testable import FarmEngine
import Testing

/// A tile in the middle of the field.
let spot = Point(8, 10)

extension Game {
    /// A game with the farmer standing just above `spot`, facing it, and
    /// grass on it.
    static func atTheField(seed: UInt64 = 1) -> Game {
        var game = Game(seed: seed)
        game.farm.set(.grass, at: spot)
        game.player.position = Point(spot.x, spot.y - 1)
        game.player.facing = .down
        return game
    }

    /// Sleeps, then puts the farmer back at the field.
    @discardableResult
    mutating func sleepAndReturn() -> DayReport {
        let report = sleep()
        player.position = Point(spot.x, spot.y - 1)
        player.facing = .down
        return report
    }

    var spotTile: Tile? { farm.tile(at: spot) }
}

@Suite("Working the field")
struct FarmingTests {
    @Test func fromGrassToMoney() throws {
        var game = Game.atTheField()
        try game.perform(.use(.hoe))
        try game.perform(.sow(.turnip))
        // A turnip needs four watered nights; rain waters it too.
        for _ in 0..<Crop.turnip.daysToRipen {
            if case .soil(let soil)? = game.spotTile, !soil.isWatered {
                try game.perform(.use(.wateringCan))
            }
            game.sleepAndReturn()
        }
        guard case .soil(let soil)? = game.spotTile else {
            Issue.record("the soil is gone")
            return
        }
        #expect(soil.planting?.isRipe == true)

        // Watered every night (by hand or by rain), so it ripens fine.
        let events = try game.perform(.interact)
        #expect(events == [.harvestedFine(.turnip, at: spot)])
        #expect(game.player.inventory.count(of: .fineProduce(.turnip)) == 1)
        let price = try #require(Item.fineProduce(.turnip).shippingPrice)

        // Ship it from in front of the bin; it is paid the next morning.
        game.player.position = Point(7, 4)
        game.player.facing = .up
        try game.perform(.interact)
        let money = game.player.money
        let report = game.sleep()
        #expect(report.earnings == price)
        #expect(game.player.money == money + price)
    }

    @Test func dryCropsWaitButDoNotDie() throws {
        var game = Game.atTheField(seed: 3)
        game.player.inventory.add(.seeds(.potato))
        try game.perform(.use(.hoe))
        try game.perform(.sow(.potato))
        game.date = GameDate(season: .spring, day: 2)
        // Force a dry spell: the forecast stays sunny.
        for _ in 0..<5 {
            game.forecast = .sunny
            game.sleepAndReturn()
        }
        guard case .soil(let soil)? = game.spotTile, let planting = soil.planting else {
            Issue.record("the potato is gone")
            return
        }
        #expect(planting.daysGrown == 0)
        #expect(!planting.isWithered)
    }

    @Test func cropsWitherWhenTheirSeasonEnds() throws {
        var game = Game.atTheField()
        game.date = GameDate(season: .spring, day: 28)
        try game.perform(.use(.hoe))
        try game.perform(.sow(.turnip))
        let report = game.sleepAndReturn()
        #expect(report.date.season == .summer)
        #expect(report.field.cropsWithered == 1)
        // The sickle clears it.
        try game.perform(.use(.sickle))
        guard case .soil(let soil)? = game.spotTile else {
            Issue.record("the soil is gone")
            return
        }
        #expect(soil.planting == nil)
    }

    @Test func regrowingCropsFruitAgain() throws {
        var planting = Planting(crop: .tomato)
        planting.daysGrown = Crop.tomato.daysToRipen
        #expect(planting.isRipe)
        let keepsGrowing = planting.harvest()
        #expect(keepsGrowing)
        #expect(!planting.isRipe)
        #expect(planting.daysGrown == Crop.tomato.daysToRipen - Crop.tomato.regrowDays!)
    }

    @Test func aFailedActionChangesNothing() throws {
        var game = Game.atTheField()
        try game.perform(.use(.hoe))
        let stamina = game.player.stamina
        #expect(throws: ActionError.outOfSeason) { try game.perform(.sow(.pumpkin)) }
        #expect(throws: ActionError.nothingHappens) { try game.perform(.use(.hammer)) }
        #expect(game.player.stamina == stamina)
        #expect(game.player.inventory.count(of: .seeds(.turnip)) == 6)
    }

    @Test func theHoeOnlyWorksInTheField() {
        var game = Game(seed: 1)
        game.player.position = Point(20, 12)
        game.player.facing = .down
        #expect(throws: ActionError.nothingHappens) { try game.perform(.use(.hoe)) }
    }

    @Test func passingOutEndsTheDayWithHalfTheRest() throws {
        var game = Game.atTheField()
        game.player.stamina.current = 2
        let events = try game.perform(.use(.hoe))
        #expect(events.contains(.passedOut))
        #expect(game.mustSleep)
        #expect(throws: ActionError.mustSleep) { try game.perform(.turn(.up)) }
        let report = game.sleep()
        #expect(report.restedPercent == 50)
        #expect(game.player.stamina.current == 50)
    }

    @Test func theSameSeedPlaysTheSameGame() throws {
        func play() throws -> Game {
            var game = Game.atTheField(seed: 42)
            try game.perform(.use(.hoe))
            try game.perform(.sow(.turnip))
            for _ in 0..<10 { game.sleepAndReturn() }
            return game
        }
        let first = try play()
        let second = try play()
        #expect(first.farm.tiles == second.farm.tiles)
        #expect(first.date == second.date)
        #expect(first.weather == second.weather)
        #expect(first.barn.animals == second.barn.animals)
    }
}

@Suite("Animals")
struct AnimalTests {
    @Test func fedAnimalsMakeThingsHungryOnesSulk() {
        var game = Game(seed: 5)
        let cow = game.barn.animals.first { $0.species == .cow }!
        let affection = cow.affection
        game.barn.animals[game.cowIndex].wasMilked = true   // only hunger counts here
        game.sleep()
        let hungryCow = game.barn.animals.first { $0.id == cow.id }!
        #expect(hungryCow.affection == affection - 6)
        #expect(game.barn.waiting.isEmpty)

        // Feed everyone at the barn, then sleep: the two hens lay their
        // eggs on the pen's floor.
        game.player.position = Point(19, 4)
        game.player.facing = .up
        for index in game.barn.animals.indices { game.barn.animals[index].isSick = false }
        let events = try? game.perform(.interact)
        #expect(events == [.fedAnimals(3)])
        game.sleep()
        #expect(game.barn.eggs.count == 2)
        for egg in game.barn.eggs { #expect(game.farm.pen.contains(egg)) }
    }

    @Test func pettingCounts() throws {
        var game = Game(seed: 9)
        let chicken = game.barn.animals[0]
        game.player.position = Point(chicken.position.x, chicken.position.y + 1)
        game.player.facing = .up
        let events = try game.perform(.interact)
        guard case .petted(let petted)? = events.first else {
            Issue.record("not petted")
            return
        }
        #expect(petted.id == chicken.id)
        game.barn.animals[0].isFed = true
        game.sleep()
        #expect(game.barn.animals[0].affection == chicken.affection + 1 + 3)
    }

    @Test func milkGetsBetterWithAffection() {
        #expect(MilkGrade.forAffection(10) == .small)
        #expect(MilkGrade.forAffection(50) == .medium)
        #expect(MilkGrade.forAffection(95) == .large)
    }
}
