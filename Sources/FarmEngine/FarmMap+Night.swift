/// What happened in the field overnight.
public struct FieldNight: Equatable, Sendable {
    public var cropsGrew = 0
    public var cropsWithered = 0
    public var weedsSprouted = 0
    /// Empty, dry soil that went back to grass.
    public var soilLost = 0
}

extension FarmMap {
    /// The field overnight, in this order for every tile:
    ///
    /// 1. A crop on watered soil grows one day — if it is in season `today`
    ///    and not ripe yet. Unwatered crops just wait; they never die of
    ///    thirst.
    /// 2. A crop that is not of `tomorrow`'s season withers (so on the last
    ///    night of a season every crop of that season withers).
    /// 3. Empty soil that was left dry has a 1 in 10 chance to go back to
    ///    grass.
    /// 4. The soil dries.
    /// 5. Outside winter, each grass tile of the field has a 2 % chance to
    ///    sprout weeds.
    mutating func passNight(today: Season, tomorrow: Season, dice: inout Dice) -> FieldNight {
        var report = FieldNight()
        for index in tiles.indices {
            switch tiles[index] {
            case .soil(var soil):
                if var planting = soil.planting {
                    if soil.isWatered && !planting.isWithered && !planting.isRipe && planting.crop.season == today {
                        planting.daysGrown += 1
                        report.cropsGrew += 1
                    }
                    if !planting.isWithered && planting.crop.season != tomorrow {
                        planting.isWithered = true
                        report.cropsWithered += 1
                    }
                    soil.planting = planting
                } else if !soil.isWatered && dice.chance(percent: 10) {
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

    /// Rain in the morning: every tile of soil is watered.
    mutating func waterAllSoil() {
        for index in tiles.indices {
            if case .soil(var soil) = tiles[index] {
                soil.isWatered = true
                tiles[index] = .soil(soil)
            }
        }
    }

    /// A storm: each crop that is not ripe has a 15 % chance to be washed
    /// away. Returns how many were lost.
    mutating func stormDamage(dice: inout Dice) -> Int {
        var lost = 0
        for index in tiles.indices {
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
