class_name Ambience
extends Node
## Dźwięki otoczenia (dźwięki: assets/audio/ambient, generator: tools/audio/ambient_sounds.sh).
##
## Wszystko liczone u każdego gracza osobno, z pozycji jego kamery - nie idzie przez sieć
## (poza mruganiem lamp, które wywołuje zsynchronizowane RPC poziomu).
##
##  - TŁO (bez kierunku, płynnie przenikające się): wiatr i ptaki na dworze, szum miasta
##    (tylko gdy miasto jest wczytane), cichy szum hali w środku Siedziby.
##  - ŹRÓDŁA W 3D (pętle): szum liści przy najbliższych drzewach i krzakach, fale w porcie,
##    brzęczenie świetlówek w Siedzibie. Kilka odtwarzaczy przeskakuje na najbliższe źródła,
##    więc tysiąc drzew w mieście kosztuje tyle co trzy.
##  - POJEDYNCZE (losowo co kilka-kilkanaście s): ptak z pobliskiego drzewa, mewa w porcie,
##    pies / klakson / kruk / syrena / samolot gdzieś w mieście, trzask blachy i stukanie rur
##    w Siedzibie. play_at() = dowolny dźwięk w punkcie (np. gasnąca lampa).
##
## Poziom podaje: indoor_check (czy punkt jest w środku), lamp_points (świetlówki),
## i woła set_city(world) po wczytaniu / zniknięciu miasta.

const DIR: String = "res://assets/audio/ambient/%s.wav"

## Głośności [dB] tła: [na dworze, w środku].
const BED: Dictionary = {
	"wind": [-17.0, -34.0],
	"birds": [-24.0, -42.0],
	"city_hum": [-21.0, -36.0],
	"interior_hum": [-70.0, -27.0],
}
## Przenikanie dworu i środka [1/s] (drzwi, brama).
const BLEND_SPEED: float = 1.6
const UPDATE_EVERY: float = 0.25

## Pętle 3D: [dźwięk, ile odtwarzaczy, zasięg [m], głośność [dB], wielkość źródła (unit_size)].
const SPOT_LOOPS: Dictionary = {
	"trees": ["leaves", 3, 22.0, -13.0, 4.0],
	"sea": ["sea", 2, 70.0, -6.0, 14.0],
	"lamps": ["fluorescent", 3, 11.0, -21.0, 1.6],
}

var indoor_check: Callable
var lamp_points: Array[Vector3] = []

var _beds: Dictionary = {}           ## nazwa -> AudioStreamPlayer
var _indoor: float = 0.0             ## 0 = dwór, 1 = środek (płynnie)
var _city: WorldGenerator
var _points: Dictionary = {"trees": [], "sea": [], "lamps": []}
var _grid: Dictionary = {}           ## kategoria -> {Vector2i komórka 16 m -> [pozycje]}
var _spot_players: Dictionary = {}   ## kategoria -> [AudioStreamPlayer3D]
var _timer: float = 0.0
var _next_bird: float = 4.0
var _next_far: float = 14.0
var _next_gull: float = 6.0
var _next_inside: float = 18.0
var _rng := RandomNumberGenerator.new()
var _listener: Vector3 = Vector3.ZERO
var _turn: int = 0                     ## czyja kamera (Couch.eyes) jest teraz słuchaczem

const CELL: float = 16.0


func _ready() -> void:
	_rng.randomize()
	for bed: String in BED:
		var p := AudioStreamPlayer.new()
		p.name = "Bed_" + bed
		p.stream = _loop(bed)
		p.volume_db = -80.0
		add_child(p)
		if p.stream != null:
			p.play(_rng.randf() * p.stream.get_length())
		_beds[bed] = p
	for cat: String in SPOT_LOOPS:
		var spec: Array = SPOT_LOOPS[cat]
		var list: Array = []
		for i in int(spec[1]):
			var p := AudioStreamPlayer3D.new()
			p.name = "%s_%d" % [cat, i]
			p.stream = _loop(spec[0])
			p.max_distance = spec[2]
			p.unit_size = spec[4]
			p.volume_db = spec[3]
			p.attenuation_filter_cutoff_hz = 9000.0
			add_child(p)
			list.append(p)
		_spot_players[cat] = list
	set_lamps(lamp_points)


## Pozycje świetlówek (w świecie) - każda może brzęczeć.
func set_lamps(points: Array[Vector3]) -> void:
	lamp_points = points
	_set_points("lamps", points)


## Miasto wczytane (world) albo usunięte (null): drzewa, krzaki i nabrzeże portu.
func set_city(world: WorldGenerator) -> void:
	_city = world
	var trees: Array[Vector3] = []
	var sea: Array[Vector3] = []
	if world != null and world.decor != null:
		for entry: Array in world.decor.placed:
			var info: Dictionary = CityDecorCatalog.DATA.get(entry[0], {})
			if info.get("kind", "") in ["tree", "bush", "young"]:
				trees.append(world.to_global((entry[1] as Transform3D).origin + Vector3.UP * 2.0))
		if world._edge != null:
			for m: Vector2i in world._edge.types:
				if world._edge.types[m] == CityEdge.PORT:
					sea.append(world.to_global(world._center(m)))
	_set_points("trees", trees)
	_set_points("sea", sea)


