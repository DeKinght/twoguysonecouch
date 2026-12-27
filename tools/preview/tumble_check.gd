extends "res://tools/preview/nudge_check.gd"
## Przewracanie w domach ze zleceń: gracz pada w losowych miejscach (też tuż przy ścianach i meblach). Ciało nie może przejść
## przez mur, a po wstaniu gracz ma stać w wolnym miejscu. tumble_check.tscn [-- dom ...] (bez nazw: kilka domów).

const HOUSES: Array[String] = ["willa", "babcia", "winda", "stary_dwor", "mikro"]
const FALLS: int = 14


func _run() -> void:
	seed(7)
	me = _player(1)
	_block(Vector3(300, 1, 300), Vector3(0, -0.5, 0))
	var list: Array = Array(OS.get_cmdline_user_args())
	for house: String in (list if not list.is_empty() else HOUSES):
		await _house(house)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(bad)


func _house(house: String) -> void:
	var h: Node3D = (load("res://scenes/houses/%s.tscn" % house) as PackedScene).instantiate()
	add_child(h)
	await _frames(4)
	var spots: Array[Vector3] = _spots(h)
	if spots.is_empty():
		h.queue_free()
		return
	var through: Array[String] = []
	var stuck: Array[String] = []
	for k in FALLS:
		var at: Vector3 = spots.pick_random()
		me.global_position = at
		me.velocity = Vector3.ZERO
		await _frames(6)
		me.knock_down(Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(4.0, 16.0) + Vector3.UP * randf_range(0.5, 3.0), 1.2)
		await _frames(2)
		var last: Vector3 = me._ragdoll().pelvis_position()
		for i in 400:
			await get_tree().physics_frame
			if not me.is_down():
				break
			var hip: Vector3 = me._ragdoll().pelvis_position()
			if me._ragdoll().is_simulating() and hip.distance_to(last) < 1.0 and _wall_between(last, hip):
				through.append("%.1v -> %.1v" % [last, hip])
				break
			last = hip
		for i in 200:
			if not me.is_down():
				break
			await get_tree().physics_frame
		await _frames(20)
		if _inside(me.global_position) or me.global_position.y < -0.3 or me.is_down():
			stuck.append("%.1v (z %.1v)" % [me.global_position, at])
	_check("%s: %d upadków, ciało przeszło przez mur %s, źle wstał %s" % [house, FALLS, str(through), str(stuck)], through.is_empty() and stuck.is_empty())
	h.queue_free()
	await _frames(4)


func _wall_between(a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) < 0.005:
		return false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	return not hit.is_empty() and hit["collider"] is StaticBody3D and not hit["collider"] is AnimatableBody3D


## Kapsuła gracza tkwi w murze albo w stałym meblu.
func _inside(feet: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.2
	shape.height = 0.9
	q.shape = shape
	q.transform.origin = feet + Vector3.UP * 0.6
	q.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Wolne miejsca w środku domu (nad głową jest sufit), na każdym piętrze.
func _spots(h: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for ix in range(-40, 41):
		for iz in range(-40, 41):
			for y: float in [1.0, 4.0, 7.0]:
				var p := Vector3(ix * 0.4, y, iz * 0.4) + h.global_position
				var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 1.6, 1))
				if down.is_empty() or (down["normal"] as Vector3).y < 0.9 or space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 3.5, 1)).is_empty():
					continue
				var feet: Vector3 = down["position"] + Vector3.UP * 0.03
				if me._space_free(feet):
					out.append(feet)
	return out
