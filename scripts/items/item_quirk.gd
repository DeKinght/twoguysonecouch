class_name ItemQuirk
extends Node3D
## Dziwactwo rzeczy ze zlecenia: skrzynia cieknie, tyka albo szczeka, mrożonka topnieje, trumna otwiera
## się od przechyłu, akwarium się wylewa, a z klatki ucieka lokator. Dziecko Grabbable.
##
## Dźwięki i plamy liczy każdy gracz u siebie z ruchu przedmiotu (pozycja i tak jest synchronizowana).
## Fizyką - podskakiwaniem - rusza tylko host.

const TICK: AudioStream = preload("res://assets/audio/items/tik.wav")
const ALARM: AudioStream = preload("res://assets/audio/items/budzik.wav")
const BARKS: Array[AudioStream] = [preload("res://assets/audio/ambient/dog_a.wav"), preload("res://assets/audio/ambient/dog_b.wav")]
const DRIP: AudioStream = preload("res://assets/audio/items/kap.wav")

const DRIP_STEP := 1.1       ## co ile metrów niesienia zostaje plama
const MAX_SPOTS := 24
const SPOT_LIFE := 50.0      ## [s], potem plama wysycha
const SLIME := Color(0.36, 0.80, 0.22, 0.85)

## Topnienie: poza chłodnią najpierw chwila spokoju, potem przez MELT_TIME znika MELT_MAX wartości.
## Mrożonki stojące obok siebie trzymają zimno - topnieją wolniej.
const THAW_GRACE := 45.0
const MELT_TIME := 420.0
const MELT_MAX := 0.55
const MELT_TICK := 5.0
const HUDDLE_DIST := 1.5
const HUDDLE_RATE := 0.45
const THAW_GROUP := "mrozonki"
## Trumna: wieko leży luzem. Od LID_LOOSE stopni przechyłu zaczyna się uchylać, przy LID_OPEN spada na
## zawiasach i kosztuje. Zamyka się samo, gdy postoi równo.
const CREAK: AudioStream = preload("res://assets/audio/items/wieko_skrzyp.wav")
const SLAM: AudioStream = preload("res://assets/audio/items/wieko_trzask.wav")
const LID_LOOSE := 13.0
const LID_OPEN := 27.0
const LID_REST := 2.5        ## [s] równo i spokojnie, zanim się zamknie
const LID_COST := 0.10
const LID_HINGE := Vector3(0.0, 0.354, -0.325)
## Akwarium: od SPILL_TILT stopni przechyłu woda ucieka tym szybciej, im bardziej się leje.
const SPLASH: AudioStream = preload("res://assets/audio/items/chlust.wav")
const SPILL_TILT := 16.0
const SPILL_TIME := 3.5      ## [s] do pustego przy przechyle o 45 stopni większym
const SPILL_COST := 0.5      ## tyle wartości ma sama woda (i nastrój rybek)
const FLOOR_LEVEL := {"akwarium_duze": Vector2(0.575, 0.955), "akwarium_kula": Vector2(0.075, 0.221)}
## Klatka: rygiel puszcza od uderzenia albo wywrotki. Uciekinier biega, aż ktoś go dotknie.
const LATCH: AudioStream = preload("res://assets/audio/items/rygiel.wav")
const VOICES := {"klatka_chomik": preload("res://assets/audio/items/pisk.wav"),
		"klatka_papuga": preload("res://assets/audio/items/skrzek.wav"), "terrarium_waz": preload("res://assets/audio/items/syk.wav")}
const SYNCED: Array[String] = ["spill", "cage"]
const CAGE_TILT := 58.0
const CAGE_JOLT := 2.6       ## [m/s] nagła zmiana prędkości
const CAGE_COST := 0.06
const CATCH_DIST := 0.85
const RUN_SPEED := {"klatka_chomik": 5.0, "klatka_papuga": 4.8, "terrarium_waz": 3.4}
const RUN_RANGE := 11.0      ## dalej od klatki się nie zapuszcza
const RUN_TIRED := 50.0      ## [s], potem siada i czeka
const RUN_HOME := 150.0      ## [s], potem wraca sam (gdyby siadł gdzieś, gdzie nikt nie wejdzie)
const WATER := Color(0.62, 0.84, 0.95, 0.55)

