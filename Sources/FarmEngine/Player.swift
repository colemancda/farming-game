/// The farmer's tools. Each swing works on the tile the farmer faces.
///
/// Every tool can be upgraded once at the stall (`Offer.upgrade`):
///
/// | tool  | plain                     | upgraded                         |
/// |-------|---------------------------|----------------------------------|
/// | hoe   | 2 stamina a swing         | 1 stamina                        |
/// | can   | holds 20                  | holds 40                         |
/// | sickle| cuts the tile in front    | cuts three tiles side by side    |
/// | hammer| 2 stamina a swing         | 1 stamina                        |
/// | axe   | one blow on a stump       | counts as two blows              |
public enum Tool: CaseIterable, Sendable, Equatable, Codable {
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

    /// Stamina for one swing of the plain tool.
    public var staminaCost: Int {
        switch self {
        case .hoe, .hammer, .axe: 2
        case .wateringCan, .sickle: 1
        }
    }
}

/// The farmer.
public struct Player: Sendable, Codable {
    public internal(set) var position: Point
    public internal(set) var facing: Direction
    public internal(set) var stamina: Stamina
    public internal(set) var money: Int
    public internal(set) var inventory: Inventory
    /// Water left in the can: one tile per use.
    public internal(set) var water: Int
    /// Tools bought better at the stall.
    public internal(set) var upgradedTools: [Tool] = []

    /// The tile in front of the farmer: what tools and interactions act on.
    public var target: Point {
        position.moved(facing)
    }

    public func isUpgraded(_ tool: Tool) -> Bool {
        upgradedTools.contains(tool)
    }

    /// How much the watering can holds: 20, or 40 once upgraded.
    public var waterCapacity: Int {
        isUpgraded(.wateringCan) ? 40 : 20
    }

    /// Stamina for one swing of `tool` as the farmer has it.
    public func staminaCost(of tool: Tool) -> Int {
        switch tool {
        case .hoe, .hammer, .axe: isUpgraded(tool) ? 1 : tool.staminaCost
        case .wateringCan, .sickle: tool.staminaCost
        }
    }
}

/// Where shipped goods wait until they are paid for, the next morning.
public struct ShippingBin: Sendable, Codable {
    public internal(set) var stacks: [ItemStack] = []

    /// What the bin holds is worth at the usual prices.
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

    /// Empties the bin; returns the payment, with the bonus of the day's
    /// festival if there is one (see `Festival`).
    mutating func empty(festival: Festival?) -> Int {
        defer { stacks = [] }
        var total = 0
        for stack in stacks {
            let base = (stack.item.shippingPrice ?? 0) * stack.count
            switch festival {
            case .marketDay?:
                total += base * 5 / 4
            case .pumpkinWeighIn? where stack.item == .produce(.pumpkin):
                total += base * 3
            default:
                total += base
            }
        }
        return total
    }
}
