extends Node
## Autoload "Voice": rozmowa głosowa na odległość. Słychać tylko tych, którzy stoją blisko (VoiceSpeaker.RANGE), z ich strony i coraz ciszej.
##
## Droga głosu: VoiceMic (mikrofon, wykrywanie mowy) -> VoiceCodec (paczki po 40 ms) -> RPC -> VoiceSpeaker (dźwięk 3D u kumpla).
## Paczkę dostaje tylko ten, kto może ją usłyszeć, więc rozproszona ekipa nie zapycha łącza hosta. Mikrofon włącza się dopiero,
## gdy jest z kim rozmawiać (albo gdy sprawdza się go w ustawieniach, albo ma się megafon: ten rozgania ludzi także graczowi bez ekipy).

signal changed                       ## wyciszenie, stan mikrofonu

enum {OPEN, KEY, OFF}                ## Settings.voice_mode

const MARGIN: float = 4.0            ## wysyłamy trochę dalej, niż słychać: pozycje w sieci są spóźnione [m]
const BIGGEST: int = VoiceMic.CHUNK * VoiceMic.PER_PACKET * 2
const NOD: float = 0.30              ## tak mocno głowa podskakuje przy mówieniu [rad]
const CHANNEL: int = 2               ## własny kanał: głos nie czeka na nic innego (Steam ma tylko kanały 0-3, trójkę zajmuje GearWorld)
const EFFORT_GAP: float = 0.5        ## tak często host dowiaduje się, jak głośno ktoś mówi na włamaniu albo że mówi przez megafon [s]

var muted: bool = false:
	set(v):
		if v != muted:
			muted = v
			changed.emit()
## Podgląd miernika w ustawieniach: mikrofon słucha także bez ekipy. Otwarcie zakładki próbuje jeszcze raz znaleźć mikrofon.
var preview: bool = false:
	set(v):
		if v and not preview:
			broken = false
		preview = v
## "Posłuchaj siebie" w ustawieniach.
var echo: bool = false:
	set(v):
		if v != echo:
			echo = v
			changed.emit()
var broken: bool = false             ## mikrofonu nie dało się otworzyć
var mic := VoiceMic.new()
## Jak głośno mówię na tle swojego zwykłego głosu [dB]: 0 normalnie, minus szept (VoiceMic.take_effort).
var effort: float = 0.0

var _speakers: Dictionary = {}       ## peer -> VoiceSpeaker (0 = własny głos w teście)
var _volumes: Dictionary = {}        ## peer -> głośność z ustawień, 0..2
var _device: String = ""
var _effort_t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.changed.connect(_on_settings)


func _exit_tree() -> void:
	_stop_mic()


## Przez _input, bo komputer w Siedzibie i minigierki zabierają klawisze dla siebie, a gadać chce się i tam. Puszczenie sprawdza _process.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("voice") or event.is_echo():
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return                           # ktoś pisze
	if Settings.voice_mode == KEY:
		mic.key_down = true
	elif Settings.voice_mode == OPEN and is_live():
		muted = not muted


func _process(delta: float) -> void:
	var mates: PackedInt32Array = mates_online()
	_update_mic(not mates.is_empty())
	for id: int in _speakers.keys():
		if (id == 0 and not echo) or (id != 0 and not id in mates):
			(_speakers[id] as VoiceSpeaker).queue_free()
			_speakers.erase(id)
	if not mic.is_open():
		return
	mic.sense = Settings.voice_sense
	mic.by_key = Settings.voice_mode == KEY
	mic.muted = muted and Settings.voice_mode == OPEN
	mic.key_down = mic.key_down and Input.is_action_pressed("voice")
	mic.learning = HeistSession.live == null
	_tell_effort(delta)
	for packet: PackedByteArray in mic.take():
		if echo:
			_speaker(0).hear(packet)
		_send(packet, mates)


func _update_mic(company: bool) -> void:
	company = company and not Couch.split()      # obaj siedzą w jednym pokoju
	var wanted: bool = Couch.role != Couch.GUEST and Settings.voice_mode != OFF and (company or preview or echo or _has_megaphone())
	if not wanted:
		broken = false
		if mic.is_open():
			_stop_mic()
			changed.emit()
	elif not broken and (not mic.is_open() or _device != Settings.voice_device):
		if _device != Settings.voice_device:
			_stop_mic()
			mic.remember(Settings.voice_usual)      # inny mikrofon ma inną głośność (Settings.set_voice_device ją zeruje)
		_device = Settings.voice_device
		broken = not mic.start(_device)
		changed.emit()


func _stop_mic() -> void:
	if mic.is_open():
		mic.stop()
		if _device == Settings.voice_device and mic.known >= VoiceMic.USUAL_FIRST:
			Settings.set_voice_usual(mic.usual_db)


func _on_settings() -> void:
	if broken and _device != Settings.voice_device:
		broken = false


# --- Sieć -----------------------------------------------------------------------------

## Pozostali gracze w ekipie.
func mates_online() -> PackedInt32Array:
	var link: MultiplayerPeer = multiplayer.multiplayer_peer
	if link == null or link is OfflineMultiplayerPeer or link.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return PackedInt32Array()
	return multiplayer.get_peers()


