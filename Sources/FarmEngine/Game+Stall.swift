/// Something the stall sells.
public enum Offer: Equatable, Sendable {
    /// Seeds (of the current season only), fodder or lumber.
    case item(Item)
    /// A better tool (see the table on `Tool`); once per tool.
    case upgrade(Tool)
    /// A new animal for the pen, if the barn has room.
    case animal(Species)
    /// Room for four more animals (from 4 to 8); once.
    case barnExtension
}

/// What an offer costs: money, and for building work, lumber.
public struct Price: Equatable, Sendable {
    public var money: Int
    public var lumber: Int

    public init(money: Int, lumber: Int = 0) {
        self.money = money
        self.lumber = lumber
    }
}

extension Game {
    /// How many animals the barn holds before and after the extension.
    public static let barnCapacity = (standard: 4, extended: 8)

    /// What the stall sells today, in the order it lists them: the
    /// season's seeds, fodder, lumber, the tool upgrades not bought yet,
    /// animals, and the barn extension until it is built.
    public var offers: [Offer] {
        var offers: [Offer] = []
        for crop in Crop.allCases where crop.season == date.season { offers.append(.item(.seeds(crop))) }
        offers.append(.item(.fodder))
        offers.append(.item(.lumber))
        for tool in Tool.allCases where !player.isUpgraded(tool) { offers.append(.upgrade(tool)) }
        offers.append(.animal(.chicken))
        offers.append(.animal(.cow))
        if barn.capacity < Self.barnCapacity.extended { offers.append(.barnExtension) }
        return offers
    }

    /// The price of `offer`, or `nil` if the stall doesn't sell it.
    public func price(of offer: Offer) -> Price? {
        switch offer {
        case .item(let item):
            return item.stallPrice.map { Price(money: $0) }
        case .upgrade(let tool):
            return Price(money: tool == .wateringCan ? 800 : 600, lumber: 5)
        case .animal(.chicken):
            return Price(money: 500)
        case .animal(.cow):
            return Price(money: 1500)
        case .barnExtension:
            return Price(money: 1000, lumber: 20)
        }
    }

    /// Buys `offer` at the stall: facing it, during opening hours, with the
    /// money and lumber its price asks for.
    mutating func buy(_ offer: Offer) throws(ActionError) -> [Event] {
        guard case .structure(.stall)? = farm.tile(at: player.target) else { throw .notAtStall }
        guard isStallOpen else { throw .stallClosed }
        guard let price = price(of: offer) else { throw .nothingHappens }
        // What would make the purchase pointless, checked before paying.
        var newAnimalSpot: Point?
        switch offer {
        case .item(.seeds(let crop)) where crop.season != date.season:
            throw .outOfSeason
        case .upgrade(let tool) where player.isUpgraded(tool):
            throw .alreadyDone
        case .barnExtension where barn.capacity >= Self.barnCapacity.extended:
            throw .alreadyDone
        case .animal:
            guard barn.animals.count < barn.capacity, let spot = barn.freeSpot(in: farm.pen) else { throw .barnFull }
            newAnimalSpot = spot
        default:
            break
        }
        guard player.money >= price.money else { throw .notEnoughMoney }
        guard player.inventory.count(of: .lumber) >= price.lumber else { throw .notEnoughLumber }
        player.money -= price.money
        player.inventory.remove(.lumber, count: price.lumber)

        switch offer {
        case .item(let item):
            player.inventory.add(item)
        case .upgrade(let tool):
            player.upgradedTools.append(tool)
            if tool == .wateringCan { player.water = player.waterCapacity }
        case .animal(let species):
            let animal = barn.adopt(species, at: newAnimalSpot!)
            return [.bought(offer, price: price), .newAnimal(animal)]
        case .barnExtension:
            barn.capacity = Self.barnCapacity.extended
        }
        return [.bought(offer, price: price)]
    }
}
