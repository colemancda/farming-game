/// Tilled ground.
public struct Soil: Equatable, Sendable, Codable {
    /// Watered today (by the can, or by the morning's rain). Dries every
    /// night.
    public internal(set) var isWatered: Bool
    public internal(set) var planting: Planting?

    public init(isWatered: Bool = false, planting: Planting? = nil) {
        self.isWatered = isWatered
        self.planting = planting
    }
}

/// The buildings on the farm. Each covers a rectangle of tiles; facing any
/// of them and interacting uses it.
public struct Structure: Equatable, Sendable, Codable {
    public enum Kind: Sendable, Equatable, Codable {
        /// Interact to go to bed (ends the day).
        case house
        /// Interact to feed the animals and collect what they made.
        case barn
        /// Interact to drop in everything that sells; paid the next morning.
        case shippingBin
        /// Faced to buy seeds and fodder, 9:00 to 17:00.
        case stall
        /// Glass walls around a small plot where any season's crop grows
        /// (see `FarmMap.greenhouseSite`).
        case greenhouse
    }

    public let kind: Kind
    public let area: Rect
}

/// One square of the farm.
public enum Tile: Equatable, Sendable, Codable {
    case grass
    /// Grows on untended grass in the field; the sickle cuts it.
    case weeds
    /// The hammer breaks it.
    case stone
    /// Takes several axe blows; gives lumber.
    case stump(hitsLeft: Int)
    case soil(Soil)
    /// The pond: the watering can is refilled here.
    case water
    case path
    case fence
    case structure(Structure.Kind)
    /// Waters the eight tiles around it every morning; the hammer picks it
    /// back up.
    case sprinkler

    /// Whether the farmer can stand on it.
    public var isWalkable: Bool {
        switch self {
        case .grass, .weeds, .soil, .path: true
        case .stone, .stump, .water, .fence, .structure, .sprinkler: false
        }
    }
}

/// The farm: a grid of tiles, the buildings, the field and the pen.
public struct FarmMap: Sendable, Codable {
    public let width: Int
    public let height: Int
    public internal(set) var tiles: [Tile]
    public internal(set) var structures: [Structure]
    /// The only place where the soil can be tilled; it starts overgrown
    /// and weeds keep coming back to it.
    public let field: Rect
    /// Where the animals roam (inside the pen's fence).
    public let pen: Rect
    /// Where the farmer stands each morning, at the house's door.
    public let doorstep: Point
    /// Saved only once it is built (older saves have no greenhouse).
    private var builtGreenhouse: Bool?

    /// Where the greenhouse goes when it is built: glass walls on the
    /// outer ring, the door in the middle of the bottom wall, and a 3 × 3
    /// plot inside.
    public static let greenhouseSite = Rect(x: 17, y: 11, width: 5, height: 5)
    public static let greenhouseDoor = Point(19, 15)
    public static let greenhousePlot = Rect(x: 18, y: 12, width: 3, height: 3)

    public var hasGreenhouse: Bool { builtGreenhouse ?? false }

    /// Whether `point` is on the greenhouse's plot (once it is built).
    public func isInGreenhouse(_ point: Point) -> Bool {
        hasGreenhouse && Self.greenhousePlot.contains(point)
    }

    /// Puts up the greenhouse on its site.
    mutating func buildGreenhouse() {
        let site = Self.greenhouseSite
        for point in site.points {
            if point == Self.greenhouseDoor {
                set(.path, at: point)
            } else if site.isOnBorder(point) {
                set(.structure(.greenhouse), at: point)
            } else {
                set(.soil(Soil()), at: point)
            }
        }
        structures.append(Structure(kind: .greenhouse, area: site))
        builtGreenhouse = true
    }

    public func contains(_ point: Point) -> Bool {
        point.x >= 0 && point.x < width && point.y >= 0 && point.y < height
    }

    /// The tile at `point`, or `nil` off the map.
    public func tile(at point: Point) -> Tile? {
        contains(point) ? tiles[point.y * width + point.x] : nil
    }

    mutating func set(_ tile: Tile, at point: Point) {
        precondition(contains(point), "off the map")
        tiles[point.y * width + point.x] = tile
    }

    func point(atIndex index: Int) -> Point {
        Point(index % width, index / width)
    }
}

extension FarmMap {
    /// The farm every game starts on.
    ///
    /// ```
    ///  fence all around
    ///  house (top left)   stall (top middle)   barn (top right)
    ///  a path across, the shipping bin by the path
    ///  the field (middle, overgrown)            the pen (right)
    ///  the pond (bottom left)
    /// ```
    ///
    /// The layout is fixed; what grows in the field (weeds, stones, stumps)
    /// is rolled on `dice`.
    public static func starter(dice: inout Dice) -> FarmMap {
        let width = 24
        let height = 18
        let house = Structure(kind: .house, area: Rect(x: 2, y: 1, width: 4, height: 3))
        let bin = Structure(kind: .shippingBin, area: Rect(x: 7, y: 3, width: 1, height: 1))
        let stall = Structure(kind: .stall, area: Rect(x: 11, y: 1, width: 2, height: 2))
        let barn = Structure(kind: .barn, area: Rect(x: 17, y: 1, width: 5, height: 3))
        let penFence = Rect(x: 16, y: 5, width: 6, height: 5)
        let gate = Point(19, 5)
        let pond = Rect(x: 1, y: 13, width: 3, height: 3)
        let field = Rect(x: 5, y: 6, width: 10, height: 10)
        let outer = Rect(x: 0, y: 0, width: width, height: height)

        var map = FarmMap(
            width: width,
            height: height,
            tiles: Array(repeating: .grass, count: width * height),
            structures: [house, bin, stall, barn],
            field: field,
            pen: Rect(x: penFence.x + 1, y: penFence.y + 1, width: penFence.width - 2, height: penFence.height - 2),
            doorstep: Point(3, 4)
        )
        for point in outer.points where outer.isOnBorder(point) { map.set(.fence, at: point) }
        for x in 1..<(width - 1) { map.set(.path, at: Point(x, 4)) }
        for point in penFence.points where penFence.isOnBorder(point) { map.set(.fence, at: point) }
        map.set(.path, at: gate)
        for point in pond.points { map.set(.water, at: point) }
        for structure in map.structures {
            for point in structure.area.points { map.set(.structure(structure.kind), at: point) }
        }
        // The field starts overgrown.
        for point in field.points {
            let tile = dice.pick([(Tile.grass, 55), (.weeds, 30), (.stone, 10), (.stump(hitsLeft: 3), 5)])
            map.set(tile, at: point)
        }
        return map
    }
}
