@testable import FarmEngine
@testable import FarmScene
import Foundation
import ImageIO
import SpriteKit
import Testing
import UniformTypeIdentifiers

/// Renders the scene offscreen. With SCENE_SNAPSHOT_DIR set, the pictures
/// are written there to look at.
@MainActor
@Suite("Snapshots")
struct SnapshotTests {
    func render(_ scene: FarmScene, name: String) throws {
        let view = SKView(frame: CGRect(origin: .zero, size: scene.size))
        view.presentScene(scene)
        // What the camera shows (the HUD rides on the camera).
        let texture = try #require(view.texture(from: scene, crop: scene.visibleRect))
        let image = texture.cgImage()
        #expect(image.width > 0)
        if let dir = ProcessInfo.processInfo.environment["SCENE_SNAPSHOT_DIR"] {
            let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
            let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, image, nil)
            CGImageDestinationFinalize(destination)
        }
    }

    @Test func theStallMenu() throws {
        let scene = FarmScene(seed: 4)
        scene.saveURL = nil
        scene.stallMenu.show(scene.game)
        try render(scene, name: "stall-menu")
    }

    @Test func theRucksack() throws {
        var game = Game(seed: 4)
        game.player.inventory.add(.produce(.turnip), count: 3)
        game.player.inventory.add(.produce(.pumpkin))
        game.player.inventory.add(.seeds(.potato), count: 2)
        game.player.inventory.add(.egg, count: 2)
        game.player.inventory.add(.milk(.large))
        game.player.inventory.add(.lumber, count: 12)
        game.player.upgradedTools = [.hoe, .axe]
        let scene = FarmScene(game: game)
        scene.saveURL = nil
        scene.rucksack.show(scene.game)
        try render(scene, name: "rucksack")
    }

    @Test func fallRain() throws {
        var game = Game(seed: 4)
        game.date = GameDate(season: .fall, day: 3)
        game.weather = .rainy
        let scene = FarmScene(game: game)
        scene.saveURL = nil
        try render(scene, name: "fall-rain")
    }

    @Test func winterSnowWithASickChicken() throws {
        var game = Game(seed: 4)
        game.date = GameDate(season: .winter, day: 10)
        game.weather = .snowy
        game.barn.animals[0].isSick = true
        let scene = FarmScene(game: game)
        scene.saveURL = nil
        try render(scene, name: "winter-snow")
    }

    @Test func greenhouseSprinklerAndTheYear() throws {
        var game = Game(seed: 4)
        game.farm.buildGreenhouse()
        game.farm.set(.soil(Soil(isWatered: true, planting: Planting(crop: .tomato))), at: Point(18, 12))
        game.farm.set(.sprinkler, at: Point(8, 10))
        for point in [Point(7, 9), Point(8, 9), Point(9, 9), Point(7, 10), Point(9, 10), Point(7, 11), Point(8, 11), Point(9, 11)] {
            game.farm.set(.soil(Soil(isWatered: true)), at: point)
        }
        let scene = FarmScene(game: game)
        scene.saveURL = nil
        var tally = YearTally(year: 1)
        tally.shipped = 214
        tally.earned = 18_350
        tally.harvested = 260
        tally.fineHarvests = 171
        tally.animalProducts = 302
        tally.purchases = 41
        scene.yearPanel.show(tally)
        try render(scene, name: "greenhouse-year")
    }

    @Test func thePenWithEggsYoungAndAnExpectingCow() throws {
        var game = Game(seed: 4)
        game.barn.capacity = 8
        let pen = game.farm.pen
        let cow = game.barn.animals.firstIndex { $0.species == .cow }!
        game.barn.animals[cow].daysUntilBirth = 9
        _ = game.barn.adopt(.chicken, at: Point(pen.x + 3, pen.y), newborn: true)
        _ = game.barn.adopt(.cow, at: Point(pen.x + 1, pen.y + 2), newborn: true)
        game.barn.eggs = [Point(pen.x + 1, pen.y), Point(pen.x + 2, pen.y + 2)]
        game.barn.incubator = Incubator(daysUntilHatch: 2)
        let scene = FarmScene(game: game)
        scene.saveURL = nil
        try render(scene, name: "pen-life")
    }

    @Test func theAnimalsUpClose() throws {
        var game = Game(seed: 4)
        game.barn.capacity = 8
        let pen = game.farm.pen
        let cow = game.barn.animals.firstIndex { $0.species == .cow }!
        game.barn.animals[cow].daysUntilBirth = 6
        game.barn.animals[0].isSick = true
        _ = game.barn.adopt(.chicken, at: Point(pen.x + 3, pen.y), newborn: true)
        _ = game.barn.adopt(.cow, at: Point(pen.x + 1, pen.y + 2), newborn: true)
        game.barn.eggs = [Point(pen.x + 2, pen.y + 1)]
        game.player.position = Point(pen.x + 1, pen.y + 4)
        game.player.facing = .up
        let scene = FarmScene(game: game)
        scene.saveURL = nil
        try render(scene, name: "animals")
    }
}
