import FarmEngine

// Words for the screen, and the names of the art files. The engine has no
// strings; everything a player reads is here.

extension Season {
    var name: String {
        switch self {
        case .spring: "Spring"
        case .summer: "Summer"
        case .fall: "Fall"
        case .winter: "Winter"
        }
    }
}

extension Weekday {
    var shortName: String {
        switch self {
        case .monday: "Mon"
        case .tuesday: "Tue"
        case .wednesday: "Wed"
        case .thursday: "Thu"
        case .friday: "Fri"
        case .saturday: "Sat"
        case .sunday: "Sun"
        }
    }
}

extension Weather {
    var name: String {
        switch self {
        case .sunny: "sunny"
        case .rainy: "rain"
        case .stormy: "storm"
        case .snowy: "snow"
        }
    }
}

extension Crop {
    var name: String {
        switch self {
        case .turnip: "turnip"
        case .potato: "potato"
        case .strawberry: "strawberry"
        case .tomato: "tomato"
        case .corn: "corn"
        case .melon: "melon"
        case .carrot: "carrot"
        case .eggplant: "eggplant"
        case .pumpkin: "pumpkin"
        }
    }
}

extension Tool {
    var name: String {
        switch self {
        case .hoe: "Hoe"
        case .wateringCan: "Watering can"
        case .sickle: "Sickle"
        case .hammer: "Hammer"
        case .axe: "Axe"
        }
    }

    var artName: String {
        switch self {
        case .hoe: "tool-hoe"
        case .wateringCan: "tool-watering-can"
        case .sickle: "tool-sickle"
        case .hammer: "tool-hammer"
        case .axe: "tool-axe"
        }
    }
}

extension Item {
    var name: String {
        switch self {
        case .produce(let crop): crop.name
        case .fineProduce(let crop): "fine \(crop.name)"
        case .sprinkler: "sprinkler"
        case .milkPail: "milk pail"
        case .seeds(let crop): "\(crop.name) seeds"
        case .egg: "egg"
        case .milk(.small): "small milk"
        case .milk(.medium): "milk"
        case .milk(.large): "large milk"
        case .fodder: "fodder"
        case .lumber: "lumber"
        }
    }
}

extension GameDate {
    var text: String {
        "\(season.name) \(day), \(weekday.shortName) · Year \(year)"
    }
}

extension Clock {
    var text: String {
        let hour = self.hour
        let minute = self.minute
        return (hour < 10 ? "0" : "") + "\(hour):" + (minute < 10 ? "0" : "") + "\(minute)"
    }
}

extension ActionError {
    var message: String? {
        switch self {
        case .mustSleep: "The day is over."
        case .blocked, .nothingHappens: nil
        case .wouldDestroyCrop: "That would destroy a growing crop."
        case .canIsEmpty: "The watering can is empty. Refill it at the pond."
        case .noSeeds: "No seeds of that kind."
        case .outOfSeason: "That doesn't grow this season."
        case .nothingToShip: "Nothing to ship."
        case .noFodder: "No fodder. Buy some at the stall."
        case .notAtStall: "Face the stall to buy."
        case .stallClosed: "The stall is open 9:00 to 17:00."
        case .notEnoughMoney: "Not enough money."
        case .notEnoughLumber: "Not enough lumber. Chop stumps or buy some."
        case .barnFull: "The barn is full."
        case .alreadyDone: "You already have that."
        case .noMilkPail: "You need a milk pail. The stall sells them."
        case .noMilk: "No milk now: milked already, too young, sick or expecting."
        case .noIncubator: "There's no incubator yet. The stall sells one."
        case .incubatorBusy: "The incubator already has an egg in it."
        case .noEggs: "You have no eggs. Pick some up in the pen."
        case .noCowReady: "No cow is ready: she needs to be grown, healthy, not expecting, and happy (affection 60)."
        }
    }
}

