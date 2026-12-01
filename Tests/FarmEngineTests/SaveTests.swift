@testable import FarmEngine
import Foundation
import Testing

@Suite("Saving")
struct SaveTests {
    /// A game saved and loaded goes on exactly as if it had never stopped:
    /// the farm, the farmer, the animals and the dice all come back.
    @Test func aLoadedGamePlaysOnTheSame() throws {
        var game = Game.atTheField(seed: 21)
        try game.perform(.use(.hoe))
        try game.perform(.sow(.turnip))
        try game.perform(.use(.wateringCan))
        game.sleepAndReturn()
        game.passTime(minutes: 95)

        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(game)
        var loaded = try JSONDecoder().decode(Game.self, from: data)
        #expect(try encoder.encode(loaded) == data)

        for _ in 0..<6 {
            game.sleepAndReturn()
            loaded.sleepAndReturn()
        }
        #expect(loaded.farm.tiles == game.farm.tiles)
        #expect(loaded.date == game.date)
        #expect(loaded.weather == game.weather)
        #expect(loaded.player.money == game.player.money)
        #expect(loaded.barn.animals == game.barn.animals)
    }
}
