class_name VanRadio
extends Node3D
## Radio w busie (dziecko Van, ".../Radio" u wszystkich): cztery stacje, na zmianę kawałek i wejście spikera -
## reklama firmy z którejś okleiny albo komunikat drogowy, który komentuje jazdę załogi. R przełącza stację.
## Co gra, ustala host (Van.net_radio = [stacja, segment]); parzyste segmenty to muzyka, nieparzyste spiker.

signal changed

const DIR: String = "res://assets/audio/radio/"
const VOICE: String = "res://assets/audio/ui/tel_gada_%s.wav"
const TALK_TIME: float = 7.5
const COOLDOWN: float = 0.25
const MUSIC_DB: float = -9.0
const UNDER_VOICE_DB: float = -21.0       ## muzyka pod głosem spikera
const VOICE_DB: float = -3.0
const INSIDE_DB: float = 7.0              ## tyle głośniej w kabinie: słychać je uszami postaci, a nie z kamery kilka metrów za autem
const OUTSIDE_DB: float = -12.0           ## tyle ciszej słyszy ten, kto nie siedzi w tym aucie...
const OUTSIDE_CUTOFF: float = 1400.0      ## ...i bez góry, jak zza zamkniętych drzwi [Hz]
const REACH: float = 45.0                 ## dalej na ulicy radia nie słychać [m]
const INSIDE_CUTOFF: float = 5000.0

## Teksty po angielsku, jak napisy na busach.
const STATIONS: Array[Dictionary] = [
	{"name": "REGRET FM", "tag": "The hits you texted your ex to", "color": Color("ff5fa8"), "songs": ["regret_1", "regret_2", "regret_3", "regret_4", "regret_5"], "voice": "gwiazda", "ads": [
		"Regret Cola. Taste it twice. Once going down.",
		"New Regret Cola Zero. Zero sugar. Zero survivors in the focus group.",
		"You're listening to Regret FM. We know what you did, and it had a saxophone solo.",
		"Lonely? Try Second Opinion Dating. They already said no, but have you asked their sister?"]},
	{"name": "WHINE COUNTRY 101", "tag": "All truck, no luck", "color": Color("ffb03a"), "songs": ["whine_1", "whine_2", "whine_3", "whine_4", "whine_5"], "voice": "zenek", "ads": [
		"That was 'She Took the Dog and the Truck'. Next up: 'The Dog Came Back, He Says You're the Problem'.",
		"Thoughts & Prayers Insurance. You crash, we think about it.",
		"Big Earl's Used Trucks. If it runs, it's stolen. If it don't, it's nine ninety-five.",
		"This hour of heartbreak is sponsored by alcohol. Just, alcohol in general."]},
	{"name": "HOLD MUSIC RADIO", "tag": "Your call is important to us", "color": Color("6fd3c7"), "songs": ["hold_1", "hold_2", "hold_3", "hold_4", "hold_5"], "voice": "halinka", "ads": [
		"Bank of Debt. Your money is safe with us. You will never see it again.",
		"You are number four thousand and six in the queue. To leave the queue, buy a yacht.",
		"Bank of Debt. Missed a payment? We didn't. We never miss.",
		"All our agents are busy. Both of them. With each other."]},
	{"name": "FREEDOM 88.6", "tag": "Louder than facts", "color": Color("ff5a3c"), "songs": ["freedom_1", "freedom_2", "freedom_3", "freedom_4", "freedom_5"], "voice": "szef", "ads": [
		"Freedom isn't free. It's four easy payments of $49.99, plus shipping.",
		"Eagle Brand Bacon. Now with more eagle. Legal has asked us to stop saying that.",
		"Got a problem? Get a bigger truck. Got a bigger problem? See? You didn't get a big enough truck.",
		"Health care tip from Freedom 88.6: walk it off. If you can't walk, drive it off."]},
]
## Reklama kasyna: zdradza, w której stronie miasta dziś stoi. {side} = strona świata od Siedziby.
const CASINO_ADS: Array[String] = [
	"The Golden Couch! Tonight on the {side} side of town. Bring money. Or a couch.",
	"Feeling lucky? The Golden Couch has moved again. Look for the lights, {side} of the moving company.",
	"This traffic report is brought to you by The Golden Couch, {side} side. We accept furniture."]
const NEWS: Dictionary = {
	"crash": ["Traffic update: a moving van is redecorating downtown. With downtown.",
			"Breaking news: local van hits everything except its schedule.",
			"If you own a lamp post, please check on it. The movers are out."],
	"shortcut": ["Traffic update: a van has been seen using the stairs. Police describe the parking as 'ambitious'.",
			"City planners confirm: that was not a road. It is now."],
	"near": ["Eyewitnesses report a van passing with one coat of paint to spare. Not both vans' paint."],
	"rival": ["Business news: a moving company just lost its competition. At the lights. On purpose."],
}

var van: Van
var line: String = ""                     ## co mówi spiker (pusty = leci muzyka)

var _music: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D
var _shown := Vector3i(-1, -1, -1)
var _music_db: float = MUSIC_DB
var _outside: float = 0.0                 ## 0 = słucham z kabiny, 1 = z zewnątrz (u każdego gracza osobno)
var _t: float = 0.0
var _wait: float = 0.0
var _seen: Dictionary = {}                ## liczby DriveStyle przy ostatnim komunikacie (host)


func _ready() -> void:
	van = get_parent() as Van
	_music = _speaker(MUSIC_DB)
	_voice = _speaker(VOICE_DB)
	_outside = 0.0 if _inside() else 1.0
	_loudness()