## Ładunek na wybojach (ItemCatalog.LIVELY): szarpnięcie od JOLT_MIN [m/s] gra na instrumencie albo otwiera szafę.
const JOLT_MIN := 0.45
const JOLT_BIG := 1.6
const NOTES := {"piano": preload("res://assets/audio/items/klawisz.wav"), "strings": preload("res://assets/audio/items/struna.wav"),
		"squeeze": preload("res://assets/audio/items/akordeon.wav"), "gong": preload("res://assets/audio/items/gong.wav")}
const SCALE: Array[int] = [-12, -9, -7, -5, -4, 0, 1, 3, 5, 6, 7, 10, 12]    ## półtony; trochę fałszu, bo nikt nie stroił
const CLOTHES_MAX := 7       ## tyle ubrań może wypaść z jednej szafy
const CLOTHES_COST := 0.012
const CLOTHES_LIFE := 40.0

static var _treats: Vector3 = Vector3.INF   ## słój smakołyków (TreatJar): tu się zbiegają...
static var _treats_until: float = 0.0       ## ...do tej chwili [s od startu gry]

var kind: String = ""        ## "leak", "tick", "bark" "thaw", "coffin", "spill", "cage" albo rodzaj z ItemCatalog.LIVELY

var _item: Grabbable
var _player: AudioStreamPlayer3D
var _last_pos: Vector3
var _before: Vector3
var _shake: float = 0.0      ## 0..1: jak bardzo ostatnio nią trzęsło
var _wait: float = 1.0
var _way: float = 0.0
var _warm: float = 0.0       ## [s] poza zimnem (z uwzględnieniem sąsiadów)
var _melted: float = 0.0     ## ułamek wartości, który już spłynął
var _check: float = 0.0
var _rate: float = 0.0       ## 0 = zimno, 1 = samotnie w cieple
var _lid: Node3D              ## zawias wieka (pusty, dopóki się nie poruszyło)
var _lid_open: bool = false
var _lid_angle: float = 0.0
var _parts: Dictionary = {}  ## rozłożony model: nazwa części -> Node3D
var _model: String = ""
var _home: Transform3D       ## ustawienie całego modelu w przedmiocie
var _was_loose: bool = false
var _shown_level: float = 0.0
var _run_pos: Vector3
var _run_dir: Vector3 = Vector3.FORWARD
var _run_time: float = 0.0
var _breath: float = 0.0     ## >0 biegnie, <0 łapie oddech
var _last_velocity: Vector3
var _calm: float = 0.0       ## [s] po złapaniu, zanim rygiel znów może puścić
var _spots: Array[Node3D] = []
var _vel: Vector3            ## prędkość z poprzedniej klatki (z ruchu, więc też u klientów)
var _jolt: float = 0.0       ## najmocniejsze szarpnięcie od ostatniego dźwięku
var _clothes: int = 0
var _voices: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_item = get_parent() as Grabbable
	if _item == null:
		set_physics_process(false)
		return
	_last_pos = _item.global_position
	_before = _last_pos
	_rng.seed = hash(String(_item.name))
	_player = AudioStreamPlayer3D.new()
	_player.unit_size = 2.5
	_player.max_distance = 16.0
	add_child(_player)
	if _item.model != null:
		_model = _item.model.resource_path.get_file().get_basename()
	if kind == "thaw":
		add_to_group(THAW_GROUP)
		_check = _rng.randf() * 0.5


