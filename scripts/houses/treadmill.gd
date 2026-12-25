class_name TreadmillTurbo
extends Node3D
## Bieżnia bez hamulca (siłownia): pas ciągnie do tyłu, a im dłużej ktoś na nim jest, tym szybciej. Kto nie nadąży, wylatuje tyłem.
## Każdy przesuwa u siebie tylko własnego gracza (jak SlipZone), prędkość wszyscy liczą z tego samego: czy ktoś stoi na pasie.
## Przód (konsola) = +Z, spód w (0, 0, 0). Z `runner` = true to bieżnia sąsiada, który biega od stycznia i nie ma zamiaru przestać.

const IDLE: float = 1.3                   ## pas nigdy nie staje [m/s]
const RAMP: float = 0.24                  ## przyspieszenie, gdy ktoś biegnie [m/s²]
const TOP: float = 9.0
const THROW: float = 3.0                  ## od tej prędkości zrzuca z hukiem
const TURBO: float = 1.6                  ## tyle dokłada czerwony guzik
const FAR: float = 26.0
const CODE: String = """shader_type spatial;
uniform float run;
void fragment() {
	float v = fract(UV.y * 9.0 - run);
	float stripe = smoothstep(0.0, 0.04, v) * (1.0 - smoothstep(0.16, 0.20, v));
	float grain = 0.85 + 0.15 * sin(UV.x * 160.0) * sin((UV.y * 9.0 - run) * 40.0);
	float logo = step(abs(UV.x - 0.5), 0.10) * step(0.45, v) * step(v, 0.75);
	ALBEDO = mix(vec3(0.030, 0.028, 0.034) * grain, vec3(0.80, 0.55, 0.08), stripe * step(0.08, UV.x) * step(UV.x, 0.92));
	ALBEDO = mix(ALBEDO, vec3(0.55, 0.07, 0.05), logo);
	ROUGHNESS = 0.82;
}"""

@export var runner: bool = false

var speed: float = IDLE
var time: float = 0.0
var best: float = 0.0

var _run: float = 0.0
var _mat: ShaderMaterial
var _zone: Area3D
var _label: Label3D
var _gap: float = 0.0                     ## tyle już nikt nie stoi na pasie


func _ready() -> void:
	add_to_group("treadmill")
	var belt := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.57, 1.44)
	belt.mesh = plane
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = CODE
	belt.material_override = _mat
	belt.position = Vector3(0, 0.131, -0.12)
	belt.visibility_range_end = 40.0
	add_child(belt)
	_zone = Area3D.new()
	_zone.collision_layer = 0
	_zone.collision_mask = Player.PLAYERS_LAYER | 4
	_zone.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.62, 0.7, 1.46)
	cs.shape = box
	cs.position = Vector3(0, 0.45, -0.13)
	_zone.add_child(cs)
	add_child(_zone)
	_label = Label3D.new()
	_label.font = load("res://assets/ui/fonts/terminal.ttf")
	_label.font_size = 48
	_label.pixel_size = 0.0013
	_label.outline_size = 0
	_label.shaded = false
	_label.modulate = Color(1.0, 0.45, 0.2)
	_label.visibility_range_end = 12.0
	_label.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0.931, 0.364), Vector3(0, 0.364, -0.931)), Vector3(0, 1.302, 0.692))
	add_child(_label)
	if runner:
		speed = 3.0
	_write()


func _physics_process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > FAR:
		return
	_run = fposmod(_run + speed * delta * 6.25, 9.0)
	_mat.set_shader_parameter("run", -_run)
	var back: Vector3 = -global_basis.z
	var on: bool = false
	for body: Node3D in _zone.get_overlapping_bodies():
		if body is Player:
			on = true
			var p := body as Player
			if p.is_local and not p.is_down() and p.is_on_floor():
				p.move_and_collide(back * speed * delta)
				_edge(p, back)
		elif body is RigidBody3D and multiplayer.is_server() and not (body as RigidBody3D).freeze:
			(body as RigidBody3D).sleeping = false
			var lag: float = speed - (body as RigidBody3D).linear_velocity.dot(back)
			(body as RigidBody3D).apply_central_impulse(back * clampf(lag, 0.0, 2.0) * (body as RigidBody3D).mass * 6.0 * delta)
	if runner:
		time += delta
		_write()
		return
	if on:
		_gap = 0.0
		time += delta
		best = maxf(best, time)
		speed = minf(speed + RAMP * delta, TOP)
	else:
		_gap += delta
		if _gap > 0.7:
			time = 0.0
		speed = move_toward(speed, IDLE, delta * 2.2)
	_write()


## Koniec pasa: przy małej prędkości po prostu zjeżdża, przy dużej wylatuje.
func _edge(p: Player, back: Vector3) -> void:
	if to_local(p.global_position).z < -0.72 and speed > THROW and time > 0.8:
		p.knock_down(back * speed * 0.62 + Vector3.UP * 2.2, 1.8, 0.2)


## Czerwony guzik na konsoli (zabawka "turbo" woła całą grupę).
func turbo() -> void:
	if not runner:
		speed = minf(speed + TURBO, TOP)


func _write() -> void:
	if runner:
		var t: int = 21459600 + int(time)
		_label.text = "%d:%02d:%02d\nsince JANUARY" % [t / 3600, t / 60 % 60, t % 60]
	else:
		_label.text = "%.0f mph  %02d s\nBEST %02d s" % [speed * 2.237, int(time), int(best)]
