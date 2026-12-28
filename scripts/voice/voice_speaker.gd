class_name VoiceSpeaker
extends Node
## Głos jednego kumpla: składa paczki z sieci w ciągły dźwięk i gra go z ust jego postaci. Im dalej, tym ciszej, a od RANGE nic nie słychać;
## zza ściany, drzwi albo szyby auta głos jest przytłumiony. W lobby, na wczytywaniu i na podsumowaniu (Voice.gathered) słychać go zwyczajnie.
##
## Odległość liczymy od głowy własnej postaci, nie od kamery: w aucie kamera wisi 9 m za busem.

const RANGE: float = 30.0            ## [m]
const NEAR: float = 2.5              ## do tylu metrów pełny głos
## Przez megafon: dalej, głośniej, blaszanie i z przesterem.
const MEGA_RANGE: float = 70.0
const MEGA_NEAR: float = 8.0
const MEGA_GAIN: float = 1.6
const MEGA_LOW: float = 550.0         ## [Hz] pasmo tuby
const MEGA_HIGH: float = 3800.0
const MEGA_WALL: float = 0.7          ## ściana tłumi go słabiej
const AIR_FAR: float = 4200.0        ## [Hz] tyle zostaje z góry pasma na końcu zasięgu
const AIR_NEAR: float = 11000.0
const WALL_CUT: float = 750.0        ## [Hz] zza ściany
const WALL_GAIN: float = 0.5
const CAR_WALL: float = 0.55         ## szyba auta jako część ściany
const HEAD_SIDE: float = 0.45        ## promienie obok głowy, żeby słupek nie robił za ścianę

const START_DELAY: float = 0.10      ## tyle dźwięku zbieramy, zanim ruszy (wyrównuje nierówne paczki)
const MAX_DELAY: float = 0.34        ## więcej zaległości wyrzucamy
const KEEP_DELAY: float = 0.14
const WAIT: float = 0.25             ## krótka wypowiedź rusza po takim czekaniu [s]
const LOST_MAX: int = 3              ## tyle zgubionych paczek z rzędu zaklejamy

var peer_id: int = 0                 ## 0 = własny głos w teście mikrofonu
var volume: float = 1.0              ## głośność tego gracza z ustawień, 0..2
var level: float = 0.0               ## 0..1, do ikon i kiwania głową
var gain: float = 1.0                ## ile z głosu zostało po drodze (0 = poza zasięgiem)
var wall: float = 0.0                ## 0 = widać go, 1 = za ścianą

var _flat: AudioStreamPlayer
var _space: AudioStreamPlayer3D
var _out: Node                       ## który z nich teraz gra
var _sink: AudioStreamGeneratorPlayback
var _room: int = 0                   ## pojemność bufora, gdy jest pusty
var _bus: StringName
var _filter := AudioEffectLowPassFilter.new()
var mega: bool = false               ## mówi przez megafon
var _cut: float = AIR_NEAR
var _wall_now: float = 0.0

var _queue: Array[PackedByteArray] = []
var _queued: int = 0                 ## próbek w _queue
var _going: bool = false
var _since: float = 0.0              ## od ostatniej paczki
var _number: int = -1
var _tail := PackedVector2Array()    ## ostatnio zagrany kawałek, do zaklejania dziur
var _tick: int = 0


static func make(peer: int) -> VoiceSpeaker:
	var s := VoiceSpeaker.new()
	s.peer_id = peer
	s.name = "Speaker%d" % peer
	return s


func _ready() -> void:
	_bus = StringName("Talk%d" % peer_id)
	AudioServer.add_bus()
	var bus: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, _bus)
	AudioServer.set_bus_send(bus, Settings.TALK_GROUP)
	for e: AudioEffect in _horn():
		AudioServer.add_bus_effect(bus, e)
	_filter.cutoff_hz = _cut
	AudioServer.add_bus_effect(bus, _filter)
	_switch(false)
	_flat = AudioStreamPlayer.new()
	_space = AudioStreamPlayer3D.new()
	# Głośność z odległości liczymy sami, silnik ustawia tylko stronę, z której słychać.
	_space.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_space.attenuation_filter_cutoff_hz = 20500.0
	_space.area_mask = 0
	_space.max_db = 6.0
	for p: Node in [_flat, _space]:
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = VoiceMic.RATE
		stream.buffer_length = 0.5
		p.set("stream", stream)
		p.set("bus", _bus)
		add_child(p)
	_use(_flat)


func _exit_tree() -> void:
	var bus: int = AudioServer.get_bus_index(_bus)
	if bus > 0:
		AudioServer.remove_bus(bus)


