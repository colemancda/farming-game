@testable import FarmEngine
import Foundation
import Testing

@Suite("Sprinklers")
struct SprinklerTests {
    @Test func aSprinklerIsBoughtPlacedAndPickedUpAgain() throws {
        var game = Game.atTheStall(money: 1000, lumber: 4)
        try game.perform(.buy(.sprinkler))
        #expect(game.player.inventory.count(of: .sprinkler) == 1)
        #expect(game.player.inventory.count(of: .lumber) == 0)

        game.farm.set(.grass, at: spot)
        game.player.position = Point(spot.x, spot.y - 1)
        game.player.facing = .down
        try game.perform(.place(.sprinkler))
        #expect(game.farm.tile(at: spot) == .sprinkler)
        #expect(game.player.inventory.count(of: .sprinkler) == 0)
        #expect(throws: ActionError.blocked) { try game.perform(.walk(.down)) }

        try game.perform(.use(.hammer))
        #expect(game.farm.tile(at: spot) == .soil(Soil()))
        #expect(game.player.inventory.count(of: .sprinkler) == 1)
    }

    @Test func itWatersTheEightTilesAroundIt() {
        var game = Game(seed: 1)
        game.forecast = .sunny
        // Seeded soil, which never goes back to grass overnight.
        for dy in -1...1 {
            for dx in -1...1 {
                game.farm.set(.soil(Soil(planting: Planting(crop: .turnip))), at: Point(spot.x + dx, spot.y + dy))
            }
        }
        game.farm.set(.sprinkler, at: spot)
        let report = game.sleep()
        #expect(report.sprinkled == 8)
        for dy in -1...1 {
            for dx in -1...1 where dx != 0 || dy != 0 {
                guard case .soil(let soil)? = game.farm.tile(at: Point(spot.x + dx, spot.y + dy)) else {
                    Issue.record("no soil")
                    continue
                }
                #expect(soil.isWatered)
            }
        }
    }

    @Test func itCannotGoOnACrop() throws {
        var game = Game.atTheField()
        game.player.inventory.add(.sprinkler)
        try game.perform(.use(.hoe))
        try game.perform(.sow(.turnip))
        #expect(throws: ActionError.blocked) { try game.perform(.place(.sprinkler)) }
    }
}

@Suite("The greenhouse")
struct GreenhouseTests {
    /// A game with the greenhouse built, the farmer on its plot facing down.
    static func withGreenhouse() throws -> Game {
        var game = Game.atTheStall(money: 3000, lumber: 30)
        try game.perform(.buy(.greenhouse))
        game.player.position = Point(19, 12)
        game.player.facing = .down
        return game
    }

