public enum Species: Sendable, Equatable, Codable {
    /// A grown hen lays an egg on the pen's floor each night it was fed.
    case chicken
    /// A grown cow gives milk once a day, with the milk pail; the happier,
    /// the better the milk.
    case cow

    /// Fed days a newborn needs to grow up.
    public var daysToGrow: Int {
        switch self {
        case .chicken: 7
        case .cow: 14
        }
    }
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
    /// Fed days left until a chick or a calf is grown; `nil` once grown.
    public internal(set) var daysUntilGrown: Int?
    /// Days left until an expecting cow has her calf; `nil` when she isn't
    /// expecting.
    public internal(set) var daysUntilBirth: Int?
    /// Saved only when true (older saves have no milking).
    private var milked: Bool?

    public init(id: Int, species: Species, position: Point, affection: Int = 30, daysUntilGrown: Int? = nil) {
        self.id = id
        self.species = species
        self.position = position
        self.affection = affection
        self.daysUntilGrown = daysUntilGrown
    }

    public var isGrown: Bool { daysUntilGrown == nil }
    public var isExpecting: Bool { daysUntilBirth != nil }

    /// Milked today already.
    public internal(set) var wasMilked: Bool {
        get { milked ?? false }
        set { milked = newValue ? true : nil }
    }

    /// A grown, healthy cow that isn't expecting gives milk once a day.
    public var givesMilk: Bool {
        species == .cow && isGrown && !isExpecting && !isSick
    }
}

/// What happened in the barn overnight.
public struct BarnNight: Equatable, Sendable {
    /// Eggs laid on the pen's floor.
    public var eggsLaid = 0
    /// Eggs left on the floor since yesterday, gone bad.
    public var eggsSpoiled = 0
    public var fellSick = 0
    public var recovered = 0
    /// Chicks and calves that grew up.
    public var grewUp = 0
    public var calvesBorn = 0
    public var chicksHatched = 0
}

/// The egg incubator in the barn: one egg at a time.
public struct Incubator: Equatable, Sendable, Codable {
    /// Nights left until the egg in it hatches; `nil` when it's empty.
    public internal(set) var daysUntilHatch: Int?

    public var isEmpty: Bool { daysUntilHatch == nil }
}

/// The animals, their eggs on the pen's floor, and the incubator.
public struct Barn: Sendable, Codable {
    public static let incubationDays = 3
    public static let pregnancyDays = 14
    /// The affection a cow needs before the vet will help her have a calf.
    public static let breedingAffection = 60

    public internal(set) var animals: [Animal]
    /// Eggs and milk from older saves, collected at the barn.
    public internal(set) var waiting: [Item] = []
    /// How many animals fit, young ones included (see `Game.barnCapacity`).
    public internal(set) var capacity = Game.barnCapacity.standard
    /// The incubator, once bought.
    public internal(set) var incubator: Incubator?
    /// Saved only when there are some (older saves have none).
    private var floorEggs: [Point]?

    public init(animals: [Animal]) {
        self.animals = animals
    }

    /// Eggs lying on the pen's floor, waiting to be picked up today.
    public internal(set) var eggs: [Point] {
        get { floorEggs ?? [] }
        set { floorEggs = newValue.isEmpty ? nil : newValue }
    }

    public var hasRoom: Bool { animals.count < capacity }

    public func animal(at point: Point) -> Animal? {
        for animal in animals where animal.position == point { return animal }
        return nil
    }

    /// The first tile of `pen` (row by row) with no animal and no egg on it.
    func freeSpot(in pen: Rect) -> Point? {
        for point in pen.points where animal(at: point) == nil && !eggs.contains(point) { return point }
        return nil
    }

    /// The free tile of `pen` closest to `point`, for a hen's egg.
    func nestSpot(near point: Point, in pen: Rect) -> Point? {
        var best: Point?
        var bestDistance = Int.max
        for spot in pen.points where !eggs.contains(spot) && (spot == point || animal(at: spot) == nil) {
            let distance = abs(spot.x - point.x) + abs(spot.y - point.y)
            if distance < bestDistance {
                best = spot
                bestDistance = distance
            }
        }
        return best
    }