func _physics_process(delta: float) -> void:
	var pos: Vector3 = _item.global_position
	var step: float = pos.distance_to(_last_pos)
	_last_pos = pos
	var now: Vector3 = _vel
	if step <= 3.0:
		now = (pos - _before) / maxf(delta, 0.0001)
	_before = pos
	var kick: float = (now - _vel).length()
	_vel = _vel.lerp(now, 0.6)
	if step > 3.0:
		_last_velocity = _item.linear_velocity
		return  # przestawiona (spawn, naprawa pozycji), nie niesiona
	var speed: float = step / maxf(delta, 0.0001)
	_shake = move_toward(_shake, clampf(speed / 4.0, 0.0, 1.0), delta * (0.9 if speed > 0.4 else 0.25))
	_wait -= delta
	match kind:
		"leak":
			_way += step
			if _way >= DRIP_STEP:
				_way = 0.0
				_drip()
		"thaw":
			_thaw(delta, step)
		"coffin":
			_coffin(delta, speed)
		"spill":
			if kick > JOLT_BIG and _wait <= 0.0 and multiplayer.is_server() and _item.odd_state.x < 0.9 and _item.is_in_cargo():
				_item.odd_state.x += 0.05   # wybój: chlusnęło przez brzeg
				_item.server_melt(0.05 * SPILL_COST)
				_wait = 0.5
				_sound(SPLASH, -4.0, _rng.randf_range(0.9, 1.15))
			_spill(delta)
		"piano", "strings", "squeeze", "gong":
			_play_along(kick)
		"clothes":
			_shed(kick)
		"cage":
			_cage(delta)
		"tick":
			if not (_player.playing and _player.stream == ALARM):
				_wait = minf(_wait, lerpf(1.0, 0.16, _shake))
			if _wait <= 0.0:
				var ringing: bool = _shake > 0.7
				_wait = 1.6 if ringing else lerpf(1.0, 0.16, _shake)
				_sound(ALARM if ringing else TICK, 0.0 if ringing else lerpf(-14.0, -5.0, _shake), 1.0)
		"bark":
			if _wait <= 0.0:
				_wait = _rng.randf_range(5.0, 11.0) * lerpf(1.0, 0.22, _shake)
				_sound(BARKS[_rng.randi() % BARKS.size()], lerpf(-12.0, -4.0, _shake), _rng.randf_range(1.05, 1.25))
				if multiplayer.is_server():
					_hop()


## Instrument na wyboju: lekko - jedna nuta, mocno - cały akord naraz.
func _play_along(kick: float) -> void:
	if kick < JOLT_MIN or _wait > 0.0:
		return
	var big: bool = kick > JOLT_BIG
	_wait = 1.6 if kind == "gong" else _rng.randf_range(0.1, 0.3)
	var notes: int = 1 if kind == "gong" else (4 if big else 1 + int(_rng.randf() < 0.35))
	for k in notes:
		var p: AudioStreamPlayer3D = _voice()
		p.stream = NOTES[kind]
		p.pitch_scale = 1.0 if kind == "gong" else pow(2.0, SCALE[_rng.randi() % SCALE.size()] / 12.0)
		p.volume_db = lerpf(-14.0, 0.0, clampf((kick - JOLT_MIN) / 2.0, 0.0, 1.0))
		p.play()


func _voice() -> AudioStreamPlayer3D:
	for v: AudioStreamPlayer3D in _voices:
		if not v.playing:
			return v
	if _voices.size() >= 5:
		return _voices[_rng.randi() % 5]
	var p := AudioStreamPlayer3D.new()
	p.unit_size = 5.0
	p.max_distance = 40.0
	add_child(p)
	_voices.append(p)
	return p


## Szafa i komoda: na mocnym wyboju drzwi odskakują i wylatuje jakiś ciuch.
func _shed(kick: float) -> void:
	if kick < JOLT_BIG * 0.8 or _wait > 0.0 or _clothes >= CLOTHES_MAX:
		return
	_wait = 0.35
	_clothes += 1
	_sound(LATCH, -6.0, 0.8)
	if multiplayer.is_server():
		_item.server_melt(CLOTHES_COST)
	for k in 1 + int(kick > JOLT_BIG * 1.5):
		var rag := FlyingRag.new()
		_item.get_parent().add_child(rag)
		rag.launch(_item.global_position + Vector3.UP * (_item.size.y * 0.3), _vel * 0.75 + Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(2.4, 4.0), _rng.randf_range(-1.6, 1.6)),
				_rng.randi(), CLOTHES_LIFE)