## Tuba megafonu: wąskie pasmo, przester i odbicia od blachy (kilka milisekund, stąd metaliczny pogłos).
static func _horn() -> Array[AudioEffect]:
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = MEGA_LOW
	low.db = AudioEffectFilter.FILTER_12DB
	var drive := AudioEffectDistortion.new()
	drive.mode = AudioEffectDistortion.MODE_ATAN
	drive.pre_gain = 12.0
	drive.drive = 0.75
	drive.keep_hf_hz = 20000.0
	drive.post_gain = 6.0
	var tin := AudioEffectDelay.new()
	tin.dry = 0.8
	tin.tap1_delay_ms = 4.0
	tin.tap1_level_db = -5.0
	tin.tap1_pan = 0.0
	tin.tap2_delay_ms = 9.0
	tin.tap2_level_db = -8.0
	tin.tap2_pan = 0.0
	return [low, drive, tin]


func _switch(on: bool) -> void:
	mega = on
	var bus: int = AudioServer.get_bus_index(_bus)
	for i in AudioServer.get_bus_effect_count(bus) - 1:       # ostatni to filtr odległości, ten działa zawsze
		AudioServer.set_bus_effect_enabled(bus, i, on)


func _use(out: Node) -> void:
	if _out != null:
		_out.call("stop")
	_out = out
	_out.call("play")
	_sink = _out.call("get_stream_playback")
	_room = _sink.get_frames_available()
	_going = false


## Paczka od tego gracza (już sprawdzona: VoiceCodec.valid).
func hear(packet: PackedByteArray) -> void:
	var number: int = VoiceCodec.number(packet)
	var lost: int = 0
	if _number >= 0 and _since < 1.0:
		var ahead: int = wrapi(number - _number, -32768, 32768)
		if ahead <= 0 and ahead > -100:
			return                                      # spóźniona albo druga taka sama
		if not VoiceCodec.flags(packet) & VoiceCodec.START:
			lost = ahead - 1
	_number = number
	_since = 0.0
	if lost > 0 and lost <= LOST_MAX:
		_queue.append(PackedByteArray())                # pusta = tu była dziura
	_queue.append(packet)
	_queued += VoiceCodec.length(packet)


func _process(delta: float) -> void:
	_since += delta
	level = maxf(level - delta * 4.0, 0.0)
	_place(delta)
	_play()


func is_talking() -> bool:
	return level > 0.02


# --- Składanie dźwięku ----------------------------------------------------------------

func _play() -> void:
	var waiting: int = maxi(_room - _sink.get_frames_available(), 0)
	if _going and waiting == 0 and _queue.is_empty():
		_going = false                                  # skończył mówić albo paczki nie zdążyły
	if _queue.is_empty():
		return
	if not _going:
		var done: bool = VoiceCodec.flags(_queue[-1]) & VoiceCodec.END != 0
		if _queued < START_DELAY * VoiceMic.RATE and _since < WAIT and not done:
			return
		_going = true
	if waiting + _queued > MAX_DELAY * VoiceMic.RATE:   # po przycięciu gry: nadrabiamy, a nie mówimy z opóźnieniem do końca zdania
		while _queue.size() > 1 and waiting + _queued > KEEP_DELAY * VoiceMic.RATE:
			var old: PackedByteArray = _queue.pop_front()
			_queued -= VoiceCodec.length(old) if not old.is_empty() else 0
	while not _queue.is_empty():
		var packet: PackedByteArray = _queue[0]
		var frames: PackedVector2Array = _patch() if packet.is_empty() else VoiceCodec.unpack(packet)
		if not _sink.can_push_buffer(frames.size()):
			return
		_queue.pop_front()
		_sink.push_buffer(frames)
		if packet.is_empty():
			continue
		_queued -= frames.size()
		_tail = frames
		level = maxf(level, _loudness(frames))


## Dziura po zgubionej paczce: ostatni kawałek od tyłu, coraz ciszej - zaczyna się dokładnie tam, gdzie urwał się głos, więc nie trzaska.
func _patch() -> PackedVector2Array:
	var out: PackedVector2Array = _tail.duplicate()
	out.reverse()
	var n: int = out.size()
	for i in n:
		out[i] *= 1.0 - float(i) / n
	return out


