class_name RoboVacuum
extends Area3D
## Odkurzacz-robot (willa): jeździ po wyznaczonym prostokącie, zawraca przed ścianami, meblami i nogami, a kopnięty kręci bączki.
## Ozdoba - każdy liczy u siebie, nikogo nie popycha. Przód = +Z.

const SPEED: float = 0.42
const FEEL: float = 0.34                  ## tak daleko przed sobą sprawdza drogę [m]
const FAR: float = 22.0
const SAY: Array = ["\"Dirt detected. It's you.\"", "The robot saved your face under \"chair.\"", "It ate an earring. It already has the other one.", "\"Battery at 4%. Like your motivation.\"", "The robot's doing donuts. The little hat's holding on.", "\"Please lift your feet. Both of them.\""]

@export var area: Vector2 = Vector2(3.0, 3.0)   ## połowa boku prostokąta wokół miejsca startu

var _home: Vector3
var _turn: float = 0.0                    ## ile jeszcze obrotu [rad]
var _spin: float = 0.0
var _body: Node3D
var _check: float = 0.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 0.30, 0.42)
	cs.shape = box
	cs.position.y = 0.15
	add_child(cs)
	_body = (load("res://assets/models/zlecenia/zab_robot.glb") as PackedScene).instantiate()
	add_child(_body)
	WalkinShell.dress(_body)
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 24.0
	_home = position


func interact_text() -> String:
	return "" if _spin > 0.0 else "Nudge the robot"


func interact() -> void:
	_spin = 2.2
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/sprzet/kaczka.wav")
	a.pitch_scale = 1.6
	a.max_distance = 14.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
	get_tree().call_group("hud", "show_alert", SAY[randi() % SAY.size()], "CartoonPanel")
	get_tree().call_group("live", "react", "toy")


func _physics_process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > FAR:
		return
	if _spin > 0.0:
		_spin -= delta
		rotation.y += delta * 9.0 * minf(_spin, 1.0)
		return
	if absf(_turn) > 0.01:
		var step: float = clampf(_turn, -2.4 * delta, 2.4 * delta)
		rotation.y += step
		_turn -= step
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.08
		if _blocked():
			_check = 0.0                         # po obrocie sprawdza drogę, zanim ruszy
			_turn = randf_range(1.2, 2.9) * (1.0 if randf() < 0.5 else -1.0)
			if _outside(position + transform.basis.z * FEEL):
				var back: Vector3 = _home - position
				_turn = wrapf(atan2(back.x, back.z) + randf_range(-1.0, 1.0) - rotation.y, -PI, PI)
			return
	position += transform.basis.z * SPEED * delta


func _outside(at: Vector3) -> bool:
	return absf(at.x - _home.x) > area.x or absf(at.z - _home.z) > area.y


func _blocked() -> bool:
	if _outside(position + transform.basis.z * FEEL):
		return true
	var up := Vector3.UP * 0.07
	for side: float in [-0.14, 0.0, 0.14]:
		var from: Vector3 = to_global(Vector3(side, 0, 0)) + up
		var q := PhysicsRayQueryParameters3D.create(from, to_global(Vector3(side, 0, FEEL)) + up, 1 | 4 | Player.PLAYERS_LAYER)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return true
	return false
