# farming-game

Open Source Farming Simulator Game, written in Swift with SpriteKit.

Clear an overgrown field, till it, sow, water, harvest and ship your crops;
feed and pet your animals; watch the weather; don't stay up too late.

```
swift run farming-game     # play (macOS)
swift test                 # the rules, as tests
```

## Controls (macOS)

| Key | |
|---|---|
| Arrows / WASD | walk |
| Space | use what's in hand (on the tile in front) |
| E | interact: harvest, refill the can at the pond, pet an animal, feed and collect at the barn, ship at the bin, go to bed at the house |
| 1 – 5 | hoe, watering can, sickle, hammer, axe |
| 6 | seeds (press again for the next kind in season) |
| B / F | at the stall: buy a packet of the seeds in hand / a portion of fodder |

## How it is built

| Module | What |
|---|---|
| `FarmEngine` | The rules. Plain Swift: no Foundation, no rendering, no strings. Deterministic: all chance comes from one seeded `Dice`. |
| `FarmScene` | A SpriteKit scene that draws a `Game` and turns keys into actions. Owns no rules. |
| `FarmingGameApp` | A macOS window around the scene. |

### The engine in one page

A `Game` only moves forward three ways:

1. **`perform(_ action:)`**: the farmer acts on the tile in front. An
   action that can't be done throws an `ActionError` and changes nothing.
2. **`passTime(minutes:)`**: the clock. The day starts at 6:00, evening
   darkens the farm from 17:00, and at 2:00 the farmer passes out.
3. **`sleep()`**: the night, in this order:
   1. the shipping bin pays;
   2. the field: watered crops in season grow a day, crops of a season that
      just ended wither, dry empty soil may go back to grass, weeds sprout;
   3. the animals: fed ones make eggs or milk and like you more, hungry
      ones sulk and may fall sick;
   4. rest: full stamina after bed before midnight, 70 % after a late
      night, 50 % after passing out;
   5. the calendar turns and the forecast becomes today's weather;
   6. rain waters all the soil, and a storm may wash young crops away.

Read the files in this order: `Game.swift`, `Action.swift`,
`Game+Work.swift`, `Game+Night.swift`, then `FarmMap+Night.swift`,
`Animal.swift`, `Crop.swift`. The tests in `Tests/FarmEngineTests` state
the same rules as examples.

## Art

The game draws simple shapes until real pictures exist: drop PNGs into
`Sources/FarmScene/Art/` (names and sizes in its README) and they replace
the shapes one by one.

## License

MIT, see [LICENSE](LICENSE).
