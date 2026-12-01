/// The farmer's tools. Each swing works on the tile the farmer faces.
public enum Tool: CaseIterable, Sendable, Equatable {
    /// Grass in the field → soil. Also clears a withered crop.
    case hoe
    /// Waters one tile of soil; refilled at the pond.
    case wateringCan
    /// Cuts weeds; clears a withered crop.
    case sickle
    /// Breaks stones.
    case hammer
    /// Chops stumps (several blows), giving lumber.
    case axe

    public var staminaCost: Int {
        switch self {
        case .hoe, .hammer, .axe: 2
        case .wateringCan, .sickle: 1
        }
    }
}

/// The farmer.
public struct Player: Sendable {
    public static let canCapacity = 20

    public internal(set) var position: Point
    public internal(set) var facing: Direction
    public internal(set) var stamina: Stamina
    public internal(set) var money: Int
    public internal(set) var inventory: Inventory
    /// Water left in the can: one tile per use.
    public internal(set) var water: Int

    /// The tile in front of the farmer: what tools and interactions act on.
    public var target: Point {
        position.moved(facing)
    }
}

/// Where shipped goods wait until they are paid for, the next morning.
public struct ShippingBin: Sendable {
    public internal(set) var stacks: [ItemStack] = []

    /// What the bin will pay tomorrow.
    public var value: Int {
        var total = 0
        for stack in stacks { total += (stack.item.shippingPrice ?? 0) * stack.count }
        return total
    }

    mutating func put(_ stack: ItemStack) {
        for index in stacks.indices where stacks[index].item == stack.item {
            stacks[index].count += stack.count
            return
        }
        stacks.append(stack)
    }

    /// Empties the bin; returns the payment.
    mutating func empty() -> Int {
        defer { stacks = [] }
        return value
    }
}