## Słychać się bez względu na odległość: w lobby, na wczytywaniu, na podsumowaniu.
func gathered(peer: int) -> bool:
	return Net.input_locked or Net.get_player(peer) == null or Net.get_player(multiplayer.get_unique_id()) == null


func _reaches(peer: int) -> bool:
	if gathered(peer):
		return true
	var from: Vector3 = VoiceSpeaker.mouth(Net.get_player(multiplayer.get_unique_id()))
	return from.distance_to(VoiceSpeaker.mouth(Net.get_player(peer))) < VoiceSpeaker.reach(megaphone(_me())) + MARGIN


func _send(packet: PackedByteArray, mates: PackedInt32Array) -> void:
	var near: Array = Array(mates).filter(_reaches)
	if near.size() == mates.size() and not near.is_empty():
		_rpc_talk.rpc(packet)            # do wszystkich: gość wysyła raz, a rozdziela host
		return
	for id: int in near:
		_rpc_talk.rpc_id(id, packet)


@rpc("any_peer", "call_remote", "unreliable", CHANNEL)
func _rpc_talk(packet: PackedByteArray) -> void:
	var from: int = multiplayer.get_remote_sender_id()
	if Settings.voice_mode != OFF and VoiceCodec.valid(packet, BIGGEST) and from in mates_online():
		_speaker(from).hear(packet)


## Włamanie i megafon: świat słyszy, co mówimy. Hałas liczy host, a paczki głosu dochodzą do niego tylko z bliska, więc dostaje samą głośność.
func _tell_effort(delta: float) -> void:
	_effort_t -= delta
	if _effort_t > 0.0:
		return
	var now: float = mic.take_effort()
	if now == -INF:
		return
	_effort_t = EFFORT_GAP
	effort = now
	if not megaphone(_me()) and (HeistSession.live == null or HeistSession.voice_noise(now) <= 0.0):
		return
	if multiplayer.is_server():
		_world_hears(1, now)
	else:
		_rpc_effort.rpc_id(1, now)


@rpc("any_peer", "call_remote", "unreliable", CHANNEL)
func _rpc_effort(db: float) -> void:
	if multiplayer.is_server():
		_world_hears(multiplayer.get_remote_sender_id(), db)


## Host.
func _world_hears(peer: int, db: float) -> void:
	HeistSession.voice(peer, db)
	var who: Player = Net.get_player(peer)
	var gear := GearWorld.of(get_tree())
	if gear != null and megaphone(who):
		gear.server_megaphone(who)


func _speaker(peer: int) -> VoiceSpeaker:
	if not _speakers.has(peer):
		var s := VoiceSpeaker.make(peer)
		s.volume = volume_of(peer)
		add_child(s)
		_speakers[peer] = s
	return _speakers[peer]


# --- Dla interfejsu i postaci ---------------------------------------------------------

## Mikrofon działa i ktoś może nas usłyszeć (przez megafon także przechodnie).
func is_live() -> bool:
	return mic.is_open() and (not mates_online().is_empty() or _has_megaphone())


func _me() -> Player:
	return Net.get_player(multiplayer.get_unique_id())


func _has_megaphone() -> bool:
	var me: Player = _me()
	return me != null and me.gear != null and me.gear.has("megafon")


## Trzyma megafon w ręku, więc mówi przez niego (leżąc i w aucie nie).
static func megaphone(p: Player) -> bool:
	return p != null and p.gear != null and p.gear.active_id() == "megafon" and not p.is_down() and VoiceSpeaker.car_of(p) == null


## Podpowiedź przy megafonie w ręku.
func megaphone_hint() -> String:
	if Settings.voice_mode == OFF:
		return "turn on voice chat in settings"
	if broken:
		return "no microphone found"
	if Settings.voice_mode == KEY:
		return "hold [%s] and talk" % Settings.event_text("voice")
	return "mic muted, unmute with [%s]" % Settings.event_text("voice") if muted else "just talk"


## Jak głośno ktoś teraz mówi, 0..1 (własny głos: tylko ten, który idzie do ekipy).
func level_of(peer: int) -> float:
	if peer == multiplayer.get_unique_id():
		return clampf((mic.level - 0.35) * 2.2, 0.15, 1.0) if mic.talking else 0.0
	var s: VoiceSpeaker = _speakers.get(peer)
	return s.level if s != null else 0.0


## O ile unieść głowę mówiącej postaci [rad].
func nod(peer: int) -> float:
	return level_of(peer) * NOD


func volume_of(peer: int) -> float:
	return _volumes.get(peer, 1.0)


func set_volume(peer: int, value: float) -> void:
	_volumes[peer] = clampf(value, 0.0, 2.0)
	if _speakers.has(peer):
		(_speakers[peer] as VoiceSpeaker).volume = _volumes[peer]


## Co dzieje się z mikrofonem - do ustawień.
func status() -> String:
	if Settings.voice_mode == OFF:
		return "You can't hear anybody, and nobody can hear you."
	if broken:
		return "No microphone found. Plug one in and open this tab again."
	if Settings.voice_mode == KEY:
		return "Hold [%s] and talk." % Settings.event_text("voice")
	return "Just talk. [%s] mutes the mic." % Settings.event_text("voice")
