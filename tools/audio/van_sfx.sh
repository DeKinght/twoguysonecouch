#!/bin/bash
# Surowe nagrania dostawczaka graczy z ElevenLabs (PŁATNE). Wymaga ELEVENLABS_API_KEY.
# RAW=katalog bash tools/audio/van_sfx.sh [nazwa...]     (bez nazw: tylko lista)
# Potem: python tools/audio/van_process.py katalog  -> assets/audio/van/*.wav (strojenie, pętle, głośność)
# Głośność w grze i logikę (biegi, poślizg) trzyma scripts/vehicles/van_sound.gd.
cd "$(dirname "$0")/../.."
RAW=${RAW:-/tmp/van_sfx}
mkdir -p "$RAW"
C="close-up, dry, realistic, no music, no voices"
T="perfectly steady constant RPM held the whole time, no revving, no gear changes, close exhaust and engine bay recording, realistic, no music, no voices, no wind"
declare -A P L M
loop() { L[$1]=$2; P[$1]="$3, $T"; M[$1]=loop; }
noise() { L[$1]=$2; P[$1]="$3, $C"; M[$1]=loop; }
hit() { L[$1]=$2; P[$1]="$3, $C"; M[$1]=; }
# --- Silnik: wielkie amerykańskie V8, cztery zakresy obrotów
loop engine_idle 5 "big block American V8 engine idling at 650 RPM, deep lumpy cross-plane exhaust burble, potato potato rumble, strong bass"
loop engine_low 5 "big block American V8 engine held at 1200 RPM, deep throaty bubbling exhaust rumble, strong bass"
loop engine_mid 5 "big block American V8 engine held at 2000 RPM under load, deep aggressive throaty exhaust growl, strong bass"
loop engine_high 5 "big block American V8 engine held at 3300 RPM under full load, loud powerful raw exhaust roar, deep and throaty"
hit engine_start 2.5 "big block V8 engine starting: short starter whirr, then it fires up with a deep throaty bark and settles into a lumpy idle"
hit engine_stop 1.5 "big block V8 engine switched off, deep lumpy exhaust rumble dying down in the last few pulses"
# --- Skrzynia i sprzęgło
hit shift_up_a 0.6 "heavy manual truck gearbox engaging the next gear, one deep solid muffled metal thunk"
hit shift_up_b 0.6 "drivetrain of a big pickup truck taking up load after a gear change, single low dull clunk"
hit shift_down_a 0.7 "manual gearbox downshift in an old van, gear lever clunk with a short gritty synchro rub"
hit lift_a 1.0 "V8 exhaust overrun burble when the driver lifts off the throttle, short deep bubbling gurgle, low pitch, no hiss, no whistle"
hit lift_b 1.0 "big V8 truck exhaust deceleration burble, a few soft low pops and gurgles fading out, bassy, no hiss"
hit air_stop 1.6 "heavy truck air brakes releasing after coming to a stop, long relaxed psshhhh fading out"
hit blowoff 0.8 "short soft diesel turbo blow-off flutter, air pressure release psst"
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
noise road_roll 6 "interior of a van coasting on asphalt road, soft tire roll noise and air rush, no engine, no traffic, steady"
# --- Nadwozie
hit body_bump_a 0.8 "old delivery van driving over a bump, dull suspension thud with a little loose panel rattle"
hit body_bump_b 0.8 "empty box truck body hitting a pothole, hollow metal thump and short rattle"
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