extension Event {
    var message: String? {
        switch self {
        case .harvested(let crop, _): "Harvested a \(crop.name)."
        case .harvestedFine(let crop, _): "Harvested a fine ★ \(crop.name)! It sells for half again as much."
        case .placed: "The sprinkler will water the tiles around it each morning."
        case .milked(_, let milk): "Milked: \(milk.name)."
        case .pickedUpEgg: "Picked up an egg."
        case .incubating: "The egg will hatch in \(Barn.incubationDays) days."
        case .expecting: "The vet says she's expecting! A calf in \(Barn.pregnancyDays) days."
        case .refilledCan: "The watering can is full."
        case .received(let item, let count): "Got \(count) \(item.name)."
        case .shipped(let items, let worth): "Shipped \(items) for \(worth)G (paid tomorrow)."
        case .fedAnimals(let count): "Fed \(count) animal\(count == 1 ? "" : "s")."
        case .collected(let items): "Collected \(items.count) product\(items.count == 1 ? "" : "s")."
        case .petted(let animal):
            animal.affection >= 70 ? "It looks very happy to see you." : "It enjoys that."
        case .bought(let offer, _): "Bought \(offer.name)."
        case .newAnimal(let animal): "A new \(animal.species.name) moves into the pen."
        case .fatigue(.tired): "You're getting tired."
        case .fatigue(.weary): "You're worn out. Better rest soon."
        case .passedOut: "You passed out..."
        case .wentToBed: "Good night."
        default: nil
        }
    }
}

extension DayReport {
    /// The morning's summary; `waiting` is what the animals made.
    func text(waiting: [Item]) -> String {
        var parts = ["\(date.text) · \(weather.name)"]
        if earnings > 0 { parts.append("earned \(earnings)G") }
        if field.cropsGrew > 0 { parts.append("\(field.cropsGrew) crops grew") }
        if field.cropsWithered > 0 { parts.append("\(field.cropsWithered) withered") }
        if stormLosses > 0 { parts.append("the storm took \(stormLosses)") }
        if !waiting.isEmpty { parts.append("\(Item.list(waiting)) waiting at the barn") }
        if barn.eggsLaid > 0 { parts.append("\(barn.eggsLaid) egg\(barn.eggsLaid == 1 ? "" : "s") in the pen") }
        if barn.eggsSpoiled > 0 { parts.append("\(barn.eggsSpoiled) old egg\(barn.eggsSpoiled == 1 ? "" : "s") went bad") }
        if barn.chicksHatched > 0 { parts.append("a chick hatched!") }
        if barn.calvesBorn > 0 { parts.append("a calf was born!") }
        if barn.grewUp > 0 { parts.append("\(barn.grewUp) grew up") }
        if barn.fellSick > 0 { parts.append("\(barn.fellSick) animal(s) fell sick") }
        if sprinkled > 0 { parts.append("sprinklers watered \(sprinkled)") }
        parts.append("tomorrow: \(forecast.name)")
        return parts.joined(separator: " · ")
    }
}

extension Species {
    var name: String {
        switch self {
        case .chicken: "chicken"
        case .cow: "cow"
        }
    }
}

extension Festival {
    var name: String {
        switch self {
        case .marketDay: "Market Day: shipping pays 25% more"
        case .pumpkinWeighIn: "Pumpkin Weigh-in: pumpkins pay triple"
        case .midwinterFeast: "Midwinter Feast: the animals celebrate tonight"
        }
    }
}

extension Offer {
    var name: String {
        switch self {
        case .item(let item): item == .lumber ? "a piece of lumber" : item.name
        case .upgrade(let tool): "a better \(tool.name.lowercased())"
        case .animal(let species): "a \(species.name)"
        case .barnExtension: "a barn extension"
        case .sprinkler: "a sprinkler"
        case .greenhouse: "the greenhouse"
        case .milkPail: "a milk pail"
        case .incubator: "the incubator"
        case .vetVisit: "a visit from the vet"
        }
    }

