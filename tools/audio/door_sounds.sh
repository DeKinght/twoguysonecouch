#!/bin/bash
# Dźwięki drzwi z ElevenLabs (Sound Effects). Wymaga ELEVENLABS_API_KEY.
# bash tools/audio/door_sounds.sh [nazwa...]   - bez nazw: wszystkie
# Surowe pliki (po 2 wersje: nazwa_a, nazwa_b) idą do $RAW (domyślnie /tmp/door_sfx).
# Wybraną wersję przycina do assets/audio/doors/: python tools/audio/process_sfx.py trim ...
cd "$(dirname "$0")/../.."
RAW=${RAW:-/tmp/door_sfx}
mkdir -p "$RAW"
declare -A LEN PROMPT
add() { LEN[$1]=$2; PROMPT[$1]=$3; }
add metal_open 1.0 "opening a heavy steel workshop door, lever handle click and latch release, then very short hinge creak, quick, close up, dry, no music"
add metal_close 0.9 "heavy steel workshop door swinging shut, solid metallic thud and latch click, quick, close up, dry, no music"
add wood_open 0.9 "opening a wooden interior house door, handle turn and latch click, quick soft hinge creak, close up, dry, no music"
add wood_close 0.8 "wooden interior house door closing shut, solid wooden thump and latch click, quick, close up, dry, no music"

names=("$@")
[ ${#names[@]} -eq 0 ] && names=("${!LEN[@]}")
for n in "${names[@]}"; do
	for v in a b; do
		python tools/audio/elevenlabs_sfx.py "$RAW/${n}_$v.wav" "${LEN[$n]}" "${PROMPT[$n]}" 0.6 &
	done
	wait
done
