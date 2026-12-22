#!/bin/bash
# Dźwięki otoczenia z ElevenLabs (Sound Effects). Wymaga ELEVENLABS_API_KEY.
# bash tools/audio/ambient_sounds.sh [nazwa...]   - bez nazw: wszystkie
# Surowe pliki idą do $RAW (domyślnie /tmp/ambient_sfx), obróbka do gry:
#   python tools/audio/ambient_process.py $RAW
# Pętle (L) generuje model z zapętlaniem - szew jest gładki. Jednorazowe (S) mają 2 wersje (_a, _b).
cd "$(dirname "$0")/../.."
RAW=${RAW:-/tmp/ambient_sfx}
mkdir -p "$RAW"
declare -A LEN PROMPT KIND
add() { KIND[$1]=$2; LEN[$1]=$3; PROMPT[$1]=$4; }

# --- Pętle (tło) ---
add wind L 20 "gentle steady outdoor wind breeze ambience in an open suburban area, soft airy whoosh, no birds, no voices, no music"
add city_hum L 20 "distant city traffic hum ambience heard from a few streets away, far cars and soft urban rumble, no horns, no voices, no music"
add interior_hum L 15 "quiet empty industrial warehouse room tone, faint low ventilation hum and soft air, no voices, no music"
add leaves L 12 "leaves of a big tree rustling in a gentle breeze, close, soft, no birds, no voices, no music"
add sea L 20 "small harbor water waves lapping against a concrete quay and wooden posts, gentle sloshing, no seagulls, no voices, no music"
add fluorescent L 8 "close old fluorescent tube light fixture buzzing, steady electrical hum with slight crackle, no music"
add birds L 20 "morning songbirds chirping in trees in a quiet park, several birds at a distance, no wind, no voices, no music"

# --- Jednorazowe ---
add lamp_flicker S 1.3 "old fluorescent tube light flickering off and back on, electrical zap buzz crackle and ballast click, close, dry, no music"
add bird S 2.5 "a single small songbird chirping one short melodic phrase, close, outdoors, dry, no music"
add crow S 2.5 "a crow cawing two times, a bit distant, outdoors, no music"
add dog S 2.5 "a dog barking three times in the distance in a suburban neighborhood, no music"
add horn S 2.0 "a distant car horn honking twice somewhere in the city, far away, no music"
add siren S 7.0 "a distant ambulance siren passing far away across the city, faint, fading, no music"
add creak S 2.0 "metal warehouse roof creaking from heat expansion, a single slow creak with a soft ping, interior, no music"
add pipe S 1.5 "water pipe knocking and ticking inside a wall, a few short knocks, interior, no music"
add seagull S 2.5 "a seagull calling by the harbor, outdoors, a bit distant, no music"
add plane S 9.0 "a small airplane flying high overhead in the distance, slow drone fading in and out, no music"

# ElevenLabs pozwala na 6 zapytań naraz - pracujemy partiami po 5. Gotowe pliki pomijamy.
names=("$@")
[ ${#names[@]} -eq 0 ] && names=("${!LEN[@]}")
jobs_list=()
for n in "${names[@]}"; do
	if [ "${KIND[$n]}" = "L" ]; then
		jobs_list+=("$n|$RAW/${n}.wav|loop")
	else
		jobs_list+=("$n|$RAW/${n}_a.wav|" "$n|$RAW/${n}_b.wav|")
	fi
done
running=0
for j in "${jobs_list[@]}"; do
	IFS='|' read -r n out loop <<< "$j"
	[ -s "$out" ] && continue
	python tools/audio/elevenlabs_sfx.py "$out" "${LEN[$n]}" "${PROMPT[$n]}" 0.55 $loop &
	running=$((running + 1))
	if [ $running -ge 5 ]; then wait; running=0; fi
done
wait
