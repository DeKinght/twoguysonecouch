class_name BandGame
extends MiniGame
## Zespół w sypialni: gitara (miejsce 0) i perkusja z wiader (miejsce 1). Można brzdąkać, co się chce, albo zagrać jedną
## z naszych piosenek (assets/audio/minigry/piosenki.json, tools/audio/minigame_music.py) na czterech klawiszach.
##
## Piosenka gra u każdego osobno (podkład + dwa instrumenty w AudioStreamSynchronized). Każde trafienie i pudło gracz
## rozsyła wszystkim: od tego rusza się postać, liczą się punkty, a po pudle instrument milknie do następnej trafionej nuty.
## Instrument bez grajka gra sam. Wynik i rekord liczy host.

const GUITAR: int = 0
const DRUMS: int = 1
const PARTS: Array[String] = ["gitara", "perkusja"]
const CHORDS: Array[String] = ["C", "Dm", "Em", "F", "G", "Am", "E"]
const CHORD_KEYS: Array[Key] = [KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J]
const DRUM_KIT: Array[String] = ["stopa", "werbel", "tom_a", "tom_b", "hihat", "blacha"]
const DRUM_NAMES: Array[String] = ["kick", "snare", "tom", "floor tom", "hi-hat", "cymbal"]
## W piosence: tor -> bęben.
const LANE_DRUM: Array[int] = [0, 1, 2, 5]
## Gdzie się uderza (układ zestawu, tools/furniture/minigry.py bebny); stopa to beczka.
const HITS: Array[Vector3] = [Vector3(0, 0.27, -0.03), Vector3(-0.33, 0.455, -0.10), Vector3(0.0, 0.62, 0.08), Vector3(0.33, 0.43, -0.10), Vector3(-0.55, 0.82, 0.04), Vector3(0.55, 0.86, 0.04)]
const LIDS: Array[Vector3] = [Vector3(-0.55, 0.80, 0.04), Vector3(0.55, 0.84, 0.04)]
const KIT := Vector3(0.05, 0, -0.65)           ## zestaw stoi przodem (+Z) do pokoju, bębniarz za nim
const STAND := Vector3(-2.12, 0, 2.36)         ## stojak z gitarą
const STAND_TURN: float = 2.4
const SPOTS: Array[Vector3] = [Vector3(0.35, 0, 0.3), Vector3(0.05, 0, -1.21)]
## Gitara leży na brzuchu (układ postaci): środek pudła, kierunek gryfu i strun. W rękach jest ciut mniejsza niż na stojaku.
const HELD := Vector3(0.11, 0.57, -0.272)
const NECK := Vector3(-0.88, 0.40, -0.08)
const STRINGS := Vector3(0.05, 0.22, -1.0)
const HELD_SIZE: float = 0.88

const OK_TIME: float = 0.135                   ## [s] tyle wolno się spóźnić albo pospieszyć
const TOP_TIME: float = 0.055                  ## a tyle na „SUPER”
enum { MISS, GOOD, TOP, WRONG }

var songs: Array = []
var pick: int = 0                              ## wybrana piosenka
var song: int = -1                             ## która gra (-1 = żadna)
var clock: float = 0.0
var tally: Array = [[0.0, 0.0, 0, true], [0.0, 0.0, 0, true]]   ## miejsce -> [punkty, nut za nami, seria, gra od początku]
var use_audio_clock: bool = true               ## testy z --fixed-fps liczą czas same
var last_result: String = ""

var _band: AudioStreamPlayer3D
var _mix: AudioStreamSynchronized
var _late: float = 0.0
var _notes: Array:   ## moja partia [[czas, tor, stan]] (stan: -1 = przed nami)
	set(v): own_set(&"_notes", v)
	get: return own_get(&"_notes", [])
var _next: int:
	set(v): own_set(&"_next", v)
	get: return own_get(&"_next", 0)
var _hit_t: Array[float] = [9.0, 9.0]          ## od ostatniego uderzenia (ruch ręki)
var _hit_n: Array[int] = [0, 0]
var _hand_of: int = 1                          ## która ręka bębniarza bije
var _drum_t: Array[float] = [9.0, 9.0, 9.0, 9.0, 9.0, 9.0]
var _lids: Array[Node3D] = []
var _rest_guitar: Node3D
var _spoons: Array[Node3D] = []
var _ring: AudioStreamPlayer3D
var _yaw: Array[float] = [0.0, 0.0]
var _pitch: float:
	set(v): own_set(&"_pitch", v)
	get: return own_get(&"_pitch", 0.16)
