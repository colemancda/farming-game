/// Everything that can be grown in the field.
///
/// A crop grows one day for every night its soil was watered, but only in
/// its own season. When the season changes, every crop of the old season
/// withers. Some crops are picked once; others (`regrowDays`) keep
/// fruiting a few days after each harvest.
public enum Crop: Int, CaseIterable, Sendable, Codable {
    // spring
    case turnip, potato, strawberry
    // summer
    case tomato, corn, melon
    // fall
    case carrot, eggplant, pumpkin

    public var season: Season {
        switch self {
        case .turnip, .potato, .strawberry: .spring
        case .tomato, .corn, .melon: .summer
        case .carrot, .eggplant, .pumpkin: .fall
        }
    }

    /// Watered nights from sowing to the first harvest.
    public var daysToRipen: Int {
        switch self {
        case .turnip: 4
        case .potato: 7
        case .strawberry: 8
        case .tomato: 9
        case .corn: 12
        case .melon: 11
        case .carrot: 6
        case .eggplant: 8
        case .pumpkin: 13
        }
    }

    /// Watered nights between harvests for crops that keep fruiting; `nil`
    /// for crops that are picked once and leave the soil empty.
    public var regrowDays: Int? {
        switch self {
        case .strawberry, .tomato, .eggplant: 3
        case .corn: 4
        case .turnip, .potato, .melon, .carrot, .pumpkin: nil
        }
    }

    /// What one piece pays in the shipping bin.
    public var sellPrice: Int {
        switch self {
        case .turnip: 50
        case .potato: 90
        case .strawberry: 40
        case .tomato: 55
        case .corn: 90
        case .melon: 260
        case .carrot: 70
        case .eggplant: 45
        case .pumpkin: 300
        }
    }

    /// The price of one packet at the stall; a packet sows one tile.
    public var seedPrice: Int {
        switch self {
        case .turnip: 20
        case .potato: 30
        case .strawberry: 60
        case .tomato: 50
        case .corn: 60
        case .melon: 90
        case .carrot: 25
        case .eggplant: 45
        case .pumpkin: 100
        }
    }
}

/// How a planted crop looks; only `ripe` can be harvested.
public enum GrowthStage: Sendable, Equatable {
    case seed, sprout, young, ripe, withered
}

/// A crop sown on one tile of soil.
public struct Planting: Equatable, Sendable, Codable {
    public let crop: Crop
    /// Watered nights so far (towards `crop.daysToRipen`).
    public internal(set) var daysGrown: Int = 0
    /// Withered crops never grow again; the sickle or the hoe clears them.
    public internal(set) var isWithered = false
    /// Saved only when there were some (older saves have none).
    private var storedDryNights: Int?

    /// Nights it could have grown but its soil was dry. A crop that ripens
    /// with none is fine (★) and sells for half again as much.
    public internal(set) var dryNights: Int {
        get { storedDryNights ?? 0 }
        set { storedDryNights = newValue == 0 ? nil : newValue }
    }

    /// Ripe, and never went a night without water.
    public var isFine: Bool { isRipe && dryNights == 0 }

    public init(crop: Crop) {
        self.crop = crop
    }

    public var isRipe: Bool {
        !isWithered && daysGrown >= crop.daysToRipen
    }

    public var stage: GrowthStage {
        if isWithered { return .withered }
        if isRipe { return .ripe }
        if daysGrown == 0 { return .seed }
        if daysGrown * 2 < crop.daysToRipen { return .sprout }
        return .young
    }

    /// Picks the crop. Returns `false` when the plant is done (the soil is
    /// left empty), `true` when it will fruit again in `regrowDays`.
    mutating func harvest() -> Bool {
        guard let regrow = crop.regrowDays else { return false }
        daysGrown = crop.daysToRipen - regrow
        dryNights = 0
        return true
    }
}
