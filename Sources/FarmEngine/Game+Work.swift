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
        if tool == .sickle && player.isUpgraded(.sickle) { return try sweep() }
        let target = player.target
        guard let tile = farm.tile(at: target) else { throw .nothingHappens }
        var events: [Event]
        switch (tool, tile) {
        case (.hoe, .grass) where farm.field.contains(target) || farm.isInGreenhouse(target):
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
            guard player.water < player.waterCapacity else { throw .nothingHappens }
            player.water = player.waterCapacity
            events = [.refilledCan]
        case (.sickle, .weeds):
            farm.set(.grass, at: target)
            events = [.cleared(target)]
        case (.hammer, .stone):
            farm.set(.grass, at: target)
            events = [.cleared(target)]
        case (.hammer, .sprinkler):
            farm.set(.soil(Soil()), at: target)
            player.inventory.add(.sprinkler)
            events = [.cleared(target), .received(.sprinkler, count: 1)]
        case (.axe, .stump(let hitsLeft)):
            let blow = player.isUpgraded(.axe) ? 2 : 1
            if hitsLeft > blow {
                farm.set(.stump(hitsLeft: hitsLeft - blow), at: target)
                events = [.chopped(target)]
            } else {
                farm.set(.grass, at: target)
                player.inventory.add(.lumber, count: 4)
                events = [.cleared(target), .received(.lumber, count: 4)]
            }
        default:
            throw .nothingHappens
        }
        return events + spendStamina(player.staminaCost(of: tool))
    }

    /// The upgraded sickle: the tile in front and the two beside it (across
    /// the way the farmer faces). Weeds are cut and withered crops cleared;
    /// growing crops are left alone. One swing's stamina if anything was
    /// cut.
    mutating func sweep() throws(ActionError) -> [Event] {
        let target = player.target
        let across: [Direction] = (player.facing == .up || player.facing == .down) ? [.left, .right] : [.up, .down]
        var events: [Event] = []
        for point in [target, target.moved(across[0]), target.moved(across[1])] {
            switch farm.tile(at: point) {
            case .weeds?:
                farm.set(.grass, at: point)
                events.append(.cleared(point))
            case .soil(let soil)? where soil.planting?.isWithered == true:
                farm.set(.soil(Soil(isWatered: soil.isWatered)), at: point)
                events.append(.cleared(point))
            default:
                break
            }
        }
        guard !events.isEmpty else { throw .nothingHappens }
        return events + spendStamina(player.staminaCost(of: .sickle))
    }

    /// Seeds on empty soil, in their season. Sowing costs no stamina.
    mutating func sow(_ crop: Crop) throws(ActionError) -> [Event] {
        let target = player.target
        guard case .soil(var soil)? = farm.tile(at: target), soil.planting == nil else {
            throw .nothingHappens
        }
        guard crop.season == date.season || farm.isInGreenhouse(target) else { throw .outOfSeason }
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
        if barn.pickUpEgg(at: target) {
            player.inventory.add(.egg)
            year.animalProducts += 1
            return [.pickedUpEgg(at: target)]
        }
        guard let tile = farm.tile(at: target) else { throw .nothingHappens }
        switch tile {
        case .soil(var soil):
            guard var planting = soil.planting, planting.isRipe else { throw .nothingHappens }
            let fine = planting.isFine
            soil.planting = planting.harvest() ? planting : nil
            farm.set(.soil(soil), at: target)
            player.inventory.add(fine ? .fineProduce(planting.crop) : .produce(planting.crop))
            year.harvested += 1
            if fine { year.fineHarvests += 1 }
            return [fine ? .harvestedFine(planting.crop, at: target) : .harvested(planting.crop, at: target)]
        case .water:
            guard player.water < player.waterCapacity else { throw .nothingHappens }
            player.water = player.waterCapacity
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
            year.shipped += items
            return [.shipped(items: items, worth: worth)]
        case .structure(.barn):
            let hungry = barn.animals.contains { !$0.isFed }
            let fed = barn.feed(from: &player.inventory)
            let collected = barn.collect()
            for item in collected { player.inventory.add(item) }
            year.animalProducts += collected.count
            var events: [Event] = []
            if fed > 0 { events.append(.fedAnimals(fed)) }
            if !collected.isEmpty { events.append(.collected(collected)) }
            if events.isEmpty { throw hungry ? .noFodder : .nothingHappens }
            return events
        default:
            throw .nothingHappens
        }
    }

    /// A sprinkler from the rucksack onto the tile in front: empty soil, or
    /// grass in the field or the greenhouse plot.
    mutating func place(_ item: Item) throws(ActionError) -> [Event] {
        guard item == .sprinkler else { throw .nothingHappens }
        let target = player.target
        switch farm.tile(at: target) {
        case .soil(let soil)? where soil.planting == nil:
            break
        case .grass? where farm.field.contains(target) || farm.isInGreenhouse(target):
            break
        default:
            throw .blocked
        }
        guard player.inventory.remove(.sprinkler) else { throw .nothingHappens }
        farm.set(.sprinkler, at: target)
        return [.placed(.sprinkler, at: target)]
    }

    /// Milks the cow in front with the pail.
    mutating func milk() throws(ActionError) -> [Event] {
        guard player.inventory.count(of: .milkPail) > 0 else { throw .noMilkPail }
        let target = player.target
        guard let cow = barn.animal(at: target), let milk = barn.milk(at: target) else { throw .noMilk }
        player.inventory.add(milk)
        year.animalProducts += 1
        return [.milked(cow, milk)]
    }

    /// An egg from the rucksack into the empty incubator, facing the barn.
    mutating func incubate() throws(ActionError) -> [Event] {
        guard case .structure(.barn)? = farm.tile(at: player.target) else { throw .nothingHappens }
        guard let incubator = barn.incubator else { throw .noIncubator }
        guard incubator.isEmpty else { throw .incubatorBusy }
        guard player.inventory.remove(.egg) else { throw .noEggs }
        barn.incubator?.daysUntilHatch = Barn.incubationDays
        return [.incubating]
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
