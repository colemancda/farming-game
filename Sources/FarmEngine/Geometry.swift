/// A tile position on the farm.
///
/// `x` grows to the right and `y` grows downward: row 0 is the top edge of
/// the map. Renderers flip `y` if their origin is at the bottom.
public struct Point: Equatable, Sendable, Codable {
    public var x: Int
    public var y: Int

    public init(_ x: Int, _ y: Int) {
        self.x = x
        self.y = y
    }

    /// The neighboring tile in `direction`.
    public func moved(_ direction: Direction) -> Point {
        Point(x + direction.dx, y + direction.dy)
    }
}

/// The four ways the farmer (and the animals) can face and walk.
public enum Direction: CaseIterable, Sendable, Codable {
    case up, down, left, right

    public var dx: Int {
        switch self {
        case .left: -1
        case .right: 1
        case .up, .down: 0
        }
    }

    public var dy: Int {
        switch self {
        case .up: -1
        case .down: 1
        case .left, .right: 0
        }
    }
}

/// A rectangle of tiles: the field, a building's footprint, the animal pen.
public struct Rect: Equatable, Sendable, Codable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public func contains(_ point: Point) -> Bool {
        point.x >= x && point.x < x + width && point.y >= y && point.y < y + height
    }

    /// Every tile in the rectangle, row by row from the top.
    public var points: [Point] {
        var result: [Point] = []
        result.reserveCapacity(width * height)
        for row in y..<(y + height) {
            for column in x..<(x + width) {
                result.append(Point(column, row))
            }
        }
        return result
    }

    /// Whether `point` lies on the rectangle's outer ring of tiles.
    public func isOnBorder(_ point: Point) -> Bool {
        contains(point)
            && (point.x == x || point.x == x + width - 1 || point.y == y || point.y == y + height - 1)
    }
}
