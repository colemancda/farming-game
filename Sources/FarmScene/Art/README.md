# Art

Drop a PNG named after a picture into this folder and the game uses it
instead of the shape drawn in code (`Placeholder.swift`). The art is pixel
art at 16 × 16 pixels a tile, shown at 2x with sharp pixels; buildings
cover their footprint in tiles. Transparent backgrounds for everything that
sits on top of the ground.

Most pictures come from Kenney's **Tiny Farm** and **Tiny Town** packs
(CC0, [kenney.nl](https://www.kenney.nl)), copied and assembled by
`Scripts/import-kenney-art.swift`. The rest (water, stump, the farmer's
back and side views, potato, melon, eggplant, pumpkin) are drawn large in
`ArtSource/` and shrunk to 16 × 16 by `Scripts/shrink-art.swift` (sprites
as they are; `FULL=1 INSET=0.86` for tiles that fill their square). Two
pictures are made by the game itself when there is no file: `grass-winter`
(the grass under snow) and `water-corner` (the pond edge with a second bank).

| File | What | Tiles |
|---|---|---|
| `grass`, `path`, `water` | ground | 1 × 1 |
| `soil-dry`, `soil-wet` | tilled ground | 1 × 1 |
| `weeds`, `stone`, `stump` | on the ground | 1 × 1 |
| `fence-h`, `fence-h-start`, `fence-h-end`, `fence-v`, `fence-v-top`, `fence-v-bottom`, `fence-corner-tl` / `-tr` / `-bl` / `-br`, `fence-tee-down` | fence pieces, chosen by which neighbors are fences | 1 × 1 |
| `crop-seed`, `crop-sprout`, `crop-young`, `crop-withered` | any crop growing (shared) | 1 × 1 |
| `crop-sprout-<crop>`, `crop-young-<crop>`, `crop-withered-<crop>` | a crop's own stage, if drawn (else the shared one) | 1 × 1 |
| `crop-ripe-<crop>` (`turnip`, `potato`, `strawberry`, `tomato`, `corn`, `melon`, `carrot`, `eggplant`, `pumpkin`) | a ripe crop | 1 × 1 |
| `player-down`, `player-up`, `player-left`, `player-right` | the farmer | 1 × 1 |
| `chicken`, `cow` | animals | 1 × 1 |
| `house` | | 4 × 3 |
| `barn` | | 5 × 3 |
| `stall` | | 2 × 2 |
| `shipping-bin` | | 1 × 1 |
| `player-<dir>-walk-1`, `player-<dir>-walk-2` | walking frames, shown in turn while stepping | 1 × 1 |
| `player-<dir>-work` | the swing of a tool (none: the standing picture) | 1 × 1 |
| `chicken-walk`, `chicken-peck`, `cow-walk`, `cow-graze` | animal poses | 1 × 1 |
| `chicken-sick`, `cow-sick` | a sick animal (none: the animal turns grey) | 1 × 1 |
| `chick` | a chick, drawn smaller (a calf is the cow drawn smaller) | 1 × 1 |
| `incubator` | beside the barn once bought | 1 × 1 |
| `icon-milk-pail` | the milk pail | 1 × 1 |
| `grass-fall`, `grass-winter` | the season's grass | 1 × 1 |
| `water-2`, `water-edge`, `water-edge-2`, `water-corner` | the pond: shimmer frames and banks (drawn with the bank on top, turned by the game) | 1 × 1 |
| `water-lily` | on the middle of the pond | 1 × 1 |
| `icon-weather-<weather>` (`sunny`, `rainy`, `stormy`, `snowy`), `icon-coin` | HUD icons | 1 × 1 |
| `app-icon` | the app's icon | 512 × 512 px |
| `icon-tool-<tool>` (`hoe`, `watering-can`, `sickle`, `hammer`, `axe`) | the tool in hand and in the rucksack | 1 × 1 |
| `icon-produce-<crop>` | a harvested crop (else its `crop-ripe-<crop>`) | 1 × 1 |
| `icon-seeds-<crop>` | a seed bag: the sack with the crop on it | 1 × 1 |
| `icon-egg`, `icon-milk`, `icon-fodder`, `icon-lumber` | rucksack items | 1 × 1 |