func _thaw(delta: float, step: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_rate = _warmth()
	if _rate <= 0.0:
		_warm = maxf(_warm - delta * 0.5, 0.0)
		return
	_warm += delta * _rate
	if _warm < THAW_GRACE:
		return
	_way += step
	if _way >= DRIP_STEP * 2.5:
		_way = 0.0
		_drip()
	if not multiplayer.is_server() or _melted >= MELT_MAX:
		return
	_wait -= delta * _rate - delta  # w _physics_process zeszła już pełna delta
	if _wait <= 0.0:
		_wait = MELT_TICK
		var part: float = minf(MELT_MAX * MELT_TICK / MELT_TIME, MELT_MAX - _melted)
		_melted += part
		_item.server_melt(part)


## 0 w chłodni i u klienta (ma zamrażarkę), 1 samotnie w cieple, mniej w kupie z innymi mrożonkami.
func _warmth() -> float:
	if ColdZone.is_cold(self, _item.global_position) or GearWorld.is_iced(get_tree(), _item.global_position):
		return 0.0
	var job := get_tree().get_first_node_in_group("job") as JobSession
	if job != null and job.is_delivered(_item):
		return 0.0
	for other: Node in get_tree().get_nodes_in_group(THAW_GROUP):
		if other != self and (other as Node3D).global_position.distance_to(global_position) < HUDDLE_DIST:
			return HUDDLE_RATE
	return 1.0


func _coffin(delta: float, speed: float) -> void:
	var tilt: float = rad_to_deg(_item.global_basis.y.normalized().angle_to(Vector3.UP))
	if not _lid_open:
		if tilt > LID_OPEN and not _taped():
			_lid_open = true
			_wait = LID_REST
			_sound(CREAK, -4.0, _rng.randf_range(0.9, 1.1))
			if multiplayer.is_server():
				_item.server_melt(LID_COST)
	elif tilt > LID_LOOSE or speed > 0.35:
		_wait = LID_REST
	elif _wait <= 0.0:
		_lid_open = false
		_sound(SLAM, -3.0, _rng.randf_range(0.92, 1.05))
	var goal: float = 108.0 if _lid_open else (0.0 if _taped() else clampf(inverse_lerp(LID_LOOSE, LID_OPEN, tilt), 0.0, 1.0) * 11.0)
	if goal <= 0.0 and _lid == null:
		return
	_lid_angle = move_toward(_lid_angle, goal, delta * (230.0 if goal > _lid_angle else 160.0))
	if _lid == null:
		_split_coffin()
	if _lid != null:
		_lid.rotation.x = -deg_to_rad(_lid_angle)


## Cały model zamienia się w pudło (z tym, co w środku) i osobne wieko na zawiasach z tyłu.
func _split_coffin() -> void:
	var whole := _item.get_node_or_null("Model") as Node3D
	var path: String = _item.model.resource_path if _item.model != null else ""
	if whole == null or path == "":
		return
	var box: Node3D = (load(path.replace(".glb", "_dol.glb")) as PackedScene).instantiate()
	var top: Node3D = (load(path.replace(".glb", "_wieko.glb")) as PackedScene).instantiate()
	var root := Node3D.new()
	root.name = "Trumna"
	root.transform = whole.transform
	_item.add_child(root)
	root.add_child(box)
	_lid = Node3D.new()
	_lid.position = LID_HINGE
	root.add_child(_lid)
	_lid.add_child(top)
	top.position = -LID_HINGE
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = _item._overlay
	whole.hide()


## Zaklejona taśmą: wieko i rygiel nie puszczą.
func _taped() -> bool:
	return _item.gear != null and _item.gear.shut


func _tilt() -> float:
	return rad_to_deg(_item.global_basis.y.normalized().angle_to(Vector3.UP))


## Rozkłada model na części z plików <model>_<część>.glb; pierwotny znika.
func _take_apart(names: Array[String]) -> void:
	var whole := _item.get_node_or_null("Model") as Node3D
	if whole == null or _model == "":
		return
	_home = whole.transform
	for part: String in names:
		var node: Node3D = (load(_item.model.resource_path.replace(".glb", "_%s.glb" % part)) as PackedScene).instantiate()
		_item.add_child(node)
		node.transform = _home
		_parts[part] = node
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = _item._overlay
	whole.hide()


func _spill(delta: float) -> void:
	var gone: float = _item.odd_state.x
	var over: float = _tilt() - SPILL_TILT
	if over > 0.0 and gone < 1.0:
		if multiplayer.is_server():
			var part: float = minf(delta * over / 45.0 / SPILL_TIME, 1.0 - gone)
			_item.odd_state.x = gone + part
			_melted += part * SPILL_COST
			if _melted >= 0.01:  # drobnymi łykami, żeby zaokrąglenia nie zjadły rachunku
				_item.server_melt(_melted)
				_melted = 0.0
		_way += delta
		if _way > 0.35:
			_way = 0.0
			_drip()
		if _wait <= 0.0:
			_wait = 0.9
			_sound(SPLASH, lerpf(-12.0, -3.0, clampf(over / 30.0, 0.0, 1.0)), _rng.randf_range(0.9, 1.15))
	if is_equal_approx(_shown_level, gone):
		return
	if _parts.is_empty():
		_take_apart(["dol", "woda", "rybki"])
		if _parts.is_empty():
			return
	_shown_level = gone
	var span: Vector2 = FLOOR_LEVEL.get(_model, Vector2(0.0, 0.3))
	var left: float = maxf(1.0 - gone, 0.0)
	var water := _parts["woda"] as Node3D  # skurcz od dna w górę
	water.visible = left > 0.04
	var squash := Transform3D(Basis.from_scale(Vector3(1.0, maxf(left, 0.04), 1.0)), Vector3(0.0, span.x * (1.0 - left), 0.0))
	water.transform = _home * squash
	var fish := _parts["rybki"] as Node3D  # rybki siadają razem z wodą, na końcu leżą obok siebie na dnie
	var low: float = clampf(1.0 - left, 0.0, 1.0)
	fish.transform = _home * Transform3D(Basis.from_scale(Vector3(1.0, lerpf(1.0, 0.45, low), 1.0)), Vector3(0.0, lerpf(0.0, span.x * 0.55 + 0.02, low), 0.0))


func _cage(delta: float) -> void:
	if multiplayer.is_server():
		_server_cage(delta)
	var loose: bool = _item.is_empty_cage()
	if loose != _was_loose:
		_was_loose = loose
		if _parts.is_empty():
			_take_apart(["pusta", "zwierz"])
			if _parts.is_empty():
				return
			(_parts["zwierz"] as Node3D).top_level = true
			(_parts["zwierz"] as Node3D).add_child(_shout())
		(_item.get_node("Model") as Node3D).visible = not loose
		(_parts["pusta"] as Node3D).visible = loose
		(_parts["zwierz"] as Node3D).visible = loose
		_sound(LATCH, -3.0, _rng.randf_range(0.95, 1.1) if loose else 0.8)
		if loose:
			(_parts["zwierz"] as Node3D).global_position = _runner_at()
		else:
			_player.position = Vector3.ZERO   # znowu piszczy z klatki, a nie stamtąd, gdzie go złapano
		_wait = 0.5
	if not loose:
		if _wait <= 0.0:
			_wait = _rng.randf_range(7.0, 15.0) * lerpf(1.0, 0.2, _shake)
			if not _item.sleeping:
				_sound(VOICES[_model], lerpf(-14.0, -5.0, _shake), _rng.randf_range(0.92, 1.1))
		return
	_show_runner(delta)


## Host: wszyscy uciekinierzy biegną do `at` i siedzą tam przez `time` sekund.
static func call_pets(at: Vector3, time: float) -> void:
	_treats = at
	_treats_until = Time.get_ticks_msec() / 1000.0 + time


func _runner_at() -> Vector3:
	return Vector3(_item.odd_state.y, _item.odd_state.z, _item.odd_state.w)


## Zwierzak u każdego gracza: dogania pozycję od hosta, podskakuje (papuga leci) i woła.
func _show_runner(delta: float) -> void:
	var pet := _parts["zwierz"] as Node3D
	var goal: Vector3 = _runner_at()
	var before: Vector3 = pet.global_position
	var flat := Vector2(goal.x - before.x, goal.z - before.z)
	var moving: bool = flat.length() > 0.02
	var t: float = Time.get_ticks_msec() / 1000.0
	var lift: float = 0.0
	if moving:
		lift = 0.9 + sin(t * 14.0) * 0.10 if _model == "klatka_papuga" else (absf(sin(t * 17.0)) * 0.10 if _model == "klatka_chomik" else 0.0)
	goal.y += lift
	pet.global_position = before.lerp(goal, 1.0 - exp(-14.0 * delta)) if before.distance_to(goal) < 4.0 else goal
	if moving:
		var yaw: float = atan2(flat.x, flat.y)
		if _model == "terrarium_waz":
			yaw += sin(t * 11.0) * 0.35
		pet.rotation = Vector3(0.0, lerp_angle(pet.rotation.y, yaw, 1.0 - exp(-12.0 * delta)), 0.0)
	_player.global_position = pet.global_position
	if _wait <= 0.0:
		_wait = _rng.randf_range(1.6, 3.4)
		_sound(VOICES[_model], -4.0, _rng.randf_range(0.92, 1.15))


func _shout() -> Label3D:
	var label := Label3D.new()
	label.text = "Catch!"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 56
	label.outline_size = 16
	label.pixel_size = 0.0028
	label.modulate = Color(1.0, 0.85, 0.35)
	label.position.y = 0.55
	return label


func _server_cage(delta: float) -> void:
	var velocity: Vector3 = _item.linear_velocity
	var jolt: float = velocity.distance_to(_last_velocity)
	_last_velocity = velocity
	_calm = maxf(_calm - delta, 0.0)
	if not _item.is_empty_cage():
		if _taped() or _calm > 0.0 or _item.freeze or _item.sleeping or (_tilt() < CAGE_TILT and (jolt < CAGE_JOLT or not _item.touched)):
			return
		var ground: Dictionary = _ground(_item.global_position + Vector3.UP * 0.2, 4.0)
		if ground.is_empty():
			return  # nad przepaścią (np. rzucona) - puści, jak wyląduje
		_run_pos = ground["position"]
		_run_time = 0.0
		_breath = 2.0
		var angle: float = _rng.randf() * TAU
		_run_dir = Vector3(sin(angle), 0.0, cos(angle))
		_set_runner(true)
		_item.server_melt(CAGE_COST)
		return
	_run_time += delta
	var hunter: Player = _nearest_player(_run_pos)
	var gap: float = 99.0
	if hunter != null:
		var away: Vector3 = _run_pos - hunter.global_position
		gap = Vector2(away.x, away.z).length()
		if gap < CATCH_DIST and absf(away.y) < 1.3 and _run_time > 0.8:
			_set_runner(false)
			_calm = 3.0
			return
		if gap < 5.0:
			away.y = 0.0
			var off: float = _run_dir.dot(away) / maxf(gap, 0.01)
			if off < -0.98:
				_run_dir = away.normalized().rotated(Vector3.UP, 0.3)
			elif off < 0.99999:
				_run_dir = _run_dir.slerp(away.normalized(), minf(delta * 5.0, 1.0))
	if _run_time > RUN_HOME:
		_set_runner(false)
		_calm = 3.0
		return
	var duck: Vector3 = GearWorld.duck_near(get_tree(), _run_pos)
	if not duck.is_finite() and Time.get_ticks_msec() / 1000.0 < _treats_until and _treats.distance_to(_run_pos) < 30.0:
		duck = _treats
	if duck.is_finite():  # wabik: biegnie do kaczki i siada przy niej
		var to: Vector3 = (duck - _run_pos) * Vector3(1, 0, 1)
		if to.length() < 0.7:
			return
		_run_dir = to.normalized()
		_breath = 1.0
		_run_time = minf(_run_time, RUN_TIRED - 1.0)
	_breath -= delta
	if _breath < -1.1:
		_breath = _rng.randf_range(1.6, 2.8)
		_run_dir = _run_dir.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9))
	if _breath < 0.0 or _run_time > RUN_TIRED:
		return  # łapie oddech - wtedy najłatwiej go złapać
	var fast: float = RUN_SPEED[_model] * (1.0 if gap < 5.0 else 0.35)
	var from_home: Vector3 = _item.global_position - _run_pos
	from_home.y = 0.0
	if from_home.length() > RUN_RANGE and not duck.is_finite():
		_run_dir = _run_dir.lerp(from_home.normalized(), minf(delta * 6.0, 1.0)).normalized()
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6, PI]:
		var dir: Vector3 = _run_dir.rotated(Vector3.UP, turn)
		var next: Vector3 = _try_step(dir, fast * delta)
		if next.is_finite():
			_run_dir = dir
			_run_pos = next
			_set_runner(true)
			return


