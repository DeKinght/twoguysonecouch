#!/bin/bash
# Surowe nagrania silników aut NPC z ElevenLabs (PŁATNE: 5 s na próbkę). Wymaga ELEVENLABS_API_KEY.
# RAW=katalog bash tools/audio/engine_sfx.sh nazwa...   np. v12_low v12_high   (bez nazw: tylko lista)
# Potem: python tools/audio/engine_loops.py katalog  -> pętle w assets/audio/engines/
cd "$(dirname "$0")/../.."
RAW=${RAW:-/tmp/engine_sfx}
mkdir -p "$RAW"
T="steady constant RPM held the whole time, no revving, no gear changes, close exhaust microphone recording, realistic, no music, no voices, no wind"
declare -A P
P[v12_low]="Italian V12 supercar engine idling, deep smooth rich exhaust burble"
P[v12_high]="Italian V12 supercar engine at high RPM under load, screaming smooth multi-cylinder exhaust howl"
P[v8_muscle_low]="big block American V8 muscle car idling with aggressive lumpy cam, deep loping bassy exhaust rumble"
P[v8_muscle_high]="big block American V8 muscle car engine held at constant high RPM on a dyno, continuous unbroken deep throaty roar, constant volume"
P[i3_low]="small modern three cylinder hatchback car engine idling, soft muffled exhaust hum"
P[i3_high]="small modern three cylinder hatchback car at medium high RPM, muffled growling car engine and exhaust"
P[i4_low]="ordinary four cylinder family sedan car engine idling, smooth muffled low exhaust purr"
P[i4_high]="ordinary four cylinder family sedan car engine at medium high RPM under load, muffled full-bodied exhaust drone"
P[i4_sport_low]="sporty four cylinder roadster car idling, warm raspy exhaust burble"
P[i4_sport_high]="sporty four cylinder roadster car at high RPM under load, raspy throaty sports exhaust growl"
P[boxer4_low]="vintage air-cooled flat four boxer engine of an old German beetle car idling, chugging putt-putt exhaust with low body"
P[boxer4_high]="vintage air-cooled flat four boxer engine of an old German beetle car at medium high RPM, clattering chugging exhaust growl with low body"
P[misfire_low]="old rusty worn-out car engine idling roughly with a misfiring cylinder, uneven sputtering, broken muffler, deep rattling exhaust"
P[misfire_high]="old rusty worn-out car engine at medium RPM with a misfiring cylinder, holed muffler, loud rough uneven rattling exhaust roar"
P[v6_low]="modern V6 SUV car engine idling, smooth deep muffled exhaust hum"
P[v6_high]="modern V6 SUV car engine at medium high RPM under load, smooth deep full-bodied exhaust growl"
P[turbo6_low]="tuned Japanese inline six turbo sports car idling, deep smooth big-bore exhaust burble"
P[turbo6_high]="tuned Japanese inline six turbo sports car at high RPM under load, deep powerful metallic exhaust howl with slight turbo whistle"
P[v8_low]="American V8 pickup truck engine idling, deep relaxed bassy exhaust burble"
P[v8_high]="American V8 pickup truck engine at medium high RPM under load, deep full throaty exhaust growl"
P[diesel4_low]="four cylinder diesel delivery van engine idling, clattering diesel knock with low rumble"
P[diesel4_high]="four cylinder turbo diesel delivery van engine at medium high RPM under load, gruff diesel growl"
P[diesel6_low]="big heavy truck six cylinder diesel engine idling, slow deep chugging rumble with diesel clatter"
P[diesel6_high]="big heavy truck six cylinder turbo diesel engine under full load at constant RPM, massive deep roar with turbo whine"
[ $# -eq 0 ] && { echo "${!P[@]}"; exit; }
export RAW
i=0
for n in "$@"; do   # po 3 naraz
	python tools/audio/elevenlabs_sfx.py "$RAW/$n.wav" 5 "${P[$n]}, $T" 0.6 loop &
	i=$((i+1)); [ $((i%3)) -eq 0 ] && wait
done
wait