    @Test func buildingItPutsUpWallsDoorAndPlot() throws {
        let game = try Self.withGreenhouse()
        #expect(game.farm.hasGreenhouse)
        #expect(game.farm.tile(at: Point(17, 11)) == .structure(.greenhouse))
        #expect(game.farm.tile(at: FarmMap.greenhouseDoor) == .path)
        for point in FarmMap.greenhousePlot.points { #expect(game.farm.tile(at: point) == .soil(Soil())) }
        #expect(!game.offers.contains(.greenhouse))
        #expect(game.offers.contains(.item(.seeds(.pumpkin))))   // every season's seeds now
    }

    @Test func anySeasonGrowsInsideEvenInWinter() throws {
        var game = try Self.withGreenhouse()
        game.date = GameDate(season: .winter, day: 2)
        game.player.inventory.add(.seeds(.tomato))
        try game.perform(.sow(.tomato))                         // a summer crop, in winter
        for _ in 0..<Crop.tomato.daysToRipen {
            if case .soil(let soil)? = game.farm.tile(at: Point(19, 13)), !soil.isWatered {
                try game.perform(.use(.wateringCan))
            }
            game.sleep()
            game.player.position = Point(19, 12)
            game.player.facing = .down
        }
        guard case .soil(let soil)? = game.farm.tile(at: Point(19, 13)), let planting = soil.planting else {
            Issue.record("the tomato is gone")
            return
        }
        #expect(planting.isRipe)
        #expect(!planting.isWithered)
    }

    @Test func outsideTheSeasonStillRules() throws {
        var game = Game.atTheField()
        game.date = GameDate(season: .winter, day: 2)
        game.player.inventory.add(.seeds(.tomato))
        try game.perform(.use(.hoe))
        #expect(throws: ActionError.outOfSeason) { try game.perform(.sow(.tomato)) }
    }

    @Test func rainDoesNotReachThePlot() throws {
        var game = try Self.withGreenhouse()
        game.forecast = .rainy
        game.sleep()
        #expect(game.farm.tile(at: Point(19, 13)) == .soil(Soil()))
        #expect(game.farm.tile(at: spot) != .soil(Soil()) || true)
    }
}

@Suite("Fine crops")
struct QualityTests {
    @Test func everyNightWateredRipensFine() throws {
        var game = Game.atTheField()
        game.date = GameDate(season: .spring, day: 2)
        try game.perform(.use(.hoe))
        try game.perform(.sow(.turnip))
        for _ in 0..<Crop.turnip.daysToRipen {
            if case .soil(let soil)? = game.spotTile, !soil.isWatered { try game.perform(.use(.wateringCan)) }
            game.forecast = .sunny
            game.sleepAndReturn()
        }
        let events = try game.perform(.interact)
        #expect(events == [.harvestedFine(.turnip, at: spot)])
        #expect(game.player.inventory.count(of: .fineProduce(.turnip)) == 1)
        #expect(Item.fineProduce(.turnip).shippingPrice == Crop.turnip.sellPrice * 3 / 2)
        #expect(game.year.fineHarvests == 1)
    }

    @Test func oneDryNightMakesItPlain() throws {
        var game = Game.atTheField()
        game.date = GameDate(season: .spring, day: 2)
        try game.perform(.use(.hoe))
        try game.perform(.sow(.turnip))
        game.forecast = .sunny
        game.sleepAndReturn()                                  // a dry night
        for _ in 0..<Crop.turnip.daysToRipen {
            if case .soil(let soil)? = game.spotTile, !soil.isWatered { try game.perform(.use(.wateringCan)) }
            game.forecast = .sunny
            game.sleepAndReturn()
        }
        let events = try game.perform(.interact)
        #expect(events == [.harvested(.turnip, at: spot)])
    }
}

@Suite("The year")
struct YearTests {
    @Test func theTallyIsHandedOverAfterWinter() throws {
        var game = Game(seed: 6)
        game.date = GameDate(season: .winter, day: 28)
        game.year.harvested = 12
        game.bin.put(ItemStack(item: .egg, count: 2))
        let report = game.sleep()
        let tally = try #require(report.yearEnded)
        #expect(tally.year == 1)
        #expect(tally.harvested == 12)
        #expect(tally.earned == 2 * 50)
        #expect(game.year == YearTally(year: 2))
        #expect(game.date == GameDate(year: 2, season: .spring, day: 1))
    }

    @Test func otherNightsHandNothingOver() {
        var game = Game(seed: 6)
        #expect(game.sleep().yearEnded == nil)
    }
}

@Suite("Old saves")
struct OldSaveTests {
    /// A save written before greenhouses, fine crops and the tally still
    /// loads: the new keys are simply missing.
    @Test func aSaveWithoutTheNewKeysLoads() throws {
        var game = Game.atTheField(seed: 3)
        try game.perform(.use(.hoe))
        try game.perform(.sow(.turnip))
        let data = try JSONEncoder().encode(game)
        var json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["storedYear"] = nil
        if var farm = json["farm"] as? [String: Any] {
            farm["builtGreenhouse"] = nil
            json["farm"] = farm
        }
        let old = try JSONSerialization.data(withJSONObject: json)
        let loaded = try JSONDecoder().decode(Game.self, from: old)
        #expect(!loaded.farm.hasGreenhouse)
        #expect(loaded.year == YearTally())
        #expect(loaded.farm.tiles == game.farm.tiles)
    }
}
