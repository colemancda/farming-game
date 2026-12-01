import FarmEngine
@testable import FarmScene
import Foundation
import Testing

@Suite("Save file")
struct SaveStoreTests {
    @Test func savesLoadsAndDeletes() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("farm-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("save.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        #expect(SaveStore.load(from: url) == nil)
        var game = Game(seed: 8)
        game.sleep()
        try SaveStore.save(game, to: url)
        let loaded = try #require(SaveStore.load(from: url))
        #expect(loaded.date == game.date)
        #expect(loaded.farm.tiles == game.farm.tiles)

        SaveStore.delete(at: url)
        #expect(SaveStore.load(from: url) == nil)
    }

    @Test func aDamagedFileIsIgnored() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("farm-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("not a farm".utf8).write(to: url)
        #expect(SaveStore.load(from: url) == nil)
    }
}
