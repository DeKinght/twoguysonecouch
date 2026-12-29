#!/bin/bash
# Surowe nagrania dostawczaka graczy z ElevenLabs (PŁATNE). Wymaga ELEVENLABS_API_KEY.
# RAW=katalog bash tools/audio/van_sfx.sh [nazwa...]     (bez nazw: tylko lista)
# Potem: python tools/audio/van_process.py katalog  -> assets/audio/van/*.wav (strojenie, pętle, głośność)
# Głośność w grze i logikę (biegi, poślizg) trzyma scripts/vehicles/van_sound.gd.
cd "$(dirname "$0")/../.."
RAW=${RAW:-/tmp/van_sfx}
mkdir -p "$RAW"
C="close-up, dry, realistic, no music, no voices"
declare -A P L M
noise() { L[$1]=$2; P[$1]="$3, $C"; M[$1]=loop; }
hit() { L[$1]=$2; P[$1]="$3, $C"; M[$1]=; }
hit engine_start 2.5 "big block V8 engine starting: short starter whirr, then it fires up with a deep throaty bark and settles into a lumpy idle"
hit engine_stop 1.5 "big block V8 engine switched off, deep lumpy exhaust rumble dying down in the last few pulses"
# --- Rozruch, powietrze (silnik i biegi busa liczy tools/audio/van_engine.py)
hit lift_b 1.0 "big V8 truck exhaust deceleration burble, a few soft low pops and gurgles fading out, bassy, no hiss"
hit air_stop 1.6 "heavy truck air brakes releasing after coming to a stop, long relaxed psshhhh fading out"
# --- Hamulce
noise brake_rub 4 "worn brake pads rubbing on a rusty disc of a slowing van, low soft continuous friction hiss and scrape, no squeal"
hit brake_squeak 1.0 "short brake squeak of an old delivery van coming to a stop, one gentle falling squeal"
hit handbrake_on 0.7 "car handbrake lever pulled up quickly, ratchet clicks"
hit handbrake_off 0.5 "car handbrake lever released, button click and lever drop"
# --- Opony
noise tire_squeal 4 "car tires squealing continuously in a hard corner on dry asphalt, steady medium pitch rubber howl, no engine"
noise tire_scrub 4 "locked rear tires of a van sliding sideways on asphalt, continuous rough rubber skid, low pitch with grit, no engine"
noise tire_dirt 4 "van tires sliding over gravel and dry grass, continuous dirt and small stones scraping, no engine"
hit tire_chirp 0.6 "one very short tire chirp on asphalt when a car pulls away hard, no engine"
# --- Nadwozie
hit body_bump_a 0.8 "old delivery van driving over a bump, dull suspension thud with a little loose panel rattle"
hit crash_light 0.9 "low speed car bump into an obstacle, bumper plastic crunch and dull metal knock"
hit crash_hard 1.6 "van crashing hard into a wall, heavy metal crunch, glass bits and debris settling"
[ $# -eq 0 ] && { echo "${!P[@]}"; exit; }
export RAW
i=0
for n in "$@"; do   # nazwa albo nazwa=wariant (druga próba tego samego opisu)
	k=${n%%=*}
	python tools/audio/elevenlabs_sfx.py "$RAW/${n/=/__}.wav" "${L[$k]}" "${P[$k]}" 0.55 ${M[$k]} &
	i=$((i+1)); [ $((i%4)) -eq 0 ] && wait
done
wait