func _set_runner(loose: bool) -> void:
	# x-owa zero to "w klatce"; pozycja w y, z, w - y nigdy nie jest dokładnie zerem, gdy biega
	if loose and _run_pos.x == 0.0:
		_run_pos.x = 0.001
	_item.odd_state = Vector4(1.0, _run_pos.x, _run_pos.y, _run_pos.z) if loose else Vector4.ZERO


## Krok zwierzaka: ściana przed nosem albo brak ziemi pod łapami = Vector3.INF.
func _try_step(dir: Vector3, length: float) -> Vector3:
	var chest: Vector3 = _run_pos + Vector3.UP * 0.28
	var ray := PhysicsRayQueryParameters3D.create(chest, chest + dir * (length + 0.30), 1 | 4)
	ray.exclude = [_item.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return Vector3.INF
	var ground: Dictionary = _ground(chest + dir * length, 0.75)
	if ground.is_empty() or (ground["normal"] as Vector3).y < 0.7:
		return Vector3.INF
	return ground["position"]


func _ground(from: Vector3, depth: float) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * depth, 1))


func _nearest_player(at: Vector3) -> Player:
	var best: Player = null
	for p: Node in get_tree().get_nodes_in_group("players"):
		if best == null or (p as Player).global_position.distance_squared_to(at) < best.global_position.distance_squared_to(at):
			best = p as Player
	return best


