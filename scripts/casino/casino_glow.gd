class_name CasinoGlow
extends Node3D
## Światło i ozdoby gry kasyna (dziecko CasinoGame, samo z siebie niczego nie losuje): żarówki migają na zmianę, a kto gra, ma nad stołem
## ciepłą lampę, świecącą ramkę na polu pod kursorem i na wygranych polach. Własny cień, który zasłaniał cały stół, znika na czas gry.
## Lampa, ramka pod kursorem i cień są tylko u grającego; żarówki i wygrane pola widzą wszyscy.

const FIELD: Shader = preload("res://shaders/casino_field.gdshader")
const BLINK: float = 0.42                      ## [s] między zmianami żarówek
const BLINK_WIN: float = 0.09
const PARTY: float = 2.4                       ## tyle szaleją po wygranej
const CLEAR: float = 0.55                      ## tyle od linii wzroku ma być pusto [m]
const NEAR: float = 1.6                        ## a do tylu przed kamerą nikt nie stoi w kadrze [m]
const DIM: float = 0.25
const LAMP: float = 1.5
const GOLD := Color(1.0, 0.78, 0.32)
const HOVER := Color(1.0, 0.95, 0.8)

static var _watching: bool = false
static var _eye := Vector3.ZERO
static var _aim := Vector3.ZERO

var game: CasinoGame
var _bulbs: Array[StandardMaterial3D] = []     ## dwa kolory żarówek, świecą na zmianę
var _bright: Array[float] = []
var _odd: bool = false
var _timer: Timer
var _party: float = 0.0
var _lamp: SpotLight3D
var _shades: Array[Node3D] = []
var _hover: MeshInstance3D
var _wins: Array[MeshInstance3D] = []
var _t: float = 0.0
var _playing: bool = false


func _init(p_game: CasinoGame) -> void:
	game = p_game
	name = "Glow"


func _ready() -> void:
	set_process(false)
	if RenderTuning.no_picture():
		return
	_find_bulbs.call_deferred()


## Dwa materiały żarówek z modeli tej gry dostają własne kopie, żeby każda gra migała po swojemu.
func _find_bulbs() -> void:
	var names: Array[String] = game.bulbs()
	var own: Dictionary = {}
	for mi: MeshInstance3D in game.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null or not m.resource_name in names or not m.emission_enabled:
				continue
			if not own.has(m.resource_name):
				own[m.resource_name] = m.duplicate()
			mi.set_surface_override_material(i, own[m.resource_name])
	if own.size() < 2:
		return
	for n: String in names:
		_bulbs.append(own[n])
		_bright.append((own[n] as StandardMaterial3D).emission_energy_multiplier)
	_timer = Timer.new()
	_timer.wait_time = BLINK
	_timer.timeout.connect(_blink)
	add_child(_timer)
	_timer.start(randf() * BLINK + 0.05)


func _blink() -> void:
	_odd = not _odd
	for i in _bulbs.size():
		_bulbs[i].emission_energy_multiplier = _bright[i] * (1.25 if (i == 1) == _odd else DIM)
	_party = maxf(_party - _timer.wait_time, 0.0)
	_timer.wait_time = BLINK_WIN if _party > 0.0 else BLINK


## Czy ten gość zasłania mi grę: stoi między kamerą a stołem albo tuż przed obiektywem. Wtedy na chwilę znika (tylko u mnie).
static func blocks(guest: CasinoGuest) -> bool:
	if not _watching:
		return false
	var at: Vector3 = guest.global_position
	if at.distance_squared_to(_eye) > 9.0:
		return false
	for h: float in [0.7, 1.1, guest.head_up()]:
		var p: Vector3 = at + Vector3.UP * h
		var deep: float = (p - _eye).dot(_eye.direction_to(_aim))
		if deep > 0.0 and deep < NEAR and (p - _eye).length_squared() - deep * deep < pow(0.35 + 0.65 * deep, 2.0):
			return true
		if p.distance_to(Geometry3D.get_closest_point_to_segment(p, _eye, _aim)) < CLEAR:
			return true
	return false


## Moja postać siada do gry albo od niej odchodzi.
func enter() -> void:
	if RenderTuning.no_picture():
		return
	set_process(true)
	_playing = true
	if _lamp == null and game.lamp() > 0.0:
		_lamp = SpotLight3D.new()
		_lamp.light_color = Color("ffeccf")
		_lamp.light_specular = 0.25
		_lamp.light_energy = 0.0
		_lamp.spot_range = 4.5
		_lamp.spot_angle = 52.0
		_lamp.spot_angle_attenuation = 1.4
		add_child(_lamp)
		var at: Vector3 = _focus()
		_lamp.position = at + Vector3(0, 1.15, 1.0)
		_lamp.basis = Basis.looking_at(at - _lamp.position, Vector3.UP)
	if _shades.is_empty() and not game.shows_me():
		for peer: int in game.seats:
			var p: Player = Net.get_player(peer) if peer != 0 else null
			if p == null:
				continue
			for s: Node in p.get_model().find_children(LampGate.SHADE + "*", "MeshInstance3D", true, false):
				if (s as Node3D).visible:
					_shades.append(s as Node3D)
					(s as Node3D).visible = false