## Pojedynczy dźwięk w punkcie świata, np. play_at("lamp_flicker", pos). Wersje _a/_b losowo.
func play_at(sound: String, pos: Vector3, volume_db: float = 0.0, unit: float = 3.0, max_dist: float = 40.0) -> void:
	var stream: AudioStream = _shot(sound)
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.unit_size = unit
	p.max_distance = max_dist
	p.pitch_scale = _rng.randf_range(0.93, 1.07)
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func _process(delta: float) -> void:
	var eyes: Array[Camera3D] = Couch.eyes()
	if eyes.is_empty():
		return
	_turn = (_turn + 1) % eyes.size() if _timer <= 0.0 else mini(_turn, eyes.size() - 1)     # dwie osoby przy ekranie: raz dla jednej, raz dla drugiej
	_listener = eyes[_turn].global_position
	var inside: bool = indoor_check.is_valid() and bool(indoor_check.call(_listener))
	_indoor = move_toward(_indoor, 1.0 if inside else 0.0, BLEND_SPEED * delta)
	for bed: String in _beds:
		var vols: Array = BED[bed]
		var db: float = lerpf(vols[0], vols[1], _indoor)
		if bed == "city_hum" and _city == null:
			db = -80.0
		var p: AudioStreamPlayer = _beds[bed]
		p.volume_db = move_toward(p.volume_db, db, 30.0 * delta)
	_timer -= delta
	if _timer <= 0.0:
		_timer = UPDATE_EVERY
		for cat: String in SPOT_LOOPS:
			_assign(cat)
	_random_shots(delta, inside)


# --- Źródła w 3D -----------------------------------------------------------------------------

func _set_points(cat: String, points: Array) -> void:
	_points[cat] = points
	var grid: Dictionary = {}
	for p: Vector3 in points:
		var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		if not grid.has(key):
			grid[key] = []
		(grid[key] as Array).append(p)
	_grid[cat] = grid


func _nearest(cat: String, count: int, radius: float) -> Array:
	var grid: Dictionary = _grid.get(cat, {})
	var found: Array = []
	var r: int = ceili(radius / CELL)
	var c := Vector2i(floori(_listener.x / CELL), floori(_listener.z / CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for p: Vector3 in grid.get(c + Vector2i(dx, dz), []):
				var d: float = p.distance_squared_to(_listener)
				if d < radius * radius:
					found.append([d, p])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return found.slice(0, count).map(func(e: Array) -> Vector3: return e[1])


## Odtwarzacze kategorii stają przy najbliższych źródłach (te, co już grają w pobliżu, zostają).
func _assign(cat: String) -> void:
	var spec: Array = SPOT_LOOPS[cat]
	var players: Array = _spot_players[cat]
	var targets: Array = _nearest(cat, players.size(), spec[2])
	var free: Array = []
	for p: AudioStreamPlayer3D in players:
		var keep: int = -1
		for i in targets.size():
			if p.playing and p.global_position.distance_to(targets[i]) < 1.0:
				keep = i
				break
		if keep >= 0:
			targets.remove_at(keep)
		else:
			free.append(p)
	for p: AudioStreamPlayer3D in free:
		if targets.is_empty():
			p.stop()
			continue
		p.global_position = targets.pop_back()
		if p.stream != null and not p.playing:
			p.play(_rng.randf() * p.stream.get_length())


# --- Pojedyncze, losowe ------------------------------------------------------------------------

func _random_shots(delta: float, inside: bool) -> void:
	_next_bird -= delta
	_next_far -= delta
	_next_gull -= delta
	_next_inside -= delta
	if _next_bird <= 0.0:
		_next_bird = _rng.randf_range(5.0, 13.0)
		if not inside:
			var trees: Array = _nearest("trees", 6, 30.0)
			# Bez miasta (sama działka Siedziby): ptak gdzieś w trawie / na płocie dookoła.
			var at: Vector3 = trees[_rng.randi() % trees.size()] if not trees.is_empty() \
					else _listener + _around(12.0, 28.0) + Vector3.UP * 3.0
			play_at("bird", at, -9.0, 4.0, 45.0)
	if _next_far <= 0.0:
		_next_far = _rng.randf_range(14.0, 32.0)
		var pool: Array = ["crow", "plane"]
		if _city != null:
			pool += ["dog", "dog", "horn", "horn", "siren"]
		var sound: String = pool[_rng.randi() % pool.size()]
		var at: Vector3 = _listener + _around(45.0, 80.0)
		if sound == "plane":
			at.y += 70.0
		play_at(sound, at, -2.0 if sound != "plane" else 2.0, 22.0, 220.0)
	if _next_gull <= 0.0:
		_next_gull = _rng.randf_range(7.0, 18.0)
		var sea: Array = _nearest("sea", 1, 90.0)
		if not sea.is_empty():
			play_at("seagull", (sea[0] as Vector3) + _around(4.0, 20.0) + Vector3.UP * 8.0, -6.0, 10.0, 120.0)
	if _next_inside <= 0.0:
		_next_inside = _rng.randf_range(16.0, 40.0)
		if inside:
			var at: Vector3 = _listener + _around(4.0, 9.0) + Vector3.UP * _rng.randf_range(1.0, 5.0)
			play_at("creak" if _rng.randf() < 0.55 else "pipe", at, -10.0, 3.0, 25.0)


func _around(r0: float, r1: float) -> Vector3:
	var a: float = _rng.randf() * TAU
	var r: float = _rng.randf_range(r0, r1)
	return Vector3(cos(a) * r, 0.0, sin(a) * r)


# --- Wczytywanie ---------------------------------------------------------------------------------

func _loop(sound: String) -> AudioStream:
	var path: String = DIR % sound
	if not ResourceLoader.exists(path):
		return null
	var s := load(path) as AudioStreamWAV
	if s != null and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s


var _shots: Dictionary = {}


func _shot(sound: String) -> AudioStream:
	if not _shots.has(sound):
		var variants: Array = []
		for v in ["_a", "_b", ""]:
			var path: String = DIR % (sound + v)
			if ResourceLoader.exists(path):
				variants.append(load(path))
		_shots[sound] = variants
	var list: Array = _shots[sound]
	return list[_rng.randi() % list.size()] if not list.is_empty() else null
