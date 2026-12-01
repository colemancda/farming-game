/// What happened in the field overnight.
public struct FieldNight: Equatable, Sendable {
    public var cropsGrew = 0
    public var cropsWithered = 0
    /// Crops that went without water this night (they won't be fine).
    public var cropsThirsty = 0
    public var weedsSprouted = 0
    /// Empty, dry soil that went back to grass.
    public var soilLost = 0
}

extension FarmMap {
    /// The field overnight, in this order for every tile:
    ///
    /// 1. A crop on watered soil grows one day — if it is in season `today`
    ///    (or in the greenhouse) and not ripe yet. Unwatered crops just wait;
    ///    they never die of thirst, but a dry night costs them their chance
    ///    to ripen fine (`Planting.dryNights`).
    /// 2. A crop that is not of `tomorrow`'s season withers (so on the last
    ///    night of a season every crop of that season withers) — except in
    ///    the greenhouse.
    /// 3. Empty soil that was left dry has a 1 in 10 chance to go back to
    ///    grass (never in the greenhouse).
    /// 4. The soil dries.
    /// 5. Outside winter, each grass tile of the field has a 2 % chance to
    ///    sprout weeds.
    mutating func passNight(today: Season, tomorrow: Season, dice: inout Dice) -> FieldNight {
        var report = FieldNight()
        for index in tiles.indices {
            switch tiles[index] {
            case .soil(var soil):
                let indoors = isInGreenhouse(point(atIndex: index))
                if var planting = soil.planting {
                    let growing = !planting.isWithered && !planting.isRipe && (planting.crop.season == today || indoors)
                    if growing && soil.isWatered {
                        planting.daysGrown += 1
                        report.cropsGrew += 1
                    } else if growing {
                        planting.dryNights += 1
                        report.cropsThirsty += 1
                    }
                    if !indoors && !planting.isWithered && planting.crop.season != tomorrow {
                        planting.isWithered = true
                        report.cropsWithered += 1
                    }
                    soil.planting = planting
                } else if !indoors && !soil.isWatered && dice.chance(percent: 10) {
                    tiles[index] = .grass
                    report.soilLost += 1
                    continue
                }
                soil.isWatered = false
                tiles[index] = .soil(soil)
            case .grass:
                if today != .winter && field.contains(point(atIndex: index)) && dice.chance(percent: 2) {
                    tiles[index] = .weeds
                    report.weedsSprouted += 1
                }
            default:
                break
            }
        }
        return report
    }

    /// Rain in the morning: every tile of soil outdoors is watered (the
    /// greenhouse has a roof).
    mutating func waterAllSoil() {
        for index in tiles.indices where !isInGreenhouse(point(atIndex: index)) {
            if case .soil(var soil) = tiles[index] {
                soil.isWatered = true
                tiles[index] = .soil(soil)
            }
        }
    }

    /// A storm: each crop outdoors that is not ripe has a 15 % chance to be
    /// washed away. Returns how many were lost.
    mutating func stormDamage(dice: inout Dice) -> Int {
        var lost = 0
        for index in tiles.indices where !isInGreenhouse(point(atIndex: index)) {
            if case .soil(var soil) = tiles[index], let planting = soil.planting, !planting.isRipe,
               dice.chance(percent: 15)
            {
                soil.planting = nil
                tiles[index] = .soil(soil)
                lost += 1
            }
        }
        return lost
    }
}

extension FarmMap {
    /// Every sprinkler waters the soil on the eight tiles around it.
    /// Returns how many tiles it watered that were dry.
    mutating func runSprinklers() -> Int {
        var watered = 0
        for index in tiles.indices where tiles[index] == .sprinkler {
            let center = point(atIndex: index)
            for dy in -1...1 {
                for dx in -1...1 where dx != 0 || dy != 0 {
                    let around = Point(center.x + dx, center.y + dy)
                    if case .soil(var soil)? = tile(at: around), !soil.isWatered {
                        soil.isWatered = true
                        set(.soil(soil), at: around)
                        watered += 1
                    }
                }
            }
        }
        return watered
    }
}