var _guitar := _held(Vector3.ZERO)             ## gdzie jest gitara grajka (układ postaci)
var _fret: float = 0.44
var _hud: Stage:
	set(v): own_set(&"_hud", v)
	get: return own_get(&"_hud", null)
var _keys: Dictionary:   ## wciśnięte klawisze (HUD)
	set(v): own_set(&"_keys", v)
	get: return own_get(&"_keys", {})
var _judge_t: float:
	set(v): own_set(&"_judge_t", v)
	get: return own_get(&"_judge_t", 9.0)
var _judge: int:
	set(v): own_set(&"_judge", v)
	get: return own_get(&"_judge", -1)


func _init() -> void:
	super(2)


func _ready() -> void:
	super()
	songs = (load("res://assets/audio/minigry/piosenki.json") as JSON).data
	var stand: Node3D = model("stojak_gitary")
	stand.position = STAND
	stand.rotation.y = STAND_TURN
	_rest_guitar = model("gitara")
	_rest_guitar.transform = stand.transform * Transform3D(Basis(Vector3.RIGHT, -0.217), Vector3(0, 0.38, 0))
	model("bebny").position = KIT
	for at: Vector3 in LIDS:
		var lid: Node3D = model("pokrywka")
		lid.position = KIT + at
		_lids.append(lid)
	MiniSeat.make(self, STAND + Vector3(0, 0.45, 0), Vector3(0.5, 0.95, 0.5), GUITAR)
	MiniSeat.make(self, KIT + Vector3(0, 0.42, 0), Vector3(1.3, 0.84, 0.5), DRUMS)
	for box: Array in [[STAND + Vector3(0, 0.3, 0), Vector3(0.3, 0.6, 0.3)], [KIT + Vector3(0, 0.25, -0.02), Vector3(0.96, 0.5, 0.36)]]:
		var body := StaticBody3D.new()
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box[1]
		cs.shape = shape
		body.add_child(cs)
		body.position = box[0]
		add_child(body)


func seat_text(seat: int) -> String:
	if seats[seat] != 0:
		return "%s is playing here" % who(seat)
	return "Play the guitar" if seat == GUITAR else "Sit down at the buckets"


func spot(seat: int) -> Transform3D:
	var look := Vector3(-1.0, 0, 0.32) if seat == GUITAR else Vector3(0, 0, 1)
	return Transform3D(Basis.looking_at(look, Vector3.UP), SPOTS[seat])


func view(seat: int) -> Transform3D:
	var f: Vector3 = -spot(seat).basis.z
	return orbit(SPOTS[seat] + Vector3(0, 0.82, 0), atan2(f.x, f.z) + (0.25 if seat == GUITAR else -0.62) + _yaw[seat], _pitch, 1.95)


func view_fov(_seat: int) -> float:
	return 58.0


func mouse(relative: Vector2, sens: float) -> void:
	_yaw[me] = wrapf(_yaw[me] - relative.x * sens, -PI, PI)
	_pitch = clampf(_pitch + relative.y * sens, -0.25, 1.1)


## Pad: piosenka na L2 L1 R1 R2 (jak leżą pod palcami), granie po swojemu dodatkowo na △ ○ i R3.
func pad_key(button: String) -> String:
	match button:
		"L2":
			return "A"
		"L1":
			return "S"
		"R1":
			return "D"
		"R2":
			return "F"
		Pad.CIRCLE:
			return "Bksp" if song >= 0 else "H"
		Pad.TRIANGLE:
			return "G"
		"R3":
			return "J"
		Pad.CROSS:
			return "Space"
		Pad.LEFT:
			return "←"
		Pad.RIGHT:
			return "→"
	return ""


func hint() -> String:
	if Couch.pad().active and song < 0:
		return "[A] [S] [D] [F] [G] [H]: play   [←] [→]: song   [Space]: play!   [E]: finish"
	if song >= 0:
		return "[A] [S] [D] [F]: play when the note hits the line   [Bksp]: stop   [E]: finish"
	if me == GUITAR:
		return "[A]–[J]: chords   [1]–[8]: melody   [←] [→]: song   [Space]: play!   [E]: put down the guitar"
	return "[A]–[H]: hit the buckets   [←] [→]: song   [Space]: play!   [E]: finish"


func make_hud() -> Control:
	_hud = Stage.new(self)
	return _hud


func state() -> Array:
	return [song, clock, pick]


func set_state(s: Array) -> void:
	pick = s[2]
	if int(s[0]) >= 0:
		_start(s[0], s[1])


# --- Wejście i wyjście --------------------------------------------------------------------------------------------

