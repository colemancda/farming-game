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
`ArtSource/` and shrunk to 16 × 16 by `Scripts/shrink-art.swift`.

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
| `icon-tool-<tool>` (`hoe`, `watering-can`, `sickle`, `hammer`, `axe`) | the tool in hand and in the rucksack | 1 × 1 |
| `icon-produce-<crop>` | a harvested crop (else its `crop-ripe-<crop>`) | 1 × 1 |
| `icon-seeds-<crop>` | a seed bag: the sack with the crop on it | 1 × 1 |
| `icon-egg`, `icon-milk`, `icon-fodder`, `icon-lumber` | rucksack items | 1 × 1 |
