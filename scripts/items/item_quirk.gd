class_name ItemQuirk
extends Node3D
## Dziwactwo rzeczy ze zlecenia: skrzynia cieknie, tyka albo szczeka, mrożonka topnieje, trumna otwiera
## się od przechyłu. Dziecko Grabbable.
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
const WATER := Color(0.62, 0.84, 0.95, 0.55)

var kind: String = ""        ## "leak", "tick", "bark" "thaw" albo "coffin"

var _item: Grabbable
var _player: AudioStreamPlayer3D
var _last_pos: Vector3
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
var _spots: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_item = get_parent() as Grabbable
	if _item == null:
		set_physics_process(false)
		return
	_last_pos = _item.global_position
	_rng.seed = hash(String(_item.name))
	_player = AudioStreamPlayer3D.new()
	_player.unit_size = 2.5
	_player.max_distance = 16.0
	add_child(_player)
	if kind == "thaw":
		add_to_group(THAW_GROUP)
		_check = _rng.randf() * 0.5


func _physics_process(delta: float) -> void:
	var pos: Vector3 = _item.global_position
	var step: float = pos.distance_to(_last_pos)
	_last_pos = pos
	if step > 3.0:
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
	if ColdZone.is_cold(self, _item.global_position):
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
		if tilt > LID_OPEN:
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
	var goal: float = 108.0 if _lid_open else clampf(inverse_lerp(LID_LOOSE, LID_OPEN, tilt), 0.0, 1.0) * 11.0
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


## Skrzynia podskakuje sama - ale dopiero ruszona z miejsca i kiedy nikt jej nie trzyma.
func _hop() -> void:
	if _item.freeze or _item.sleeping or _item.holder_count > 0 or _item.carrier != null:
		return
	_item.apply_central_impulse(Vector3(_rng.randf_range(-0.4, 0.4), 1.1, _rng.randf_range(-0.4, 0.4)) * _item.mass)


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
	mat.albedo_color = WATER if kind == "thaw" else SLIME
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
	get_tree().create_timer(SPOT_LIFE).timeout.connect(_dry.bind(zone))
	_sound(DRIP, -10.0, _rng.randf_range(0.9, 1.2))


func _dry(zone: Variant) -> void:
	if is_instance_valid(zone):
		_spots.erase(zone)
		(zone as Node3D).queue_free()