func joined(seat: int, p: Player) -> void:
	if seat == GUITAR:
		_rest_guitar.visible = false
		prop(seat, "gitara").add_child(_strap())
	else:
		for i in 2:
			prop(seat, "lyzka")
	tally[seat] = [0.0, 0.0, 0, song < 0]
	if p.is_local:
		_yaw[seat] = 0.0
		if song >= 0:
			_deal(clock + 1.2)
	_stem(seat, true)


func left(seat: int) -> void:
	if seat == GUITAR:
		_rest_guitar.visible = true
	_stem(seat, true)
	Couch.each(func() -> void:
		if me < 0 and cam != null:
			cam.h_offset = 0.0)
	if not playing():
		_stop()


# --- Piosenka -----------------------------------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_song(id: int) -> void:
	if multiplayer.is_server():
		_server_song(sender_seat(), id)


func _server_song(seat: int, id: int) -> void:
	if seat >= 0 and id < songs.size() and (song < 0 or id < 0):
		tell(&"_rpc_song", [id])


@rpc("authority", "call_local", "reliable")
func _rpc_song(id: int) -> void:
	if id < 0:
		_stop()
		return
	for i in 2:
		tally[i] = [0.0, 0.0, 0, true]
	_start(id, 0.0)
	each_me(_deal.bind(0.0))


func _start(id: int, from: float) -> void:
	_stop()
	song = id
	pick = id
	clock = from
	last_result = ""
	_mix = AudioStreamSynchronized.new()
	_mix.stream_count = 3
	for i in 3:
		_mix.set_sync_stream(i, load(SOUNDS % ("%s_%s" % [songs[id]["id"], (["podklad"] + PARTS)[i]])))
	_band = AudioStreamPlayer3D.new()
	_band.stream = _mix
	_band.bus = &"Effects"
	_band.unit_size = 7.0
	_band.max_distance = 40.0
	_band.position = Vector3(0, 1.0, 0)
	add_child(_band)
	_band.play(from)
	_late = AudioServer.get_output_latency()
	set_process(true)


func _stop() -> void:
	song = -1
	_notes = []
	if _band != null:
		_band.queue_free()
		_band = null
		_mix = null


func _stem(seat: int, on: bool) -> void:
	if _mix != null:
		_mix.set_sync_stream_volume(seat + 1, 0.0 if on else -60.0)


## Moja partia; nuty sprzed `from` już przepadły i się nie liczą.
func _deal(from: float) -> void:
	_notes = []
	_next = 0
	for n: Array in songs[song][PARTS[me]]:
		if float(n[0]) >= from:
			_notes.append([float(n[0]), int(n[1]), -1])


func _finish() -> void:
	if not multiplayer.is_server():
		return
	var pct: Array[int] = [-1, -1]
	var sum: float = 0.0
	var names: PackedStringArray = []
	var fair: bool = true
	for i in 2:
		if seats[i] != 0:
			pct[i] = roundi(100.0 * tally[i][0] / maxf(tally[i][1], 1.0))
			sum += pct[i]
			names.append(who(i))
			fair = fair and tally[i][3]
	var all: int = roundi(sum / maxf(names.size(), 1.0))
	var best: bool = fair and not names.is_empty() and Company.server_record("zespol_" + String(songs[song]["id"]), " and ".join(names), all)
	tell(&"_rpc_end", [song, pct, all, best])


const VERDICTS: Array = [
	[95, "The neighbor's knocking on the wall. In admiration!"], [85, "You could play my brother-in-law's wedding. For money!"], [70, "Not bad, not bad. The windows held."],
	[50, "The dog across the street's howling along."], [30, "Somebody called the super."], [0, "Stick to carrying couches."]]


@rpc("authority", "call_local", "reliable")
func _rpc_end(id: int, pct: Array, all: int, best: bool) -> void:
	_stop()
	last_result = "%d%%" % all
	var text: String = ""
	for v: Array in VERDICTS:
		if all >= int(v[0]):
			text = v[1]
			break
	sound("brawa" if all >= 50 else "wtopa", Vector3(0, 1, 0), -3.0)
	if best:
		cheer(Vector3(0, 1.6, 0.4))
	if me >= 0:
		say("\"%s\": %d%%%s. %s" % [songs[id]["title"], all, " (You: %d%%)" % pct[me] if pct.min() >= 0 else "", ("NEW RECORD! " if best else "") + text],
				"CartoonGreen" if all >= 70 else ("CartoonYellow" if all >= 40 else "CartoonRed"))


# --- Granie -------------------------------------------------------------------------------------------------------

