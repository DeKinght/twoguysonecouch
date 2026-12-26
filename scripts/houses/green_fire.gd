class_name GreenFire
extends Node3D
## Żywy ogień (kominek-paszcza w starym dworze): kilka języków płomienia, które skaczą, i migocząca lampa. Po dorzuceniu czegoś
## (zabawka "paszcza", fx "fire") bucha i odbija się z beknięciem. Każdy liczy u siebie; z daleka stoi.

const FLARE: float = 1.6
const FAR: float = 24.0

@export var model: PackedScene
@export var spots: PackedVector3Array = [Vector3(-0.22, 0, 0), Vector3(0, 0, 0.03), Vector3(0.21, 0, 0), Vector3(-0.10, 0, -0.08), Vector3(0.11, 0, -0.07)]
@export var height: float = 0.44
@export var lamp: String = ""             ## nazwa OmniLight3D obok: miga razem z ogniem

var flare: float = 0.0
var _tongues: Array[Node3D] = []
var _t: float = 0.0
var _light: OmniLight3D
var _power: float = 1.0


func _ready() -> void:
	add_to_group("fire")
	for i in spots.size():
		var f: Node3D = model.instantiate()
		add_child(f)
		WalkinShell.dress(f)
		f.position = spots[i]
		_tongues.append(f)
		for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = FAR
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = get_parent().get_node_or_null(lamp) as OmniLight3D if lamp != "" else null
	if _light != null:
		_power = _light.light_energy


func burst() -> void:
	flare = FLARE


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > FAR:
		return
	_t += delta
	flare = maxf(flare - delta, 0.0)
	var big: float = 1.0 + 1.5 * smoothstep(0.0, 0.5, flare) * smoothstep(0.0, 0.25, FLARE - flare + 0.05)
	for i in _tongues.size():
		var a: float = i * 1.7
		var h: float = height * (0.72 + 0.30 * sin(_t * 7.3 + a) + 0.14 * sin(_t * 13.1 + a * 2.0)) * (1.15 if i == 1 else 0.85) * big
		var w: float = height * (0.95 + 0.12 * sin(_t * 9.7 + a * 3.0)) * (0.7 + 0.3 * big)
		_tongues[i].transform = Transform3D(Basis(Vector3.UP, sin(_t * 2.3 + a) * 0.6 + a).scaled(Vector3(w, maxf(h, 0.05), w)), spots[i])
	if _light != null:
		_light.light_energy = _power * (0.86 + 0.10 * sin(_t * 11.0) + 0.08 * sin(_t * 17.3)) * big
