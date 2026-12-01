/// Things the farmer carries in the rucksack.
public enum Item: Equatable, Sendable, Codable {
    /// A harvested crop.
    case produce(Crop)
    /// A fine crop (★): it was watered every night it grew.
    case fineProduce(Crop)
    /// Bought at the stall; placed on the farm.
    case sprinkler
    /// For milking a cow once a day.
    case milkPail
    /// A packet of seeds; sows one tile.
    case seeds(Crop)
    case egg
    case milk(MilkGrade)
    /// Animal feed: one portion a day per animal.
    case fodder
    /// From chopping stumps.
    case lumber

    /// What the shipping bin pays for one, or `nil` if it can't be shipped.
    public var shippingPrice: Int? {
        switch self {
        case .produce(let crop): crop.sellPrice
        case .fineProduce(let crop): crop.sellPrice * 3 / 2
        case .egg: 50
        case .milk(let grade): grade.price
        case .seeds, .fodder, .lumber, .sprinkler, .milkPail: nil
        }
    }

    /// What the stall charges for one, or `nil` if it doesn't sell it.
    public var stallPrice: Int? {
        switch self {
        case .seeds(let crop): crop.seedPrice
        case .fodder: 15
        case .lumber: 40
        case .produce, .fineProduce, .egg, .milk, .sprinkler, .milkPail: nil
        }
    }
}

/// Milk is better the happier the cow (`Animal.affection`).
public enum MilkGrade: Int, Comparable, Sendable, Codable {
    case small, medium, large

    public var price: Int {
        switch self {
        case .small: 100
        case .medium: 150
        case .large: 200
        }
    }

    static func forAffection(_ affection: Int) -> MilkGrade {
        if affection >= 80 { return .large }
        if affection >= 40 { return .medium }
        return .small
    }

    public static func < (lhs: MilkGrade, rhs: MilkGrade) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Some number of one item.
public struct ItemStack: Equatable, Sendable, Codable {
    public let item: Item
    public internal(set) var count: Int

    public init(item: Item, count: Int) {
        self.item = item
        self.count = count
    }
}

/// The rucksack: stacks of items, in the order they were first picked up.
public struct Inventory: Equatable, Sendable, Codable {
    public private(set) var stacks: [ItemStack] = []

    public init() {}

    public func count(of item: Item) -> Int {
        for stack in stacks where stack.item == item { return stack.count }
        return 0
    }

    public mutating func add(_ item: Item, count: Int = 1) {
        guard count > 0 else { return }
        for index in stacks.indices where stacks[index].item == item {
            stacks[index].count += count
            return
        }
        stacks.append(ItemStack(item: item, count: count))
    }

    /// Takes `count` of `item` out; `false` (and nothing taken) if there
    /// aren't that many.
    @discardableResult
    public mutating func remove(_ item: Item, count: Int = 1) -> Bool {
        for index in stacks.indices where stacks[index].item == item {
            guard stacks[index].count >= count else { return false }
            stacks[index].count -= count
            if stacks[index].count == 0 { stacks.remove(at: index) }
            return true
        }
        return count == 0
    }

    /// Takes out every stack the shipping bin accepts.
    mutating func removeShippable() -> [ItemStack] {
        var shipped: [ItemStack] = []
        var kept: [ItemStack] = []
        for stack in stacks {
            if stack.item.shippingPrice != nil {
                shipped.append(stack)
            } else {
                kept.append(stack)
            }
        }
        stacks = kept
        return shipped
    }
}
