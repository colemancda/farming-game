# farming-game

Open Source Farming Simulator Game, written in Swift with SpriteKit.

Clear an overgrown field, till it, sow, water, harvest and ship your crops;
feed and pet your animals; watch the weather; don't stay up too late.
Save up for better tools, more animals and a bigger barn, and time your
shipping for the festivals.

The game saves itself every morning (in `~/Library/Application Support/Farming Game/`)
and picks up there next time. **Farm › New Farm…** (⌘N) starts over.

```
swift run farming-game     # play (macOS)
swift test                 # the rules, as tests
```

## Controls (macOS)

| Key | |
|---|---|
| Arrows / WASD | walk |
| Space | use what's in hand (on the tile in front) |
| E | interact: harvest, refill the can at the pond, pet an animal, feed and collect at the barn, ship at the bin, open the stall's menu, go to bed at the house |
| 1 – 5 | hoe, watering can, sickle, hammer, axe |
| 6 | seeds (press again for the next kind in season) |
| 7 | sprinklers (Space puts one down on empty soil or field grass; the hammer picks it back up) |
| 8 | the milk pail (Space milks the cow in front, once a day) |
| 9 | eggs (Space, facing the barn, puts one in the incubator) |
| I | the rucksack: your tools (★ upgraded) and everything you carry |
| ↑ ↓, Enter, Esc | in the stall's menu: choose, buy, close |

## What there is to buy

The stall (open 9:00 to 17:00) sells:

- the season's seeds, fodder and lumber;
- tool upgrades, once each: a hoe and a hammer that cost 1 stamina a swing,
  a watering can that holds 40, a sickle that cuts three tiles wide, an axe
  whose blows count double;
- chickens and cows, while the barn has room: 4 animals, or 8 after the
  barn extension;
- a milk pail (if you've lost yours), the incubator and vet visits;
- sprinklers: each one waters the 8 tiles around it every morning;
- the greenhouse: glass walls below the pen around a 3 × 3 plot where any
  season's crop grows, even in winter, and never withers when the season
  turns. Rain doesn't reach it. Once it's up, the stall sells every
  season's seeds.

Upgrades and the extension cost lumber as well as money. Chop stumps for it,
or buy it.

## Animals

- **Eggs:** a fed hen lays her egg on the pen's floor overnight. Pick it up
  with E; an egg left there until the next night goes bad.
- **Milk:** a grown, healthy cow gives milk once a day with the milk pail
  (you start with one); the happier she is, the bigger the milk. A cow
  that isn't milked is a little less happy the next morning.
- **Chicks:** the incubator (bought at the stall, set beside the barn)
  hatches an egg in 3 days. A chick grows into a laying hen after 7 fed
  days.
- **Calves:** a vet visit (bought at the stall) gives the happiest grown
  cow with affection 60 or more a calf, 14 days later. She gives no milk
  meanwhile. A calf grows into a cow after 14 fed days.
- Newborns need room in the barn; if it's full, they wait for it.

## Fine crops and the year

A crop that never went a night without water while it grew (by hand, by
rain or by sprinkler) is harvested **fine ★** and sells for half again as
much. After the last night of winter, the morning shows the year's tally:
shipped, earned, harvested (and how many fine), eggs and milk collected,
and things bought.

## Festivals

| When | | |
|---|---|---|
| Every Saturday | Market Day | everything shipped that day pays 25 % more |
| Fall 22 | Pumpkin Weigh-in | pumpkins shipped that day pay triple |
| Winter 25 | Midwinter Feast | that night every animal gains 10 affection |

## How it is built

| Module | What |
|---|---|
| `FarmEngine` | The rules. Plain Swift: no Foundation, no rendering, no strings. Deterministic: all chance comes from one seeded `Dice`. `Codable`, so a game saves and loads whole. |
| `FarmScene` | A SpriteKit scene that draws a `Game` and turns keys into actions. Owns no rules. |
| `FarmingGameApp` | A macOS window around the scene. |

### Drawing

Tiles are 32 × 32 points, characters stand on their tile and may be taller
than it, everything is drawn in front-to-back order by row, and a camera
follows the farmer. Characters can come as sprite sheets with four-frame
walk cycles. Details in `Sources/FarmScene/Art/README.md`.

### The engine in one page

A `Game` only moves forward three ways:

1. **`perform(_ action:)`**: the farmer acts on the tile in front. An
   action that can't be done throws an `ActionError` and changes nothing.
2. **`passTime(minutes:)`**: the clock. The day starts at 6:00, evening
   darkens the farm from 17:00, and at 2:00 the farmer passes out.
3. **`sleep()`**: the night, in this order:
   1. the shipping bin pays (with the day's festival bonus);
   2. the field: watered crops in season (or in the greenhouse) grow a day,
      a dry night costs a crop its chance to ripen fine, crops of a season
      that just ended wither (not in the greenhouse), dry empty soil may go
      back to grass, weeds sprout;
   3. the animals: old eggs go bad, fed hens lay new ones on the floor,
      fed animals like you more and the young grow, hungry ones sulk and
      may fall sick, unmilked cows are a little less happy, calves are
      born and the incubator hatches;
   4. rest: full stamina after bed before midnight, 70 % after a late
      night, 50 % after passing out;
   5. the calendar turns and the forecast becomes today's weather;
   6. rain waters all the soil outdoors, and a storm may wash young crops
      away;
   7. each sprinkler waters the soil around it.

   After the last night of winter the year's tally comes with the report.

Read the files in this order: `Game.swift`, `Action.swift`,
`Game+Work.swift`, `Game+Stall.swift`, `Game+Night.swift`, then `FarmMap+Night.swift`,
`Animal.swift`, `Crop.swift`, `Festival.swift`. The tests in `Tests/FarmEngineTests` state
the same rules as examples.

## Sound

Music and sound effects come from Kenney's audio packs (CC0), converted to
`.m4a` by `Scripts/import-kenney-sounds.sh` into `Sources/FarmScene/Sounds/`.
Turn music or effects off in the **Sound** menu; the game remembers.

## Art

The game draws simple shapes until real pictures exist: drop PNGs into
`Sources/FarmScene/Art/` (names and sizes in its README) and they replace
the shapes one by one.

## License

MIT, see [LICENSE](LICENSE).
