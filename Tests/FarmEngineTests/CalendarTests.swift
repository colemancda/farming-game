@testable import FarmEngine
import Testing

@Suite("Calendar and clock")
struct CalendarTests {
    @Test func daysFollowEachOther() {
        #expect(GameDate(season: .spring, day: 1).next() == GameDate(season: .spring, day: 2))
        #expect(GameDate(season: .spring, day: 28).next() == GameDate(season: .summer, day: 1))
        #expect(GameDate(year: 1, season: .winter, day: 28).next() == GameDate(year: 2, season: .spring, day: 1))
    }

    @Test func theFirstDayIsAMonday() {
        #expect(GameDate().weekday == .monday)
        #expect(GameDate(season: .spring, day: 7).weekday == .sunday)
        #expect(GameDate(season: .spring, day: 8).weekday == .monday)
    }

    @Test func datesCompareByDaysSinceStart() {
        #expect(GameDate(season: .summer, day: 1) > GameDate(season: .spring, day: 28))
        #expect(GameDate(year: 2).daysSinceStart == 4 * GameDate.daysPerSeason)
    }

    @Test func theClockKeepsCountingPastMidnight() {
        let late = Clock(hour: 23, minute: 50).adding(minutes: 40)
        #expect(late.hour == 0)
        #expect(late.minute == 30)
        #expect(late > .midnight)
        #expect(late < .passOut)
    }
}

@Suite("Weather")
struct WeatherTests {
    @Test func everySeasonStartsSunny() {
        var dice = Dice(seed: 7)
        for season in Season.allCases {
            #expect(Weather.roll(for: GameDate(season: season, day: 1), dice: &dice) == .sunny)
        }
    }

    @Test func eachSeasonHasItsOwnWeather() {
        var dice = Dice(seed: 11)
        for day in 2...GameDate.daysPerSeason {
            for _ in 0..<20 {
                let spring = Weather.roll(for: GameDate(season: .spring, day: day), dice: &dice)
                #expect(spring == .sunny || spring == .rainy)
                let winter = Weather.roll(for: GameDate(season: .winter, day: day), dice: &dice)
                #expect(winter == .sunny || winter == .snowy)
            }
        }
    }
}

@Suite("Stamina")
struct StaminaTests {
    @Test func fatigueFollowsTheShareLeft() {
        var stamina = Stamina(maximum: 100)
        #expect(stamina.fatigue == .rested)
        #expect(stamina.spend(50) == .tired)
        #expect(stamina.spend(10) == nil)
        #expect(stamina.spend(20) == .weary)
        #expect(stamina.spend(500) == .exhausted)
        #expect(stamina.current == 0)
    }

    @Test func restoringNeverLowers() {
        var stamina = Stamina(maximum: 100)
        stamina.spend(20)
        stamina.restore(toPercent: 50)
        #expect(stamina.current == 80)
        stamina.restore(toPercent: 100)
        #expect(stamina.current == 100)
    }
}
