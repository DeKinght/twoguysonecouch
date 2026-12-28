extends Node3D
## Babcia Nie Wyrzuca: babcia karmi (siła jak po napoju, dokładka dopiero po chwili), szafa-lawina kładzie tego z przodu i sprząta po sobie,
## siedem kotów liczy się raz, każdy stoi na czymś i da się go dosięgnąć wzrokiem.
## godot --headless --path . --fixed-fps 60 res://tools/preview/granny_check.tscn

var bad: int = 0


func _ready() -> void:
	seed(6)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var house := (load("res://scenes/houses/babcia.tscn") as PackedScene).instantiate() as JobHouse
	house.use_layout(0)
	add_child(house)
	var shell := house.get_node("Shell")
	var me: Player = load("res://scenes/player/player.tscn").instantiate()
	me.name = "1"
	add_child(me)
	me.global_position = Vector3(-2.6, 0.4, -1.8)
	await _wait(1.0)

	var granny := shell.get_node("BabciaFotel") as GrannyChair
	var first: String = granny.interact_text()
	granny.interact()
	await _wait(0.5)
	_ok(first.begins_with("Let her") and me.gear.buff_left() > 0.0, "pierogi dają siłę (%.0f s)" % me.gear.buff_left())
	_ok(granny.interact_text().begins_with("Chat"), "najedzony tylko gada")

	var closet := shell.get_node("SzafaLawina") as AvalancheCloset
	me.global_position = closet.to_global(Vector3(0.0, 0.1, 1.05))
	me.velocity = Vector3.ZERO
	await _wait(0.6)
	closet.interact()
	await _wait(0.3)
	_ok(closet.hits == 1 and me.is_down(), "lawina kładzie tego, kto otworzył")
	_ok(closet.interact_text() == "", "otwartej nie da się otworzyć drugi raz")
	await _wait(2.5)
	var inside: int = 0
	for b in closet._bits:
		if b.global_position.y < 0.2:
			print("       uciekł: ", b.global_position)
		inside += int(b.global_position.y > 0.2 and b.global_position.y < 3.0)
	_ok(closet._bits.size() == AvalancheCloset.COUNT and inside == AvalancheCloset.COUNT, "%d klamotów na podłodze (w domu: %d)" % [closet._bits.size(), inside])
	await _wait(10.0)
	_ok(closet._bits.is_empty() and closet.interact_text() != "", "po chwili szafa znów pełna i zamknięta")

	var cats := shell.get_node("Koty") as CatHunt
	var space := get_world_3d().direct_space_state
	for i in cats.spots.size():
		var at: Vector3 = cats.to_global(cats.spots[i])
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.25, 1)
		var floor_: Dictionary = space.intersect_ray(q)
		var seen: int = 0
		for k in 16:                          # czy z jakiegoś miejsca w zasięgu ręki widać kota
			var a: float = TAU * k / 16.0
			for r: float in [0.8, 1.2, 1.6]:
				var eye := Vector3(at.x + r * cos(a), (0.32 if i != 4 else 0.0) + 1.6, at.z + r * sin(a))
				var to: Vector3 = at + Vector3.UP * 0.15
				if eye.distance_to(to) < 2.4 and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, 1)).is_empty():
					seen += 1
		_ok(not floor_.is_empty() and seen > 0, "kot %d: podparcie %s, widać z %d miejsc" % [i + 1, "brak" if floor_.is_empty() else "%.2f m niżej" % (at.y - (floor_["position"] as Vector3).y), seen])
	for i in cats.spots.size():
		cats.pet(i)
		cats.pet(i)
	_ok(cats.count() == 7, "komplet kotów: %d" % cats.count())
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _ok(good: bool, text: String) -> void:
	bad += int(not good)
	print(("  OK   " if good else "  ŹLE  ") + text)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