func key(event: InputEvent) -> bool:
	var e := event as InputEventKey
	if e == null or e.echo:
		return e != null and e.physical_keycode != KEY_E and e.physical_keycode != KEY_ESCAPE
	var k: Key = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	_keys[k] = e.pressed
	if k == KEY_ESCAPE or not e.pressed:
		return false
	if song >= 0:
		if k == KEY_BACKSPACE:
			_ask_song(-1)
		var lane: int = CHORD_KEYS.find(k)
		if lane >= 0 and lane < 4:
			_strike(lane)
		return true
	match k:
		KEY_SPACE:
			_ask_song(pick)
		KEY_LEFT:
			_choose(-1)
		KEY_RIGHT:
			_choose(1)
		_:
			var n: int = CHORD_KEYS.find(k)
			if me == GUITAR and n >= 0:
				_send(&"_rpc_note", [n])
			elif me == DRUMS and n >= 0 and n < DRUM_KIT.size():
				_send(&"_rpc_note", [n])
			elif me == GUITAR and k >= KEY_1 and k <= KEY_8:
				_send(&"_rpc_note", [100 + k - KEY_1])
	return true


func _ask_song(id: int) -> void:
	if multiplayer.is_server():
		_server_song(me, id)
	else:
		_rpc_ask_song.rpc_id(1, id)


func _choose(by: int) -> void:
	pick = posmod(pick + by, songs.size())
	GearFx.sound(get_tree(), SOUNDS % "tyk", to_global(Vector3(0, 1, 0)), -10.0)


func _send(method: StringName, args: Array) -> void:
	tell(method, args)


## Granie po swojemu: akord 0-6 albo dźwięk 100-107 na gitarze, bęben 0-5 na wiadrach.
@rpc("any_peer", "call_local", "reliable")
func _rpc_note(n: int) -> void:
	var seat: int = sender_seat()
	if seat == GUITAR and (n >= 0 and n < 7 or n >= 100 and n < 108):
		_pluck("akord_%d" % (n + 1) if n < 100 else "nuta_%d" % (n - 99), n < 100)
		_gesture(GUITAR, n)
	elif seat == DRUMS and n >= 0 and n < DRUM_KIT.size():
		sound(DRUM_KIT[n], KIT + HITS[n], -3.0, randf_range(0.98, 1.02))
		_gesture(DRUMS, n)


## Nowy akord ucisza poprzedni, tak jak na prawdziwych strunach.
func _pluck(id: String, chord: bool) -> void:
	if chord and is_instance_valid(_ring):
		var old: AudioStreamPlayer3D = _ring
		var tw := old.create_tween()
		tw.tween_property(old, "volume_db", -50.0, 0.12)
		tw.tween_callback(old.queue_free)
	var p := AudioStreamPlayer3D.new()
	p.stream = load(SOUNDS % id)
	p.bus = &"Effects"
	p.unit_size = 5.0
	p.max_distance = 28.0
	p.volume_db = -3.0 if chord else -1.0
	p.position = SPOTS[GUITAR] + Vector3(0, 0.7, 0)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
	if chord:
		_ring = p


func _gesture(seat: int, n: int) -> void:
	_hit_t[seat] = 0.0
	_hit_n[seat] = n
	if seat == DRUMS:
		_drum_t[n] = 0.0
		_hand_of = 1 if HITS[n].x < -0.1 else (0 if HITS[n].x > 0.1 else 1 - _hand_of)


## Klawisz w piosence: najbliższa nuta na tym torze.
func _strike(lane: int) -> void:
	for i in range(_next, _notes.size()):
		var n: Array = _notes[i]
		var off: float = float(n[0]) - clock
		if off > OK_TIME:
			break
		if n[2] == -1 and n[1] == lane and absf(off) <= OK_TIME:
			n[2] = TOP if absf(off) <= TOP_TIME else GOOD
			_send(&"_rpc_judge", [n[2], lane])
			return
	_send(&"_rpc_judge", [WRONG, lane])


## Trafienie albo pudło grajka, u wszystkich.
@rpc("any_peer", "call_local", "reliable")
func _rpc_judge(kind: int, lane: int) -> void:
	var seat: int = sender_seat()
	if seat < 0 or song < 0 or lane < 0 or lane > 3:
		return
	var t: Array = tally[seat]
	match kind:
		TOP, GOOD:
			t[0] += 1.0 if kind == TOP else 0.7
			t[1] += 1.0
			t[2] += 1
			_stem(seat, true)
			_gesture(seat, lane if seat == GUITAR else LANE_DRUM[lane])
		MISS:
			t[1] += 1.0
			t[2] = 0
			_stem(seat, false)
		WRONG:
			t[1] += 0.3
			t[2] = 0
			_gesture(seat, lane if seat == GUITAR else LANE_DRUM[lane])
			sound("falsz_%d" % randi_range(1, 3), SPOTS[seat] + Vector3(0, 0.7, 0), -8.0)
	if local(seat):
		Couch.as_peer(seats[seat], func() -> void:
			_judge = kind
			_judge_t = 0.0
			if _hud != null and is_instance_valid(_hud) and t[2] in [25, 50, 100, 150]:
				_hud.pop("%d IN A ROW!" % t[2]))