func _speaker(db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.position = Vector3(0, 0.9, 0.8) * Van.S
	p.unit_size = 9.0
	p.max_distance = REACH
	p.volume_db = db
	p.bus = &"Music"          # suwak „Muzyka” ścisza całe radio: kawałki, szum strojenia i spikera
	add_child(p)
	return p


func station() -> Dictionary:
	return STATIONS[van.net_radio.x - 1] if van.net_radio.x > 0 else {}


## Ktokolwiek w kabinie kręci gałką: następna stacja, po ostatniej cisza.
func request_next() -> void:
	if multiplayer.is_server():
		_rpc_next()
	else:
		_rpc_next.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_next() -> void:
	var by: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or van.seat_of(by if by != 0 else multiplayer.get_unique_id()) < 0 or _wait > 0.0:
		return
	_wait = COOLDOWN
	van.net_radio = Vector3i((van.net_radio.x + 1) % (STATIONS.size() + 1), randi() % 100 * 2, -1)


func _process(delta: float) -> void:
	_wait -= delta
	_t += delta
	if van.net_radio != _shown:
		_tune()
	var on: bool = van.net_radio.x > 0 and van.net_seats.count(0) < Van.SEAT_COUNT
	_outside = move_toward(_outside, 0.0 if _inside() else 1.0, delta * 4.0)
	_loudness()
	_music.stream_paused = not on
	_voice.stream_paused = not on
	if on and multiplayer.is_server() and _t > _length():
		var talk: bool = van.net_radio.y % 2 == 0
		van.net_radio = Vector3i(van.net_radio.x, van.net_radio.y + 1, _pick_news() if talk else -1)


func _inside() -> bool:
	if Couch.split():
		return van.seat_of(1) >= 0 or van.seat_of(2) >= 0
	return van.seat_of(multiplayer.get_unique_id()) >= 0


func _loudness() -> void:
	var more: float = lerpf(INSIDE_DB, OUTSIDE_DB, _outside)
	_music.volume_db = _music_db + more
	_voice.volume_db = VOICE_DB + more
	var cab: bool = _outside < 0.5
	for p: AudioStreamPlayer3D in [_music, _voice]:
		# W kabinie odległość i strona kamery się nie liczą, na zewnątrz zwykły dźwięk 3D z auta.
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED if cab else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_distance = 0.0 if cab else REACH
		p.panning_strength = 0.0 if cab else 1.0
		p.attenuation_filter_cutoff_hz = lerpf(INSIDE_CUTOFF, OUTSIDE_CUTOFF, _outside)


func _length() -> float:
	return TALK_TIME if van.net_radio.y % 2 == 1 else (_music.stream.get_length() if _music.stream != null else 30.0)


## W której stronie miasta stoi dziś kasyno („” = nie ma go albo ekipa już je znalazła).
func casino_side() -> String:
	var gen := get_tree().get_first_node_in_group("world_generator") as WorldGenerator
	if gen == null or gen.casino == null or gen.casino.desk == null or gen.casino.desk.found:
		return ""
	var d: Vector2 = Vector2(gen.casino.position.x, gen.casino.position.z) - WorldGenerator.HQ_CENTER
	return ["east", "southeast", "south", "southwest", "west", "northwest", "north", "northeast"][posmod(roundi(d.angle() / (PI / 4.0)), 8)]


## Komunikat o tym, co załoga wywinęła od ostatniego razu: numer w NEWS (rodzaj * 10 + tekst) albo -1 = reklama.
func _pick_news() -> int:
	var drive := DriveStyle.of(get_tree())
	if drive == null:
		return -1
	var now: Dictionary = {"crash": int(drive.record["crashes"]), "shortcut": int(drive.record["shortcuts"]), "near": int(drive.record["near"]) / 4, "rival": int(drive.record.get("rivals", 0))}
	var out: int = -1
	for k: String in ["rival", "shortcut", "crash", "near"]:
		if now[k] < int(_seen.get(k, 0)):   # nowe zlecenie liczy od zera
			_seen[k] = 0
		if now[k] > int(_seen.get(k, 0)) and out < 0:
			out = NEWS.keys().find(k) * 10 + randi() % (NEWS[k] as Array).size()
			_seen[k] = now[k]
	return out


func _tune() -> void:
	var was: Vector3i = _shown
	_shown = van.net_radio
	_t = 0.0
	line = ""
	_voice.stop()
	var s: Dictionary = station()
	if s.is_empty():
		_music.stop()
		changed.emit()
		return
	var seg: int = _shown.y
	if was.x != _shown.x and was.x >= 0:
		_voice.stream = load(DIR + "strojenie.ogg")
		_voice.play()
	if seg % 2 == 0:
		var songs: Array = s["songs"]
		_music.stream = load(DIR + String(songs[seg / 2 % songs.size()]) + ".ogg")
		_music_db = MUSIC_DB
		_loudness()
		_music.play()
	else:   # spiker mówi na tle przyciszonej muzyki
		var n: int = _shown.z
		line = NEWS.values()[n / 10][n % 10] if n >= 0 else (s["ads"] as Array)[seg / 2 % (s["ads"] as Array).size()]
		if n < 0 and seg / 2 % 3 == 1 and casino_side() != "":
			line = CASINO_ADS[seg / 6 % CASINO_ADS.size()].format({"side": casino_side()})
		_music_db = UNDER_VOICE_DB
		_loudness()
		if not _music.playing:
			_music.play()
		_voice.stream = load(VOICE % s["voice"])
		_voice.play()
	changed.emit()