func exit() -> void:
	if _playing:
		_playing = false
		_watching = false
	for s: Variant in _shades:
		if is_instance_valid(s):
			(s as Node3D).visible = true
	_shades.clear()
	if _hover != null:
		_hover.visible = false


func _exit_tree() -> void:
	exit()


## Na co patrzy kamera gry: blat na wysokości stołu albo tablica z tyłu.
func _focus() -> Vector3:
	var v: Transform3D = game.view(maxi(game.me, 0))
	var dir: Vector3 = -v.basis.z
	var k: float = 3.0
	if dir.y < -0.05:
		k = minf(k, (v.origin.y - 0.75) / -dir.y)
	if dir.z < -0.05:
		k = minf(k, v.origin.z / -dir.z)
	return v.origin + dir * maxf(k, 0.6)


func _process(delta: float) -> void:
	_t += delta
	var mine: bool = game.me >= 0
	if _lamp != null:
		_lamp.light_energy = lerpf(_lamp.light_energy, LAMP * game.lamp() if mine else 0.0, 1.0 - exp(-6.0 * delta))
		_lamp.visible = _lamp.light_energy > 0.02
	if mine and game.cam != null:
		_watching = true
		_eye = game.cam.global_position
		_aim = _eye.lerp(game.to_global(_focus()), 0.7)
	var over: Dictionary = game.field(game.hover) if mine and game.hover != null else {}
	if over.is_empty():
		if _hover != null:
			_hover.visible = false
	else:
		if _hover == null:
			_hover = _frame(HOVER)
		_put(_hover, over, 0.5 + 0.12 * sin(_t * 6.0))
	for w: MeshInstance3D in _wins:
		_power(w, 0.75 + 0.65 * sin(_t * 11.0))
	if not mine and _wins.is_empty() and (_lamp == null or not _lamp.visible):
		set_process(false)


## Pola, które wygrały: złote ramki mrugają, dopóki nie zawoła się z pustą listą.
func show_wins(fields: Array) -> void:
	for w: MeshInstance3D in _wins:
		w.queue_free()
	_wins.clear()
	if RenderTuning.no_picture():
		return
	for f: Dictionary in fields:
		var w: MeshInstance3D = _frame(GOLD)
		_put(w, f, 1.0)
		_wins.append(w)
	_t = 0.0
	if not _wins.is_empty():
		set_process(true)


## Wygrana: żarówki szaleją i sypią się złote monety.
func win(at: Vector3, big: bool) -> void:
	_party = PARTY * (2.0 if big else 1.0)
	if _timer != null:
		_timer.start(BLINK_WIN)
	if RenderTuning.no_picture():
		return
	var c: CPUParticles3D = GearFx.cloud(GOLD, 60 if big else 22, 2.6, 0.02, 1.5, 5.5, Vector3.UP, 38.0)
	var coin := CylinderMesh.new()
	coin.top_radius = 0.019
	coin.bottom_radius = 0.019
	coin.height = 0.005
	coin.radial_segments = 12
	coin.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ffc43d")
	m.metallic = 0.35
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = Color("7a4a08")
	coin.material = m
	c.mesh = coin
	c.damping_min = 0.0
	c.damping_max = 0.3
	c.scale_amount_min = 0.8
	c.particle_flag_rotate_y = true
	c.angle_max = 360.0
	c.angular_velocity_min = -700.0
	c.angular_velocity_max = 700.0
	c.one_shot = true
	c.explosiveness = 0.85
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)
	c.position = at
	c.emitting = true
	get_tree().create_timer(2.2).timeout.connect(c.queue_free)


func _frame(tint: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = FIELD
	m.set_shader_parameter("tint", tint)
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## f: {at: Transform3D (przód +Z), size: Vector2, round: bool}
func _put(mi: MeshInstance3D, f: Dictionary, power: float) -> void:
	var size: Vector2 = f["size"]
	var margin: float = clampf(minf(size.x, size.y) * 0.25, 0.014, 0.05)
	mi.visible = true
	mi.transform = f["at"]
	(mi.mesh as QuadMesh).size = size + Vector2.ONE * 2.0 * margin
	var m := (mi.mesh as QuadMesh).material as ShaderMaterial
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("margin", margin)
	m.set_shader_parameter("corner", minf(size.x, size.y) * (0.5 if f.get("round", false) else 0.08))
	m.set_shader_parameter("power", power)


func _power(mi: MeshInstance3D, power: float) -> void:
	((mi.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("power", power)
