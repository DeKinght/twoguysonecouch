#!/bin/bash
# Dźwięki emotek z ElevenLabs (Sound Effects). Wymaga ELEVENLABS_API_KEY.
# bash tools/audio/emote_sounds.sh [nazwa...]   - bez nazw: wszystkie
# Surowe pliki idą do $RAW (domyślnie /tmp/emote_sfx), gotowe do assets/audio/emotes/.
cd "$(dirname "$0")/../.."
RAW=${RAW:-/tmp/emote_sfx}
mkdir -p "$RAW"
declare -A LEN PROMPT
add() { LEN[$1]=$2; PROMPT[$1]=$3; }
# --- Fajka
add pack 0.8 "rustling a soft paper cigarette pack and sliding out one cigarette, close up, no music"
add lighter_fail 0.6 "cheap plastic flint lighter wheel flick, sparks only, no flame, close up, single flick"
add lighter 1.0 "cheap plastic flint lighter flick and ignite, small gas flame catching, close up"
add inhale 1.0 "man taking a long drag on a cigarette, tobacco paper crackling and sizzling, inhaling through lips"
add exhale 1.4 "man slowly exhaling cigarette smoke through the mouth, long relaxed breath out, close up"
add exhale_nose 0.8 "man exhaling smoke sharply through his nose, two short nasal puffs"
add flick 0.5 "finger flick snapping a cigarette butt away, short sharp flick"
# --- Browar
add can_out 0.7 "pulling a beer can out of a denim overalls pocket, fabric rustle and light can tap"
add can_open 1.0 "opening a beer can, pull tab crack and fizzy carbonation hiss, close up"
add gulp 0.5 "one loud gulp, man swallowing beer, single gulp"
add aah 0.9 "short deep gruff 'aah' of relief after gulping cold beer, low bass male voice, big burly worker, one quick exhale-grunt, not moaning, not breathy, not sexual"
add burp 1.5 "huge long loud man burp, deep and rumbling, comedic"
add can_crush 0.7 "crushing an empty aluminum beer can against a plastic hard hat, sharp metallic crunch"
add toss 0.5 "quick short whoosh of tossing a small object over the shoulder"
add can_clank 0.8 "empty crushed aluminum beer can hitting a concrete floor and bouncing, metallic clank"

names=("$@")
[ ${#names[@]} -eq 0 ] && names=("${!LEN[@]}")
for n in "${names[@]}"; do
	python tools/audio/elevenlabs_sfx.py "$RAW/$n.wav" "${LEN[$n]}" "${PROMPT[$n]}" 0.6 && \
		python tools/audio/process_sfx.py trim "$RAW/$n.wav" "assets/audio/emotes/$n.wav"
done
