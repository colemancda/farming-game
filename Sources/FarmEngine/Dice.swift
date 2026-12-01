/// The game's only source of randomness: a small deterministic generator
/// (SplitMix64).
///
/// Every chance in the game — tomorrow's weather, weeds sprouting, an animal
/// falling sick — is rolled on one `Dice` owned by the `Game`. A game started
/// from the same seed and given the same actions always plays out the same
/// way, which is what makes the tests (and replays) possible.
public struct Dice: Sendable, Codable, RandomNumberGenerator {
    public private(set) var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A number in `0..<count`.
    public mutating func roll(below count: Int) -> Int {
        precondition(count > 0, "nothing to roll")
        return Int(next() % UInt64(count))
    }

    /// `true` with the given probability, in percent.
    public mutating func chance(percent: Int) -> Bool {
        roll(below: 100) < percent
    }

    /// One of `options`, each as likely as its weight.
    public mutating func pick<T>(_ options: [(T, Int)]) -> T {
        precondition(!options.isEmpty, "nothing to pick from")
        var total = 0
        for option in options { total += option.1 }
        var roll = roll(below: total)
        for option in options {
            if roll < option.1 { return option.0 }
            roll -= option.1
        }
        return options[options.count - 1].0
    }
}