func my_frame(delta: float) -> void:
	_judge_t += delta
	if cam != null:
		cam.h_offset = lerpf(cam.h_offset, 0.52 if song >= 0 else 0.0, 1.0 - exp(-5.0 * delta))


func frame(delta: float) -> void:
	for i in 2:
		_hit_t[i] += delta
	for i in 6:
		_drum_t[i] += delta
	if song >= 0:
		clock += delta
		if use_audio_clock and _band != null and _band.playing:
			var real: float = _band.get_playback_position() + AudioServer.get_time_since_last_mix() - _late
			var off: float = real - clock
			clock = real if absf(off) > 0.2 else clock + off * minf(delta * 5.0, 1.0)
		while _next < _notes.size() and float(_notes[_next][0]) < clock - OK_TIME:
			if _notes[_next][2] == -1:
				_notes[_next][2] = MISS
				_send(&"_rpc_judge", [MISS, _notes[_next][1]])
			_next += 1
		if clock >= float(songs[song]["length"]) - 0.3:
			var was: int = song
			_finish()
			if song == was and not multiplayer.is_server() and clock > float(songs[was]["length"]) + 3.0:
				_stop()
	for i in 2:   # pokrywki się bujają
		var t: float = _drum_t[4 + i]
		_lids[i].rotation = Vector3(sin(t * 16.0) * 0.32 * exp(-t * 3.0), 0, cos(t * 13.0) * 0.2 * exp(-t * 3.0))
	_props()


# --- Postać i rekwizyty -------------------------------------------------------------------------------------------

func _props() -> void:
	if hands[GUITAR] != null and hands[GUITAR].get_child_count() > 0:
		var fx: EmoteFx = hands[GUITAR]
		(fx.get_child(0) as Node3D).global_transform = fx.model.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * Player.MODEL_SCALE), Vector3.ZERO) * _guitar.scaled_local(Vector3.ONE * HELD_SIZE)
	if hands[DRUMS] != null and hands[DRUMS].get_child_count() > 1:
		var fx: EmoteFx = hands[DRUMS]
		for i in 2:
			var h: Dictionary = fx.hand_rest("L" if i == 0 else "R")
			var grip: Vector3 = fx.place(fx.attach(h["bone"], Transform3D(Basis.IDENTITY, h["knuckle"] + h["palm"] * 0.035))).origin
			var tip: Vector3 = fx.model.global_transform * _tip(i)
			(fx.get_child(i) as Node3D).global_transform = Transform3D(EmoteFx.basis_along(tip - grip), grip)


## Gitara w układzie postaci; buja się razem z klatką piersiową (sway = to samo, co dostaje m.chest).
static func _held(sway: Vector3) -> Transform3D:
	var y: Vector3 = NECK.normalized()
	var z: Vector3 = (STRINGS - y * y.dot(STRINGS)).normalized()
	var pivot := Vector3(0, 0.6, 0.04)
	var turn := Basis.from_euler(sway * (PI / 180.0))
	return Transform3D(turn, pivot - turn * pivot) * Transform3D(Basis(y.cross(z), y, z), HELD)


## Pasek gitary: od spodu pudła przez plecy i lewe ramię do nasady gryfu. Punkty w układzie postaci, siatka w układzie gitary.
const STRAP: Array[Vector3] = [Vector3(0.290, 0.500, -0.240), Vector3(0.285, 0.555, -0.080), Vector3(0.255, 0.620, 0.100), Vector3(0.160, 0.725, 0.248), Vector3(0.010, 0.815, 0.278),
		Vector3(-0.110, 0.872, 0.218), Vector3(-0.160, 0.893, 0.120), Vector3(-0.163, 0.873, 0.010), Vector3(-0.143, 0.795, -0.085), Vector3(-0.110, 0.700, -0.205)]


