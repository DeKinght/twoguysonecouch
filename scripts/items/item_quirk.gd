class_name ItemQuirk
extends Node3D
## Dziwactwo rzeczy ze zlecenia: skrzynia cieknie, tyka albo szczeka. Dziecko Grabbable.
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

var kind: String = ""        ## "leak", "tick" albo "bark"

var _item: Grabbable
var _player: AudioStreamPlayer3D
var _last_pos: Vector3
var _shake: float = 0.0      ## 0..1: jak bardzo ostatnio nią trzęsło
var _wait: float = 1.0
var _way: float = 0.0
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
	mat.albedo_color = SLIME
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
