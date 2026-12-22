#!/bin/bash
# Dźwięki menu warsztatu z ElevenLabs (Sound Effects). Wymaga ELEVENLABS_API_KEY.
# bash tools/audio/workshop_sounds.sh [nazwa...]   - bez nazw: wszystkie
# Surowe pliki idą do $RAW (domyślnie /tmp/workshop_sfx), gotowe do assets/audio/workshop/.
cd "$(dirname "$0")/../.."
RAW=${RAW:-/tmp/workshop_sfx}
mkdir -p "$RAW" assets/audio/workshop
declare -A LEN PROMPT
add() { LEN[$1]=$2; PROMPT[$1]=$3; }
add move 0.5 "single short soft mechanical click of a car garage menu selector, dry, close up, no music"
add select 0.5 "short satisfying metallic clunk of a toolbox drawer latch closing, single hit, close up"
add back 0.5 "short soft low thud of a toolbox lid closing gently, single hit, close up"
add buy 1.6 "old mechanical cash register cha-ching with the drawer sliding open and a coin rattle, close up, no music"
add install 1.8 "pneumatic impact wrench rattling bolts tight in a car garage, two quick bursts, close up"
add denied 0.6 "short dull buzzer error beep of an old garage machine, single low tone"
add preview 0.6 "short soft whoosh of a spray paint can, single quick spray, close up"
# --- Klaksony (kategoria "Klakson" w warsztacie, Q w aucie)
add horn_stock 0.8 "single short honk of an old delivery van car horn, slightly tired and nasal, close up, no music"
add horn_truck 1.5 "loud deep air horn blast of a big semi truck, one long powerful honk, outdoors"
add horn_melody 2.2 "comical musical car horn playing a short cheeky trumpet-like melody of five quick notes, cartoonish, outdoors"
add horn_clown 1.0 "squeaky rubber clown bicycle horn, two quick honks, cartoon, close up"
add horn_goose 1.2 "angry goose honking loudly twice, close up, outdoors"
# --- Nitro (pętla, dopóki kierowca trzyma sprint)
add nitro 3.0 "nitrous oxide boost blasting from a race car exhaust, continuous roaring jet flame whoosh with high pressure hiss, steady, no music"
names=("$@")
[ ${#names[@]} -eq 0 ] && names=("${!LEN[@]}")
for n in "${names[@]}"; do
	python tools/audio/elevenlabs_sfx.py "$RAW/$n.wav" "${LEN[$n]}" "${PROMPT[$n]}" 0.6 && \
		python tools/audio/process_sfx.py trim "$RAW/$n.wav" "assets/audio/workshop/$n.wav"
done