    /// One line for the stall's menu.
    var detail: String {
        switch self {
        case .item(.seeds(let crop)):
            let regrow = crop.regrowDays.map { ", then every \($0) days" } ?? ""
            return "\(crop.name.capitalized) seeds · ripe in \(crop.daysToRipen) days\(regrow) · sells \(crop.sellPrice)G"
        case .item(.fodder): return "Fodder · one animal for one day"
        case .item(.lumber): return "Lumber · for upgrades and building"
        case .item(let item): return item.name.capitalized
        case .upgrade(.hoe): return "Better hoe · 1 stamina a swing"
        case .upgrade(.wateringCan): return "Bigger watering can · holds 40"
        case .upgrade(.sickle): return "Wide sickle · cuts three tiles at once"
        case .upgrade(.hammer): return "Better hammer · 1 stamina a swing"
        case .upgrade(.axe): return "Sharp axe · stumps fall twice as fast"
        case .animal(.chicken): return "Chicken · an egg a day when fed"
        case .animal(.cow): return "Cow · milk a day when fed"
        case .barnExtension: return "Barn extension · room for 8 animals"
        case .sprinkler: return "Sprinkler · waters the 8 tiles around it"
        case .greenhouse: return "Greenhouse · any season's crop, all year"
        case .milkPail: return "Milk pail · milk a cow once a day"
        case .incubator: return "Incubator · hatches an egg in \(Barn.incubationDays) days"
        case .vetVisit: return "Vet visit · your happiest cow has a calf"
        }
    }
}

extension Price {
    var text: String {
        lumber > 0 ? "\(money)G + \(lumber) lumber" : "\(money)G"
    }
}

extension Tool {
    var iconName: String { "icon-\(artName)" }
}

extension Item {
    /// The icon, most specific first (`ArtBook.firstAvailable` picks).
    var iconNames: [String] {
        switch self {
        case .produce(let crop), .fineProduce(let crop): ["icon-produce-\(crop.name)", "crop-ripe-\(crop.name)"]
        case .sprinkler: ["icon-sprinkler", "sprinkler"]
        case .milkPail: ["icon-milk-pail", "icon-milk"]
        case .seeds(let crop): ["icon-seeds-\(crop.name)", "crop-seed"]
        case .egg: ["icon-egg"]
        case .milk: ["icon-milk"]
        case .fodder: ["icon-fodder"]
        case .lumber: ["icon-lumber"]
        }
    }

    /// "2 eggs and 1 large milk": items counted by kind.
    static func list(_ items: [Item]) -> String {
        var kinds: [(Item, Int)] = []
        for item in items {
            if let index = kinds.firstIndex(where: { $0.0 == item }) {
                kinds[index].1 += 1
            } else {
                kinds.append((item, 1))
            }
        }
        let words = kinds.map { item, count in
            let name = item.name
            let plural = count == 1 || name.hasSuffix("milk") ? name : name + "s"
            return "\(count) \(plural)"
        }
        guard words.count > 1 else { return words.first ?? "" }
        return words.dropLast().joined(separator: ", ") + " and " + words.last!
    }
}

extension Weather {
    var iconName: String {
        switch self {
        case .sunny: "icon-weather-sunny"
        case .rainy: "icon-weather-rainy"
        case .stormy: "icon-weather-stormy"
        case .snowy: "icon-weather-snowy"
        }
    }
}

extension YearTally {
    /// The lines of the year's summary.
    var lines: [String] {
        [
            "Shipped \(shipped) item\(shipped == 1 ? "" : "s") for \(earned)G",
            "Harvested \(harvested) crop\(harvested == 1 ? "" : "s"), \(fineHarvests) of them fine ★",
            "Collected \(animalProducts) egg\(animalProducts == 1 ? "" : "s") and milk",
            "Bought \(purchases) thing\(purchases == 1 ? "" : "s") at the stall",
        ]
    }
}