static func _strap() -> MeshInstance3D:
	var to_guitar: Transform3D = _held(Vector3.ZERO).scaled_local(Vector3.ONE * HELD_SIZE).affine_inverse()
	var curve := Curve3D.new()
	for i in STRAP.size():
		var side: Vector3 = (STRAP[mini(i + 1, STRAP.size() - 1)] - STRAP[maxi(i - 1, 0)]) / 6.0
		curve.add_point(STRAP[i], -side, side)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 48
	for i in n + 1:
		var at: Vector3 = curve.sample_baked(curve.get_baked_length() * i / n)
		var along: Vector3 = curve.sample_baked(curve.get_baked_length() * minf(i + 0.5, n) / n) - curve.sample_baked(curve.get_baked_length() * maxf(i - 0.5, 0.0) / n)
		var skin: Vector3 = Vector3(at.x, 0, at.z - 0.03).lerp(Vector3.UP * 0.2, smoothstep(0.86, 0.93, at.y)).normalized()
		var wide: Vector3 = along.cross(skin).normalized() * 0.021
		for k: Array in [[-1, 0.004], [1, 0.004], [1, -0.002], [-1, -0.002]]:
			st.set_normal((to_guitar.basis * (skin * signf(k[1]))).normalized())
			st.add_vertex(to_guitar * (at + wide * k[0] + skin * k[1]))
	for i in n:
		for k in 4:
			var a: int = i * 4 + k
			var b: int = i * 4 + (k + 1) % 4
			for v: int in [a, a + 4, b, b, a + 4, b + 4]:
				st.add_index(v)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("a8322a")
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	return mi


## Dokąd sięga koniec łyżki w ręce i (układ postaci): do bębna albo nad niego.
func _tip(i: int) -> Vector3:
	var n: int = _hit_n[DRUMS]
	var t: float = _hit_t[DRUMS]
	var idle: Vector3 = _in_body(HITS[3] if i == 0 else HITS[1]) + Vector3(0.0, 0.16, 0.0)
	if n == 0 or i != _hand_of or t > 0.6:
		return idle
	var goal: Vector3 = _in_body(HITS[n])
	return idle.lerp(goal + Vector3(0, 0.02 + 0.22 * smoothstep(0.03, 0.18, t), 0), 1.0 - smoothstep(0.35, 0.6, t))


## Punkt zestawu w układzie bębniarza (patrzy w stronę +Z gry).
func _in_body(p: Vector3) -> Vector3:
	return spot(DRUMS).affine_inverse() * (KIT + p) / Player.MODEL_SCALE


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	var beat: float = clock * float(songs[song]["bpm"]) / 60.0 if song >= 0 else t * 1.5
	var bob: float = absf(sin(beat * PI))
	var s: float = _hit_t[seat]
	var kick: float = exp(-s * 9.0)
	if seat == GUITAR:
		var sway := Vector3(-3.0 + 3.0 * bob, 7.0 + 4.0 * sin(beat * PI * 0.5), 0)
		_guitar = _held(sway)
		var g: Transform3D = _guitar.scaled_local(Vector3.ONE * HELD_SIZE)
		var down: Vector3 = _guitar.basis.x       # w poprzek strun, do ziemi
		var neck: Vector3 = _guitar.basis.y
		var out: Vector3 = _guitar.basis.z
		var n: int = _hit_n[GUITAR]
		var solo: bool = n >= 100
		# Lewa: gryf leży w dłoni, palce owijają go od spodu i dociskają struny.
		var fret: float = 0.44 - (0.026 * (n - 100) if solo else 0.02 * n)
		_fret = lerpf(_fret, fret, 0.25)
		var fingers: Vector3 = (out * 0.80 - down * 0.60).normalized()
		var palm: Vector3 = fingers.cross(neck).normalized()
		m.hand(0, g * Vector3(0, _fret, 0.012) - fingers * 0.075 - palm * 0.045, 1.0, 0.0, 0.0)
		m.aim_hand(0, fingers, 1.0, neck)
		m.curl(0, 0.78 - 0.22 * kick)
		# Prawa: przedramię na pudle, dłoń opada na struny i przez nie przejeżdża.
		var wide: float = 0.35 if solo else 1.0
		var sweep: float = lerpf(-1.0, 1.0, smoothstep(0.0, 0.09, s)) if s < 0.09 else lerpf(1.0, -1.0, smoothstep(0.12, 0.4, s))
		var strum: Vector3 = (down * (0.75 + 0.30 * sweep * wide) + neck * 0.75).normalized()
		m.hand(1, g * Vector3(-0.055 + 0.035 * sweep * wide, -0.035, 0.085) - strum * 0.085, 1.0, 0.0, 0.0)
		m.aim_hand(1, strum, 1.0, neck - down * 0.1)
		m.elbow_out(1, 0.8)
		m.curl(1, 0.5)
		m.chest(sway)
		m.head(Vector3(-6.0 + 7.0 * bob - 6.0 * kick, 16.0 * float(solo) - 6.0, 4.0 * sin(beat * PI * 0.5)))
		m.hips(Vector3(0.018 * sin(beat * PI * 0.5), -0.022 * bob, 0))
		m.foot(1, Vector3(0.03, 0.0, -0.04), 16.0 * bob, 12.0, 1.0)
		return
	for i in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var tip: Vector3 = _tip(i)
		var back := Vector3(side * 0.05, 0.13, 0.19)
		m.hand(i, tip + back, 1.0, 0.0, 0.0)
		m.curl(i, 0.85)
	m.hips(Vector3(0, -0.05 - 0.02 * bob, 0.02))
	m.chest(Vector3(-13.0 + 4.0 * bob, 4.0 * sin(beat * PI * 0.5), 0))
	m.head(Vector3(-8.0 * bob + 4.0, 8.0 * sin(beat * PI * 0.25), 5.0 * sin(beat * PI)))
	m.foot(1, Vector3(-0.04, 0.0, -0.16), 14.0 * (1.0 - exp(-_drum_t[0] * 14.0)), 0.0, 1.0)