    /// A new animal at `point`: a bought one is grown but a little shy
    /// (affection 20); a newborn starts young and well loved (affection 50).
    mutating func adopt(_ species: Species, at point: Point, newborn: Bool = false) -> Animal {
        var id = 1
        for animal in animals { id = max(id, animal.id + 1) }
        let animal = Animal(id: id, species: species, position: point, affection: newborn ? 50 : 20,
                            daysUntilGrown: newborn ? species.daysToGrow : nil)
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

    /// Picks up the egg at `point`, if there is one.
    mutating func pickUpEgg(at point: Point) -> Bool {
        guard let index = eggs.firstIndex(of: point) else { return false }
        eggs.remove(at: index)
        return true
    }

    /// Milks the cow at `point`, if she gives milk and hasn't been milked
    /// today. Returns the milk, graded by her affection.
    mutating func milk(at point: Point) -> Item? {
        guard let index = animals.firstIndex(where: { $0.position == point }),
              animals[index].givesMilk, !animals[index].wasMilked
        else { return nil }
        animals[index].wasMilked = true
        return .milk(MilkGrade.forAffection(animals[index].affection))
    }

    /// The vet's visit: the happiest grown, healthy cow that isn't
    /// expecting yet starts expecting a calf — if one is happy enough.
    mutating func breedHappiestCow() -> Animal? {
        var chosen: Int?
        for index in animals.indices {
            let cow = animals[index]
            guard cow.species == .cow, cow.isGrown, !cow.isExpecting, !cow.isSick,
                  cow.affection >= Self.breedingAffection
            else { continue }
            if chosen == nil || cow.affection > animals[chosen!].affection { chosen = index }
        }
        guard let chosen else { return nil }
        animals[chosen].daysUntilBirth = Self.pregnancyDays
        return animals[chosen]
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

    /// The barn overnight:
    ///
    /// 1. Eggs nobody picked up yesterday go bad.
    /// 2. Every animal:
    ///    - Fed: affection +1. A sick one has an even chance to get better.
    ///      A healthy grown hen lays an egg on the floor near her; a healthy
    ///      chick or calf grows a day.
    ///    - Hungry: affection −6, and a healthy animal has a 1 in 4 chance
    ///      to fall sick. The young don't grow.
    ///    - A cow that could have been milked but wasn't: affection −2.
    ///    - Petted: affection +3.
    ///    - Expecting: a day closer to her calf.
    /// 3. Calves are born and the incubator's egg hatches — when the barn
    ///    has room; otherwise they wait for it.
    mutating func passNight(pen: Rect, dice: inout Dice) -> BarnNight {
        var report = BarnNight()
        report.eggsSpoiled = eggs.count
        eggs = []
        var calves = 0
        for index in animals.indices {
            var animal = animals[index]
            if animal.givesMilk && !animal.wasMilked { animal.affection -= 2 }
            if animal.isFed {
                animal.affection += 1
                if animal.isSick {
                    if dice.chance(percent: 50) {
                        animal.isSick = false
                        report.recovered += 1
                    }
                } else if let days = animal.daysUntilGrown {
                    animal.daysUntilGrown = days > 1 ? days - 1 : nil
                    if animal.isGrown { report.grewUp += 1 }
                } else if animal.species == .chicken, let nest = nestSpot(near: animal.position, in: pen) {
                    eggs.append(nest)
                    report.eggsLaid += 1
                }
            } else {
                animal.affection -= 6
                if !animal.isSick && dice.chance(percent: 25) {
                    animal.isSick = true
                    report.fellSick += 1
                }
            }
            if let days = animal.daysUntilBirth {
                if days > 1 {
                    animal.daysUntilBirth = days - 1
                } else if animals.count + calves < capacity {
                    animal.daysUntilBirth = nil
                    calves += 1
                }
            }
            if animal.wasPetted { animal.affection += 3 }
            animal.affection = min(100, max(0, animal.affection))
            animal.isFed = false
            animal.wasPetted = false
            animal.wasMilked = false
            animals[index] = animal
        }
        for _ in 0..<calves {
            guard let spot = freeSpot(in: pen) else { break }
            _ = adopt(.cow, at: spot, newborn: true)
            report.calvesBorn += 1
        }
        if let days = incubator?.daysUntilHatch {
            if days > 1 {
                incubator?.daysUntilHatch = days - 1
            } else if hasRoom, let spot = freeSpot(in: pen) {
                incubator?.daysUntilHatch = nil
                _ = adopt(.chicken, at: spot, newborn: true)
                report.chicksHatched += 1
            }
        }
        return report
    }
}
