extension Game {
    mutating func walk(_ direction: Direction) throws(ActionError) -> [Event] {
        player.facing = direction
        let next = player.position.moved(direction)
        guard let tile = farm.tile(at: next), tile.isWalkable, barn.animal(at: next) == nil else {
            throw .blocked
        }
        player.position = next
        return [.moved(to: next)]
    }

    /// A tool on the tile in front. Only a swing that does something costs
    /// stamina:
    ///
    /// | tool   | on                 | becomes                        |
    /// |--------|--------------------|--------------------------------|
    /// | hoe    | grass in the field | dry soil                       |
    /// | hoe    | a withered crop    | empty soil                     |
    /// | can    | dry soil           | watered soil (1 water)         |
    /// | can    | the pond           | a full can                     |
    /// | sickle | weeds              | grass                          |
    /// | sickle | a withered crop    | empty soil                     |
    /// | hammer | stone              | grass                          |
    /// | axe    | a stump            | one blow; the last gives lumber |
    mutating func use(_ tool: Tool) throws(ActionError) -> [Event] {
        let target = player.target
        guard let tile = farm.tile(at: target) else { throw .nothingHappens }
        var events: [Event]
        switch (tool, tile) {
        case (.hoe, .grass) where farm.field.contains(target):
            farm.set(.soil(Soil()), at: target)
            events = [.tilled(target)]
        case (.hoe, .soil(let soil)), (.sickle, .soil(let soil)):
            guard let planting = soil.planting else { throw .nothingHappens }
            guard planting.isWithered else { throw .wouldDestroyCrop }
            farm.set(.soil(Soil(isWatered: soil.isWatered)), at: target)
            events = [.cleared(target)]
        case (.wateringCan, .soil(var soil)):
            guard player.water > 0 else { throw .canIsEmpty }
            guard !soil.isWatered else { throw .nothingHappens }
            soil.isWatered = true
            farm.set(.soil(soil), at: target)
            player.water -= 1
            events = [.watered(target)]
        case (.wateringCan, .water):
            guard player.water < Player.canCapacity else { throw .nothingHappens }
            player.water = Player.canCapacity
            events = [.refilledCan]
        case (.sickle, .weeds):
            farm.set(.grass, at: target)
            events = [.cleared(target)]
        case (.hammer, .stone):
            farm.set(.grass, at: target)
            events = [.cleared(target)]
        case (.axe, .stump(let hitsLeft)):
            if hitsLeft > 1 {
                farm.set(.stump(hitsLeft: hitsLeft - 1), at: target)
                events = [.chopped(target)]
            } else {
                farm.set(.grass, at: target)
                player.inventory.add(.lumber, count: 4)
                events = [.cleared(target), .received(.lumber, count: 4)]
            }
        default:
            throw .nothingHappens
        }
        return events + spendStamina(tool.staminaCost)
    }

    /// Seeds on empty soil, in their season. Sowing costs no stamina.
    mutating func sow(_ crop: Crop) throws(ActionError) -> [Event] {
        let target = player.target
        guard case .soil(var soil)? = farm.tile(at: target), soil.planting == nil else {
            throw .nothingHappens
        }
        guard crop.season == date.season else { throw .outOfSeason }
        guard player.inventory.remove(.seeds(crop)) else { throw .noSeeds }
        soil.planting = Planting(crop: crop)
        farm.set(.soil(soil), at: target)
        return [.sowed(crop, at: target)]
    }

    mutating func interact() throws(ActionError) -> [Event] {
        let target = player.target
        if barn.animal(at: target) != nil, let animal = barn.pet(at: target) {
            return [.petted(animal)]
        }
        guard let tile = farm.tile(at: target) else { throw .nothingHappens }
        switch tile {
        case .soil(var soil):
            guard var planting = soil.planting, planting.isRipe else { throw .nothingHappens }
            soil.planting = planting.harvest() ? planting : nil
            farm.set(.soil(soil), at: target)
            player.inventory.add(.produce(planting.crop))
            return [.harvested(planting.crop, at: target)]
        case .water:
            guard player.water < Player.canCapacity else { throw .nothingHappens }
            player.water = Player.canCapacity
            return [.refilledCan]
        case .structure(.house):
            mustSleep = true
            return [.wentToBed]
        case .structure(.shippingBin):
            let stacks = player.inventory.removeShippable()
            guard !stacks.isEmpty else { throw .nothingToShip }
            var items = 0
            var worth = 0
            for stack in stacks {
                bin.put(stack)
                items += stack.count
                worth += (stack.item.shippingPrice ?? 0) * stack.count
            }
            return [.shipped(items: items, worth: worth)]
        case .structure(.barn):
            let hungry = barn.animals.contains { !$0.isFed }
            let fed = barn.feed(from: &player.inventory)
            let collected = barn.collect()
            for item in collected { player.inventory.add(item) }
            var events: [Event] = []
            if fed > 0 { events.append(.fedAnimals(fed)) }
            if !collected.isEmpty { events.append(.collected(collected)) }
            if events.isEmpty { throw hungry ? .noFodder : .nothingHappens }
            return events
        default:
            throw .nothingHappens
        }
    }

    mutating func buy(_ item: Item) throws(ActionError) -> [Event] {
        guard case .structure(.stall)? = farm.tile(at: player.target) else { throw .notAtStall }
        guard isStallOpen else { throw .stallClosed }
        guard let price = item.stallPrice else { throw .nothingHappens }
        if case .seeds(let crop) = item, crop.season != date.season { throw .outOfSeason }
        guard player.money >= price else { throw .notEnoughMoney }
        player.money -= price
        player.inventory.add(item)
        return [.bought(item, price: price)]
    }

    /// Spends stamina; at zero the farmer passes out and the day is over.
    mutating func spendStamina(_ amount: Int) -> [Event] {
        var events: [Event] = []
        if let fatigue = player.stamina.spend(amount) { events.append(.fatigue(fatigue)) }
        if player.stamina.current == 0 {
            mustSleep = true
            passedOut = true
            events.append(.passedOut)
        }
        return events
    }
}