# --- Ekran --------------------------------------------------------------------------------------------------------

class Stage extends MiniHud:
	const LANES: Array[Color] = [Color("5fd068"), Color("ff5b4d"), Color("ffd23f"), Color("4db5f0")]
	const KEYS: Array[String] = ["A", "S", "D", "F", "G", "H", "J"]
	const AHEAD: float = 1.7      ## [s] nuta wyłania się tyle przed uderzeniem
	const W: float = 118.0

	func paint() -> void:
		var g := game as BandGame
		if g.me < 0:
			return
		if g.song >= 0:
			_road(g)
		else:
			_free(g)

	func _free(g: BandGame) -> void:
		var s: Dictionary = g.songs[g.pick]
		var r := Rect2(size.x * 0.5 - 340, 40, 680, 132)
		box("karta", r)
		for side: int in [-1, 1]:
			var at := Vector2(r.get_center().x + side * 296.0, r.get_center().y)
			box("klawisz", Rect2(at - Vector2(28, 30), Vector2(56, 60)), GOLD)
			write("‹" if side < 0 else "›", at - Vector2(0, 6), 48, INK, 0, 900)
		write(s["title"], Vector2(r.get_center().x, r.position.y + 34), 33, INK, 0)
		stars(Vector2(r.get_center().x - 45, r.position.y + 70), int(s["hard"]), 4, 24)
		var best: String = MiniGame.record_text("zespol_" + String(s["id"]), "%")
		write("record: " + best if best != "" else "nobody's played this yet", Vector2(r.get_center().x, r.position.y + 104), 20, SOFT, 0, 700)
		if g.last_result != "":
			sticker(g.last_result, Vector2(r.end.x + 100, r.get_center().y), 52, GOLD, 4.0)
		var names: Array[String] = BandGame.CHORDS if g.me == BandGame.GUITAR else BandGame.DRUM_NAMES
		var y: float = size.y - 178
		var x0: float = size.x * 0.5 - (names.size() - 1) * 42.0
		if g.me == BandGame.GUITAR:
			x0 -= 372.0
			for i in 8:
				var at := Vector2(size.x * 0.5 + 28 + i * 80, y)
				cap(str(i + 1), at, 62, Color("8fd8ff"), g._keys.get(KEY_1 + i, false))
				sticker(["do", "re", "mi", "fa", "sol", "la", "si", "do"][i], at + Vector2(0, 54), 18)
		for i in names.size():
			var at := Vector2(x0 + i * (84.0 if g.me == BandGame.GUITAR else 104.0) - (0.0 if g.me == BandGame.GUITAR else 50.0), y)
			cap(KEYS[i], at, 66, LANES[i % 4], g._keys.get(BandGame.CHORD_KEYS[i], false))
			sticker(names[i], at + Vector2(0, 56), 19)

	## Droga nut: gryf z ciemnego drewna w jasnej oprawie, progi co ćwierćnutę, struny między torami.
	func _road(g: BandGame) -> void:
		var s: Dictionary = g.songs[g.song]
		var cx: float = size.x * 0.735
		var hit: float = size.y - 218.0
		var top: float = size.y * 0.06
		var at := func(lane: float, k: float) -> Vector2: return Vector2(cx + (lane - 2.0) * W * _near(k), top + (hit - top) * _near(k))
		var low: float = -0.12
		for q: Array in [[0.17, Color(0.10, 0.05, 0.03, 0.35), 5.0], [0.17, Color("e9d3a2"), 0.0], [0.07, Color("5a3a24"), 0.0]]:
			var edge: float = q[0]
			var drop := Vector2(q[2], q[2] * 1.6)
			draw_colored_polygon(PackedVector2Array([at.call(-edge, 1.0) + drop, at.call(4.0 + edge, 1.0) + drop, at.call(4.0 + edge, low) + drop, at.call(-edge, low) + drop]), q[1])
		for i in 4:                                        # deski: co drugi tor ciut jaśniejszy
			if i % 2 == 0:
				draw_colored_polygon(PackedVector2Array([at.call(float(i), 1.0), at.call(i + 1.0, 1.0), at.call(i + 1.0, low), at.call(float(i), low)]), Color(1.0, 0.85, 0.6, 0.06))
		var beat: float = 60.0 / float(s["bpm"])
		var b: float = ceilf((g.clock - 2.4) / beat) * beat + 2.4
		while b < g.clock + AHEAD:
			var k: float = (b - g.clock) / AHEAD
			draw_line(at.call(0.0, k) + Vector2(0, 2.0 * _near(k)), at.call(4.0, k) + Vector2(0, 2.0 * _near(k)), Color(0.1, 0.05, 0.02, 0.4), 4.0 * _near(k))
			draw_line(at.call(0.0, k), at.call(4.0, k), Color(0.86, 0.78, 0.62, 0.55), 3.0 * _near(k))
			b += beat
		for i in 5:
			draw_line(at.call(float(i), 1.0), at.call(float(i), low), Color(0.95, 0.88, 0.72, 0.45), 2.0, true)
		for i in range(g._notes.size() - 1, -1, -1):
			var n: Array = g._notes[i]
			var k: float = (float(n[0]) - g.clock) / AHEAD
			if k > 1.0 or k < low or n[2] in [BandGame.GOOD, BandGame.TOP]:
				continue
			var z: float = _near(k)
			var c: Vector2 = at.call(float(n[1]) + 0.5, k)
			var color: Color = LANES[n[1]].lerp(PAPER, 0.12) if n[2] == -1 else Color("a39684")
			color.a = clampf((1.0 - k) * 5.0, 0.0, 1.0)
			box("etykieta", Rect2(c - Vector2(W * 0.42, 21.0) * z, Vector2(W * 0.84, 42.0) * z), color)
		for i in 4:
			var c: Vector2 = at.call(float(i) + 0.5, 0.0)
			var down: bool = g._keys.get(BandGame.CHORD_KEYS[i], false)
			draw_line(c - Vector2(W * 0.45, 0), c + Vector2(W * 0.45, 0), PAPER if down else LANES[i], 9.0 if down else 5.0)
			cap(KEYS[i], c + Vector2(0, 58), 66, LANES[i], down)
		if g._judge_t < 0.45 and g._judge >= 0:
			sticker(["MISS", "GOOD", "GREAT!", "OFF-KEY"][g._judge], Vector2(cx, hit - 76 - g._judge_t * 40.0), 38, [RED, PAPER, GOLD, RED][g._judge], -2.0, 1.0, clampf(1.6 - g._judge_t * 3.4, 0.0, 1.0))
		# tytuł, postęp i wyniki grajków
		var r := Rect2(38, 46, 474, 150 + 54 * g.count())
		note(r, String(s["title"]))
		bar(Rect2(r.position + Vector2(28, 88), Vector2(r.size.x - 56, 9)), g.clock / float(s["length"]), GOLD)
		var y: float = r.position.y + 134
		for i in 2:
			if g.seats[i] == 0:
				continue
			var t: Array = g.tally[i]
			write(("You" if i == g.me else g.who(i)).left(12) + (", guitar" if i == 0 else ", buckets"), Vector2(r.position.x + 26, y), 24, INK, -1, 700)
			write("%d%%" % roundi(100.0 * t[0] / maxf(t[1], 1.0)) if t[1] > 0.0 else "–", Vector2(r.end.x - 26, y), 34, INK, 1)
			y += 54
		var run: int = g.tally[g.me][2]
		if run >= 5:
			sticker("%d in a row" % run, Vector2(at.call(4.17, 0.0).x + 84, hit - 20), 30, GOLD, 3.0)

	## Perspektywa drogi: 1 przy kresce, mniej w oddali.
	func _near(k: float) -> float:
		return 1.0 / (1.0 + 2.1 * k)
