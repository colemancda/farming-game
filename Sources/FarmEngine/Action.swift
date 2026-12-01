/// Everything the farmer can do. The game's rules are what `Game.perform`
/// does with each of these.
public enum Action: Equatable, Sendable {
    /// Turn to `direction` and take a step if the way is free.
    case walk(Direction)
    /// Turn without moving.
    case turn(Direction)
    /// Swing a tool at the tile in front.
    case use(Tool)
    /// Sow a packet of seeds on the empty soil in front.
    case sow(Crop)
    /// Whatever the thing in front offers: harvest a ripe crop, refill the
    /// can at the pond, pet an animal, feed the animals and collect at the
    /// barn, ship at the bin, go to bed at the house.
    case interact
    /// Put down a sprinkler on the tile in front: soil with no crop on it,
    /// or grass in the field.
    case place(Item)
    /// Milk the cow in front, with the milk pail (once a day per cow).
    case milk
    /// Put an egg from the rucksack in the incubator (facing the barn).
    case incubate
    /// Buy something at the stall (facing it, 9:00 to 17:00); see
    /// `Game.offers` and `Game.price(of:)`.
    case buy(Offer)
}

/// Why an action did nothing. Nothing changes (no stamina, no time) when an
/// action throws.
public enum ActionError: Error, Equatable, Sendable {
    /// The day is over: the game is waiting for `Game.sleep()`.
    case mustSleep
    /// Something is in the way.
    case blocked
    /// The thing in front doesn't react to that.
    case nothingHappens
    /// The hoe or the sickle would destroy a growing crop.
    case wouldDestroyCrop
    case canIsEmpty
    case noSeeds
    /// That crop doesn't grow (or isn't sold) this season.
    case outOfSeason
    case nothingToShip
    case noFodder
    case notAtStall
    case stallClosed
    case notEnoughMoney
    case notEnoughLumber
    /// No room for another animal.
    case barnFull
    /// That upgrade (or the barn extension) is already done.
    case alreadyDone
    case noMilkPail
    /// Not a cow that gives milk now, or milked already today.
    case noMilk
    case noIncubator
    case incubatorBusy
    case noEggs
    /// No grown, healthy cow that isn't expecting is happy enough
    /// (`Barn.breedingAffection`) for the vet.
    case noCowReady
}

/// What an action (or the passing of time) caused, for the screen to show.
public enum Event: Equatable, Sendable {
    case moved(to: Point)
    case turned(Direction)
    case tilled(Point)
    case watered(Point)
    case cleared(Point)
    case chopped(Point)
    case sowed(Crop, at: Point)
    case harvested(Crop, at: Point)
    /// A fine (★) harvest: watered every night it grew.
    case harvestedFine(Crop, at: Point)
    case placed(Item, at: Point)
    case refilledCan
    case received(Item, count: Int)
    case shipped(items: Int, worth: Int)
    case fedAnimals(Int)
    case collected([Item])
    case petted(Animal)
    case bought(Offer, price: Price)
    case newAnimal(Animal)
    case milked(Animal, Item)
    case pickedUpEgg(at: Point)
    case incubating
    /// The vet's visit: this cow is expecting a calf.
    case expecting(Animal)
    case fatigue(Fatigue)
    /// Out of stamina, or still up at 2:00: the day ends where the farmer
    /// stands.
    case passedOut
    case wentToBed
}
