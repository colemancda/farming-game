public enum Species: Sendable, Equatable, Codable {
    /// Lays an egg each morning after a day it was fed.
    case chicken
    /// Gives milk each morning after a day it was fed; the happier, the
    /// better the milk.
    case cow
}

/// One animal living in the pen.
public struct Animal: Equatable, Sendable, Codable {
    public let id: Int
    public let species: Species
    public internal(set) var position: Point
    /// 0 ... 100. Feeding and petting raise it; a hungry day lowers it a lot.
    public internal(set) var affection: Int
    public internal(set) var isFed = false
    public internal(set) var wasPetted = false
    /// A sick animal makes nothing until it recovers.
    public internal(set) var isSick = false

    public init(id: Int, species: Species, position: Point, affection: Int = 30) {
        self.id = id
        self.species = species
        self.position = position
        self.affection = affection
    }
}

/// What happened in the barn overnight.
public struct BarnNight: Equatable, Sendable {
    public var products = 0
    public var fellSick = 0
    public var recovered = 0
}

/// The animals and what they made that is waiting to be collected.
public struct Barn: Sendable, Codable {
    public internal(set) var animals: [Animal]
    /// Eggs and milk made overnight, collected at the barn.
    public internal(set) var waiting: [Item] = []
    /// How many animals fit (see `Game.barnCapacity`).
    public internal(set) var capacity = Game.barnCapacity.standard

    public init(animals: [Animal]) {
        self.animals = animals
    }

    public func animal(at point: Point) -> Animal? {
        for animal in animals where animal.position == point { return animal }
        return nil
    }

    /// The first tile of `pen` (row by row) with no animal on it.
    func freeSpot(in pen: Rect) -> Point? {
        for point in pen.points where animal(at: point) == nil { return point }
        return nil
    }

    /// A new animal at `point`, a little shy at first (affection 20).
    mutating func adopt(_ species: Species, at point: Point) -> Animal {
        var id = 1
        for animal in animals { id = max(id, animal.id + 1) }
        let animal = Animal(id: id, species: species, position: point, affection: 20)
        animals.append(animal)
        return animal
    }

    /// Every animal gains `amount` affection (at most 100).
    mutating func cheer(by amount: Int) {
        for index in animals.indices {
            animals[index].affection = min(100, animals[index].affection + amount)
        }
    }

    /// Feeds every hungry animal one portion of fodder from `inventory`,
    /// while it lasts. Returns how many were fed.
    mutating func feed(from inventory: inout Inventory) -> Int {
        var fed = 0
        for index in animals.indices where !animals[index].isFed {
            guard inventory.remove(.fodder) else { break }
            animals[index].isFed = true
            fed += 1
        }
        return fed
    }

    mutating func collect() -> [Item] {
        defer { waiting = [] }
        return waiting
    }

    /// Pets the animal at `point` (once a day counts). Returns it.
    mutating func pet(at point: Point) -> Animal? {
        for index in animals.indices where animals[index].position == point {
            animals[index].wasPetted = true
            return animals[index]
        }
        return nil
    }

    /// Every animal has a 1 in 3 chance to take a step inside `pen`, never
    /// onto `blocked` or another animal.
    mutating func wander(in pen: Rect, avoiding blocked: Point, dice: inout Dice) {
        for index in animals.indices where dice.roll(below: 3) == 0 {
            let direction = Direction.allCases[dice.roll(below: 4)]
            let next = animals[index].position.moved(direction)
            if pen.contains(next) && next != blocked && animal(at: next) == nil {
                animals[index].position = next
            }
        }
    }

    /// The barn overnight, for every animal:
    ///
    /// - Fed: affection +1. A healthy animal makes its product; a sick one
    ///   has an even chance to get better instead.
    /// - Hungry: affection −6, and a healthy animal has a 1 in 4 chance to
    ///   fall sick.
    /// - Petted: affection +3.
    ///
    /// Then the day's feeding and petting are forgotten.
    mutating func passNight(dice: inout Dice) -> BarnNight {
        var report = BarnNight()
        for index in animals.indices {
            var animal = animals[index]
            if animal.isFed {
                animal.affection += 1
                if animal.isSick {
                    if dice.chance(percent: 50) {
                        animal.isSick = false
                        report.recovered += 1
                    }
                } else {
                    waiting.append(Self.product(of: animal))
                    report.products += 1
                }
            } else {
                animal.affection -= 6
                if !animal.isSick && dice.chance(percent: 25) {
                    animal.isSick = true
                    report.fellSick += 1
                }
            }
            if animal.wasPetted { animal.affection += 3 }
            animal.affection = min(100, max(0, animal.affection))
            animal.isFed = false
            animal.wasPetted = false
            animals[index] = animal
        }
        return report
    }

    static func product(of animal: Animal) -> Item {
        switch animal.species {
        case .chicken: .egg
        case .cow: .milk(MilkGrade.forAffection(animal.affection))
        }
    }
}
