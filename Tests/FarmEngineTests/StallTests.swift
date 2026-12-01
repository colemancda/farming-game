@testable import FarmEngine
import Testing

extension Game {
    /// A game with the farmer facing the stall at 10:00, with `money` and
    /// `lumber`.
    static func atTheStall(money: Int = 5000, lumber: Int = 0) -> Game {
        var game = Game(seed: 4)
        game.player.position = Point(11, 3)
        game.player.facing = .up
        game.clock = Clock(hour: 10)
        game.player.money = money
        game.player.inventory.add(.lumber, count: lumber)
        return game
    }
}

@Suite("The stall")
struct StallTests {
    @Test func itSellsTheSeasonsSeedsAndMore() {
        let game = Game.atTheStall()
        let offers = game.offers
        #expect(offers.contains(.item(.seeds(.turnip))))
        #expect(!offers.contains(.item(.seeds(.pumpkin))))
        #expect(offers.contains(.upgrade(.hoe)))
        #expect(offers.contains(.animal(.cow)))
        #expect(offers.contains(.barnExtension))
    }

    @Test func buyingTakesMoneyAndLumber() throws {
        var game = Game.atTheStall(money: 1000, lumber: 7)
        let events = try game.perform(.buy(.upgrade(.hoe)))
        #expect(events == [.bought(.upgrade(.hoe), price: Price(money: 600, lumber: 5))])
        #expect(game.player.money == 400)
        #expect(game.player.inventory.count(of: .lumber) == 2)
        #expect(throws: ActionError.alreadyDone) { try game.perform(.buy(.upgrade(.hoe))) }
        #expect(!game.offers.contains(.upgrade(.hoe)))
    }

    @Test func noMoneyNoLumberNoSale() {
        var game = Game.atTheStall(money: 100, lumber: 0)
        #expect(throws: ActionError.notEnoughMoney) { try game.perform(.buy(.animal(.chicken))) }
        game.player.money = 5000
        #expect(throws: ActionError.notEnoughLumber) { try game.perform(.buy(.barnExtension)) }
        #expect(game.player.money == 5000)
    }

    @Test func theStallKeepsItsHours() {
        var game = Game.atTheStall()
        game.clock = Clock(hour: 18)
        #expect(throws: ActionError.stallClosed) { try game.perform(.buy(.item(.fodder))) }
        game.player.position = Point(3, 6)
        game.clock = Clock(hour: 10)
        #expect(throws: ActionError.notAtStall) { try game.perform(.buy(.item(.fodder))) }
    }

    @Test func theBarnHoldsFourUntilItIsExtended() throws {
        var game = Game.atTheStall(money: 10000, lumber: 20)
        #expect(game.barn.animals.count == 3)
        let events = try game.perform(.buy(.animal(.chicken)))
        guard case .newAnimal(let chicken)? = events.last else {
            Issue.record("no new animal")
            return
        }
        #expect(game.farm.pen.contains(chicken.position))
        #expect(game.barn.animals.count == 4)
        #expect(throws: ActionError.barnFull) { try game.perform(.buy(.animal(.cow))) }

        try game.perform(.buy(.barnExtension))
        #expect(game.barn.capacity == 8)
        try game.perform(.buy(.animal(.cow)))
        #expect(game.barn.animals.count == 5)
        #expect(!game.offers.contains(.barnExtension))
    }
}

@Suite("Upgraded tools")
struct UpgradeTests {
    @Test func theBetterHoeCostsLess() throws {
        var game = Game.atTheField()
        game.player.upgradedTools = [.hoe]
        try game.perform(.use(.hoe))
        #expect(game.player.stamina.current == game.player.stamina.maximum - 1)
    }

    @Test func theBiggerCanHoldsForty() throws {
        var game = Game.atTheStall(money: 1000, lumber: 5)
        try game.perform(.buy(.upgrade(.wateringCan)))
        #expect(game.player.waterCapacity == 40)
        #expect(game.player.water == 40)
    }

    @Test func theWideSickleCutsThreeTiles() throws {
        var game = Game.atTheField()
        game.player.upgradedTools = [.sickle]
        for x in (spot.x - 1)...(spot.x + 1) { game.farm.set(.weeds, at: Point(x, spot.y)) }
        let events = try game.perform(.use(.sickle))
        #expect(events.filter { if case .cleared = $0 { true } else { false } }.count == 3)
        for x in (spot.x - 1)...(spot.x + 1) { #expect(game.farm.tile(at: Point(x, spot.y)) == .grass) }
    }

    @Test func theSharpAxeHitsTwice() throws {
        var game = Game.atTheField()
        game.player.upgradedTools = [.axe]
        game.farm.set(.stump(hitsLeft: 3), at: spot)
        try game.perform(.use(.axe))
        #expect(game.farm.tile(at: spot) == .stump(hitsLeft: 1))
        try game.perform(.use(.axe))
        #expect(game.farm.tile(at: spot) == .grass)
        #expect(game.player.inventory.count(of: .lumber) == 4)
    }
}

@Suite("Festivals")
struct FestivalTests {
    @Test func theCalendarHasItsFestivals() {
        #expect(Festival.on(GameDate(season: .spring, day: 6)) == .marketDay)   // a Saturday
        #expect(Festival.on(GameDate(season: .spring, day: 7)) == nil)
        #expect(Festival.on(GameDate(season: .fall, day: 22)) == .pumpkinWeighIn)
        #expect(Festival.on(GameDate(season: .winter, day: 25)) == .midwinterFeast)
    }

    @Test func marketDayPaysAQuarterMore() {
        var game = Game(seed: 2)
        game.date = GameDate(season: .spring, day: 6)
        game.bin.put(ItemStack(item: .produce(.turnip), count: 4))
        let report = game.sleep()
        #expect(report.earnings == 4 * Crop.turnip.sellPrice * 5 / 4)
    }

    @Test func pumpkinsPayTripleAtTheWeighIn() {
        var game = Game(seed: 2)
        game.date = GameDate(season: .fall, day: 22)
        game.bin.put(ItemStack(item: .produce(.pumpkin), count: 1))
        game.bin.put(ItemStack(item: .produce(.carrot), count: 1))
        let report = game.sleep()
        #expect(report.earnings == 3 * Crop.pumpkin.sellPrice + Crop.carrot.sellPrice)
    }

    @Test func theFeastCheersTheAnimals() {
        var game = Game(seed: 2)
        game.date = GameDate(season: .winter, day: 25)
        for index in game.barn.animals.indices {
            game.barn.animals[index].isFed = true
            game.barn.animals[index].wasMilked = true     // an unmilked cow would lose 2
            game.barn.animals[index].affection = 50
        }
        game.sleep()
        for animal in game.barn.animals { #expect(animal.affection == 50 + 1 + 10) }
    }
}
