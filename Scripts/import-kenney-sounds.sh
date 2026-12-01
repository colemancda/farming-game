#!/bin/bash
# Converts the sounds the game uses from Kenney's audio packs (CC0,
# kenney.nl) into Sources/FarmScene/Sounds under the game's names.
#
#   Scripts/import-kenney-sounds.sh <folder with "Audio"> [Sources/FarmScene/Sounds]
#
# The packs are Ogg Vorbis, which Apple's audio doesn't play, so each file is
# converted to AAC (.m4a) with ffmpeg.
set -euo pipefail
ROOT="${1:?usage: import-kenney-sounds.sh <folder with \"Audio\"> [output folder]}"
OUT="${2:-Sources/FarmScene/Sounds}"
command -v ffmpeg >/dev/null || { echo "ffmpeg is needed (brew install ffmpeg)"; exit 1; }
mkdir -p "$OUT"

# game name | file in the packs | bitrate
SOUNDS='
music-farm|Music Loops/Loops/Farm Frolics.ogg|128k
step-1|Impact Sounds/Audio/footstep_grass_000.ogg|64k
step-2|Impact Sounds/Audio/footstep_grass_001.ogg|64k
step-3|Impact Sounds/Audio/footstep_grass_002.ogg|64k
hoe|Impact Sounds/Audio/impactSoft_medium_000.ogg|64k
watering-can|Foley Sounds/Audio/Water/sinkWater1.ogg|64k
sickle|Foley Sounds/Audio/Woosh/woosh2.ogg|64k
hammer|Foley Sounds/Audio/Rocks/stoneHit2.ogg|64k
axe|RPG Audio/Audio/chop.ogg|64k
stump-falls|Impact Sounds/Audio/impactWood_medium_000.ogg|64k
sow|Foley Sounds/Audio/Helmet/setDown1.ogg|64k
harvest|Interface Sounds/Audio/pluck_002.ogg|64k
refill|Foley Sounds/Audio/Water/sinkWater3.ogg|64k
coins|RPG Audio/Audio/handleCoins.ogg|64k
collect|Foley Sounds/Audio/Helmet/pickup2.ogg|64k
pet|Interface Sounds/Audio/confirmation_001.ogg|64k
door|RPG Audio/Audio/doorClose_1.ogg|64k
passed-out|Impact Sounds/Audio/impactSoft_heavy_000.ogg|64k
new-day|Music Jingles/Audio (Pizzicato)/jingles-pizzicato_00.ogg|96k
new-animal|Music Jingles/Audio (Steeldrum)/jingles-steel_01.ogg|96k
menu-move|Interface Sounds/Audio/select_001.ogg|64k
menu-close|Interface Sounds/Audio/close_001.ogg|64k
error|Interface Sounds/Audio/error_001.ogg|64k
'

count=0
while IFS='|' read -r name file rate; do
  [ -z "$name" ] && continue
  ffmpeg -y -loglevel error -i "$ROOT/Audio/$file" -vn -c:a aac -b:a "$rate" "$OUT/$name.m4a"
  count=$((count + 1))
done <<< "$SOUNDS"
echo "wrote $count sounds to $OUT"