static func _loudness(frames: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i in range(0, frames.size(), 8):
		sum += frames[i].x * frames[i].x
	return clampf(sqrt(sum * 8.0 / maxi(frames.size(), 1)) * 5.0, 0.0, 1.0)


# --- Skąd i jak głośno ----------------------------------------------------------------

static func reach(horn: bool) -> float:
	return MEGA_RANGE if horn else RANGE


static func fade(distance: float, horn: bool = false) -> float:
	var end: float = reach(horn)
	var near: float = MEGA_NEAR if horn else NEAR
	if distance >= end:
		return 0.0
	var far: float = maxf(distance - near, 0.0) / (end - near)
	return pow(near / maxf(distance, near), 0.7) * (1.0 - far * far) * (MEGA_GAIN if horn else 1.0)


func _place(delta: float) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var him: Player = Net.get_player(peer_id) if peer_id != 0 else null
	var flat: bool = peer_id == 0 or Voice.gathered(peer_id)
	if flat != (_out == _flat):
		_use(_flat if flat else _space)
	var horn: bool = Voice.megaphone(me if peer_id == 0 else him) and not Net.input_locked
	if horn != mega:
		_switch(horn)
	var want: float = 1.0
	var cut: float = MEGA_HIGH if horn else AIR_NEAR
	if flat:
		wall = 0.0
	else:
		var ear: Vector3 = mouth(me)
		var from: Vector3 = mouth(him)
		var distance: float = 0.0
		if same_car(me, him):
			wall = 0.0
			from = ear
		else:
			distance = ear.distance_to(from)
		_space.global_position = from if distance > 0.4 else ear - me.camera.global_basis.z * 0.4   # w tym samym aucie: prosto przed nosem
		want = fade(distance, horn)
		if not horn:
			cut = lerpf(AIR_NEAR, AIR_FAR, clampf(distance / RANGE, 0.0, 1.0))
	var t: float = 1.0 - exp(-9.0 * delta)
	_wall_now = lerpf(_wall_now, wall, t)
	want *= lerpf(1.0, MEGA_WALL if horn else WALL_GAIN, _wall_now)
	gain = lerpf(gain, want, t) if absf(want - gain) > 0.001 else want
	_cut = exp(lerpf(log(cut), log(WALL_CUT), _wall_now))
	_filter.cutoff_hz = _cut
	_out.set("volume_db", linear_to_db(maxf(gain * volume, 0.00001)))


## Ściany między nami: kilka razy na sekundę trzy promienie po świecie (zamknięte drzwi też do niego należą).
func _physics_process(_delta: float) -> void:
	_tick += 1
	if _out != _space or _tick % 6 != 0:
		return
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var him: Player = Net.get_player(peer_id)
	if me == null or him == null or same_car(me, him):
		return
	var ear: Vector3 = mouth(me)
	var from: Vector3 = mouth(him)
	if ear.distance_to(from) > reach(mega) or ear.distance_to(from) < 0.3:
		return
	var world: PhysicsDirectSpaceState3D = me.get_world_3d().direct_space_state
	var side: Vector3 = (from - ear).cross(Vector3.UP).normalized() * HEAD_SIDE
	var skip: Array[RID] = []
	var glass: float = 0.0
	for p: Player in [me, him]:
		var car: Van = car_of(p)
		if car != null:
			skip.append(car.get_rid())
			if behind_glass(p):
				glass = CAR_WALL
	var blocked: int = 0
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		var ray := PhysicsRayQueryParameters3D.create(ear, from + off, 1, skip)
		if not world.intersect_ray(ray).is_empty():
			blocked += 1
	wall = maxf(blocked / 3.0, glass)


## Usta postaci; leżącej - tam, gdzie głowa ragdolla.
static func mouth(p: Player) -> Vector3:
	var rag: Ragdoll = p.get_ragdoll()
	if rag != null and rag.is_simulating():
		var body: RigidBody3D = rag.body("head")
		if body != null:
			return body.global_position
	return p.head.global_position


## Auto, w którym siedzi gracz. Z listy miejsc, bo u kopii cudzej postaci `vehicle` jest pusty.
static func car_of(p: Player) -> Van:
	for node: Node in p.get_tree().get_nodes_in_group("vehicles"):
		var car := node as Van
		if car != null and car.seat_of(p.get_multiplayer_authority()) >= 0:
			return car
	return null


## Siedzi w zamkniętym aucie (i nie wychyla się z okna).
static func behind_glass(p: Player) -> bool:
	var car: Van = car_of(p)
	return car != null and car.hides_occupants() and not (car.crew != null and car.crew.leaning(car.seat_of(p.get_multiplayer_authority())))


static func same_car(a: Player, b: Player) -> bool:
	var car: Van = car_of(a)
	return car != null and car == car_of(b)