## Skrzynia podskakuje sama - ale dopiero ruszona z miejsca i kiedy nikt jej nie trzyma.
func _hop() -> void:
	if _item.freeze or _item.sleeping or _item.holder_count > 0 or _item.carrier != null:
		return
	var hop := Vector3(_rng.randf_range(-0.4, 0.4), 1.1, _rng.randf_range(-0.4, 0.4))
	_item.apply_central_impulse(hop * _item.mass)
	_item.shoved(hop)


func _sound(stream: AudioStream, db: float, pitch: float) -> void:
	_player.stream = stream
	_player.volume_db = db
	_player.pitch_scale = pitch
	_player.play()


## Zielona plama na ziemi pod skrzynią - śliska.
func _drip() -> void:
	var from: Vector3 = _item.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit["collider"] is StaticBody3D or (hit["normal"] as Vector3).y < 0.9:
		return  # na pace auta i na skarpie nie zostaje
	var r: float = _rng.randf_range(0.16, 0.30)
	var zone := SlipZone.new()
	zone.size = Vector2(r, r) * 1.7
	zone.grip = 0.35
	zone.fall_chance = 0.8
	var mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = r * 0.92
	disc.bottom_radius = r
	disc.height = 0.008
	disc.radial_segments = 16
	disc.rings = 0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SLIME if kind == "leak" else WATER
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.08
	disc.material = mat
	mi.mesh = disc
	mi.scale = Vector3(1.0, 1.0, _rng.randf_range(0.6, 1.0))
	mi.rotation.y = _rng.randf() * TAU
	mi.position.y = 0.012
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(mi)
	_item.get_parent().add_child(zone)
	zone.global_position = hit["position"]
	_spots.append(zone)
	if _spots.size() > MAX_SPOTS:
		_dry(_spots.pop_front())
	get_tree().create_timer(SPOT_LIFE).timeout.connect(zone.queue_free)   # sama, bo skrzynia może zniknąć wcześniej
	_sound(DRIP, -10.0, _rng.randf_range(0.9, 1.2))


func _dry(zone: Variant) -> void:
	if is_instance_valid(zone):
		_spots.erase(zone)
		(zone as Node3D).queue_free()
