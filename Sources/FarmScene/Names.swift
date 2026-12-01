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
        }
    }
}

extension Event {
    var message: String? {
        switch self {
        case .harvested(let crop, _): "Harvested a \(crop.name)."
        case .refilledCan: "The watering can is full."
        case .received(let item, let count): "Got \(count) \(item.name)."
        case .shipped(let items, let worth): "Shipped \(items) for \(worth)G (paid tomorrow)."
        case .fedAnimals(let count): "Fed \(count) animal\(count == 1 ? "" : "s")."
        case .collected(let items): "Collected \(items.count) product\(items.count == 1 ? "" : "s")."
        case .petted(let animal):
            animal.affection >= 70 ? "It looks very happy to see you." : "It enjoys that."
        case .bought(let item, let price): "Bought \(item.name) for \(price)G."
        case .fatigue(.tired): "You're getting tired."
        case .fatigue(.weary): "You're worn out. Better rest soon."
        case .passedOut: "You passed out..."
        case .wentToBed: "Good night."
        default: nil
        }
    }
}

extension DayReport {
    var text: String {
        var parts = ["\(date.text) · \(weather.name)"]
        if earnings > 0 { parts.append("earned \(earnings)G") }
        if field.cropsGrew > 0 { parts.append("\(field.cropsGrew) crops grew") }
        if field.cropsWithered > 0 { parts.append("\(field.cropsWithered) withered") }
        if stormLosses > 0 { parts.append("the storm took \(stormLosses)") }
        if barn.products > 0 { parts.append("\(barn.products) waiting in the barn") }
        if barn.fellSick > 0 { parts.append("\(barn.fellSick) animal(s) fell sick") }
        parts.append("tomorrow: \(forecast.name)")
        return parts.joined(separator: " · ")
    }
}
