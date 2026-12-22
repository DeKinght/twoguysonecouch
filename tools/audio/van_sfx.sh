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
# --- Silnik: ciężki sześciocylindrowy diesel jak w ciężarówce, trzy zakresy obrotów
loop engine_idle 5 "big heavy truck six cylinder diesel engine idling at 600 RPM, slow deep chugging diesel knock with very low rumble"
loop engine_mid 5 "big heavy truck six cylinder diesel engine pulling hard at 1200 RPM, deep throaty low growl, bassy and powerful"
loop engine_high 5 "big heavy truck six cylinder turbo diesel engine under full load at 1900 RPM, massive deep roar, bassy, not a sports car"
hit engine_start 2.5 "heavy truck starter motor cranking slowly for one second, then a big diesel engine catches with a deep rumble and settles into idle"
hit engine_stop 1.5 "heavy truck diesel engine being switched off, a few last deep knocks, shudder and silence"
# --- Skrzynia i sprzęgło
hit shift_up_a 0.6 "manual gearbox shift in an old van heard from inside the cabin, soft clutch thump and a solid gear lever clunk"
hit shift_up_b 0.6 "truck gear stick moved into the next gear, short dull mechanical clack-clunk"
hit shift_down_a 0.7 "manual gearbox downshift in an old van, gear lever clunk with a short gritty synchro rub"
hit air_shift_a 0.9 "heavy truck pneumatic air release right after a gear change, one short breathy pssht, soft"
hit air_shift_b 0.9 "semi truck turbo and air valve sneeze when the driver lifts the throttle to shift gears, short tsshh"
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
