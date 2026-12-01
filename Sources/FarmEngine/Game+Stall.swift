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
    /// One sprinkler, to place on the farm.
    case sprinkler
    /// The greenhouse, on its site below the pen; once.
    case greenhouse
    /// A milk pail, if the farmer has none.
    case milkPail
    /// The egg incubator for the barn; once.
    case incubator
    /// The vet helps the happiest cow ready for it have a calf
    /// (`Barn.breedHappiestCow`).
    case vetVisit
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
    /// season's seeds (every season's once there is a greenhouse), fodder,
    /// lumber, the tool upgrades not bought yet, animals, sprinklers, and
    /// the barn extension and the greenhouse until they are built.
    public var offers: [Offer] {
        var offers: [Offer] = []
        for crop in Crop.allCases where crop.season == date.season || farm.hasGreenhouse {
            offers.append(.item(.seeds(crop)))
        }
        offers.append(.item(.fodder))
        offers.append(.item(.lumber))
        for tool in Tool.allCases where !player.isUpgraded(tool) { offers.append(.upgrade(tool)) }
        offers.append(.animal(.chicken))
        offers.append(.animal(.cow))
        offers.append(.sprinkler)
        if player.inventory.count(of: .milkPail) == 0 { offers.append(.milkPail) }
        if barn.incubator == nil { offers.append(.incubator) }
        offers.append(.vetVisit)
        if barn.capacity < Self.barnCapacity.extended { offers.append(.barnExtension) }
        if !farm.hasGreenhouse { offers.append(.greenhouse) }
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
        case .sprinkler:
            return Price(money: 200, lumber: 4)
        case .greenhouse:
            return Price(money: 2500, lumber: 30)
        case .milkPail:
            return Price(money: 300)
        case .incubator:
            return Price(money: 800, lumber: 10)
        case .vetVisit:
            return Price(money: 600)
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
        case .item(.seeds(let crop)) where crop.season != date.season && !farm.hasGreenhouse:
            throw .outOfSeason
        case .upgrade(let tool) where player.isUpgraded(tool):
            throw .alreadyDone
        case .barnExtension where barn.capacity >= Self.barnCapacity.extended:
            throw .alreadyDone
        case .greenhouse where farm.hasGreenhouse:
            throw .alreadyDone
        case .milkPail where player.inventory.count(of: .milkPail) > 0:
            throw .alreadyDone
        case .incubator where barn.incubator != nil:
            throw .alreadyDone
        case .vetVisit:
            var check = barn
            guard check.breedHappiestCow() != nil else { throw .noCowReady }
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
        year.purchases += 1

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
        case .sprinkler:
            player.inventory.add(.sprinkler)
        case .greenhouse:
            farm.buildGreenhouse()
        case .milkPail:
            player.inventory.add(.milkPail)
        case .incubator:
            barn.incubator = Incubator()
        case .vetVisit:
            if let cow = barn.breedHappiestCow() { return [.bought(offer, price: price), .expecting(cow)] }
        }
        return [.bought(offer, price: price)]
    }
}
