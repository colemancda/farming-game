@testable import FarmEngine
import Foundation
import Testing

extension Game {
    /// Feeds every animal (as the barn would) without needing fodder.
    mutating func feedEveryone() {
        for index in barn.animals.indices { barn.animals[index].isFed = true }
    }

    /// The farmer stands just below `point`, facing it.
    mutating func face(_ point: Point) {
        player.position = Point(point.x, point.y + 1)
        player.facing = .up
    }

    var cowIndex: Int { barn.animals.firstIndex { $0.species == .cow }! }
}

@Suite("Eggs")
struct EggTests {
    @Test func eggsArePickedUpOrGoBad() throws {
        var game = Game(seed: 2)
        game.feedEveryone()
        game.sleep()
        let egg = try #require(game.barn.eggs.first)
        let count = game.barn.eggs.count
        // An animal standing on the egg would be petted instead.
        for index in game.barn.animals.indices where game.barn.animals[index].position == egg {
            game.barn.animals[index].position = Point(0, 0)
        }
        game.face(egg)
        #expect(try game.perform(.interact) == [.pickedUpEgg(at: egg)])
        #expect(game.player.inventory.count(of: .egg) == 1)
        #expect(game.barn.eggs.count == count - 1)

        let report = game.sleep()                       // nobody fed: no new eggs
        #expect(report.barn.eggsSpoiled == count - 1)
        #expect(report.barn.eggsLaid == 0)
        #expect(game.barn.eggs.isEmpty)
    }

    @Test func theIncubatorHatchesAChickThatGrowsUp() throws {
        var game = Game.atTheStall(money: 1000, lumber: 10)
        try game.perform(.buy(.incubator))
        game.player.inventory.add(.egg)
        game.player.position = Point(19, 4)
        game.player.facing = .up
        #expect(try game.perform(.incubate) == [.incubating])
        #expect(throws: ActionError.incubatorBusy) { try game.perform(.incubate) }

        var hatched = 0
        for _ in 0..<Barn.incubationDays { hatched += game.sleep().barn.chicksHatched }
        #expect(hatched == 1)
        let chick = try #require(game.barn.animals.last)
        #expect(chick.species == .chicken)
        #expect(chick.daysUntilGrown == Species.chicken.daysToGrow)

        // It grows only on fed days, and lays no eggs until grown.
        for _ in 0..<Species.chicken.daysToGrow {
            for index in game.barn.animals.indices { game.barn.animals[index].isSick = false }
            game.feedEveryone()
            game.sleep()
        }
        #expect(game.barn.animals.first { $0.id == chick.id }?.isGrown == true)
    }
}

@Suite("Milking")
struct MilkingTests {
    @Test func aCowIsMilkedOnceADayWithThePail() throws {
        var game = Game(seed: 3)
        let cow = game.cowIndex
        game.barn.animals[cow].affection = 85
        game.face(game.barn.animals[cow].position)
        let events = try game.perform(.milk)
        guard case .milked(_, let milk)? = events.first else {
            Issue.record("no milk")
            return
        }
        #expect(milk == .milk(.large))
        #expect(game.player.inventory.count(of: .milk(.large)) == 1)
        #expect(throws: ActionError.noMilk) { try game.perform(.milk) }
    }

    @Test func noPailNoMilk() {
        var game = Game(seed: 3)
        game.player.inventory.remove(.milkPail)
        game.face(game.barn.animals[game.cowIndex].position)
        #expect(throws: ActionError.noMilkPail) { try game.perform(.milk) }
    }

    @Test func anUnmilkedCowIsLessHappy() {
        var game = Game(seed: 3)
        let cow = game.cowIndex
        game.feedEveryone()
        game.barn.animals[cow].affection = 50
        game.barn.animals[cow].isSick = false
        game.sleep()
        #expect(game.barn.animals[cow].affection == 50 - 2 + 1)
    }
}

@Suite("Calves")
struct CalfTests {
    @Test func theVetNeedsAHappyCow() throws {
        var game = Game.atTheStall(money: 2000)
        game.barn.animals[game.cowIndex].affection = Barn.breedingAffection - 1
        #expect(throws: ActionError.noCowReady) { try game.perform(.buy(.vetVisit)) }
        #expect(game.player.money == 2000)

        game.barn.animals[game.cowIndex].affection = Barn.breedingAffection
        let events = try game.perform(.buy(.vetVisit))
        guard case .expecting(let cow)? = events.last else {
            Issue.record("not expecting")
            return
        }
        #expect(cow.daysUntilBirth == Barn.pregnancyDays)
        #expect(!game.barn.animals[game.cowIndex].givesMilk)
    }

    @Test func aCalfIsBornWhenThereIsRoom() {
        var game = Game(seed: 5)
        game.barn.animals[game.cowIndex].daysUntilBirth = 1
        let report = game.sleep()
        #expect(report.barn.calvesBorn == 1)
        let calf = game.barn.animals.last!
        #expect(calf.species == .cow)
        #expect(!calf.isGrown)
        #expect(!game.barn.animals[game.cowIndex].isExpecting)
    }

    @Test func aFullBarnMakesTheCalfWait() {
        var game = Game(seed: 5)
        game.barn.capacity = game.barn.animals.count
        game.barn.animals[game.cowIndex].daysUntilBirth = 1
        let report = game.sleep()
        #expect(report.barn.calvesBorn == 0)
        #expect(game.barn.animals[game.cowIndex].daysUntilBirth == 1)
    }
}

@Suite("Old saves and animals")
struct OldAnimalSaveTests {
    @Test func animalsFromAnOlderSaveLoad() throws {
        let game = Game(seed: 7)
        let data = try JSONEncoder().encode(game)
        var json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        var barn = try #require(json["barn"] as? [String: Any])
        barn["incubator"] = nil
        barn["floorEggs"] = nil
        barn["animals"] = (barn["animals"] as? [[String: Any]])?.map { animal in
            var animal = animal
            animal["daysUntilGrown"] = nil
            animal["daysUntilBirth"] = nil
            animal["milked"] = nil
            return animal
        }
        json["barn"] = barn
        let loaded = try JSONDecoder().decode(Game.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(loaded.barn.animals == game.barn.animals)
        #expect(loaded.barn.eggs.isEmpty)
        #expect(loaded.barn.incubator == nil)
    }
}
