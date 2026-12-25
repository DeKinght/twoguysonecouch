extends Node3D
## Czy zabawkami w domach ze zleceń da się bawić: do każdej musi być widać i sięgać z miejsca, w którym gracz się mieści, a użycie
## nie może nic zepsuć (dźwięk, lampy, ruch). godot --headless --path . --fixed-fps 60 res://tools/preview/house_toy_check.tscn -- <dom> [dom...]

func _ready() -> void:
	var bad: int = 0
	var lawn := StaticBody3D.new()           # ziemia wokół domu: zabawki stoją też w ogrodzie
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 0.4, 80)
	cs.shape = box
	cs.position.y = -0.201
	lawn.add_child(cs)
	add_child(lawn)
	for which: String in OS.get_cmdline_user_args():
		var house := (load("res://scenes/houses/%s.tscn" % which) as PackedScene).instantiate() as JobHouse
		house.use_layout(0)
		add_child(house)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var items: Array = []
		for s: ItemSlot in JobHouse.slots_in(house.layout):
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			items.append(it)
		house.spawn_items({"items": items})
		for i in 5:
			await get_tree().physics_frame
		var toys: Array = house.find_children("*", "HouseToy", true, false)
		var kinds: Dictionary = {}
		for t: HouseToy in toys:
			var name_: String = "%s/%s (%s)" % [which, t.name, t.kind]
			if not HouseToy.KINDS.has(t.kind):
				print("BŁĄD %s: nieznany rodzaj" % name_)
				bad += 1
				continue
			kinds[t.kind] = int(kinds.get(t.kind, 0)) + 1
			var snd: String = HouseToy.KINDS[t.kind]["sound"][0]
			if not (ResourceLoader.exists("res://assets/audio/%s.wav" % snd) or ResourceLoader.exists("res://assets/audio/%s.ogg" % snd)):
				print("BŁĄD %s: brak dźwięku %s" % [name_, snd])
				bad += 1
			for id: String in t.lamps:
				if t.get_parent().get_node_or_null(id) == null:
					print("BŁĄD %s: brak lampy %s" % [name_, id])
					bad += 1
			if not _reachable(t):
				print("NIEDOSTĘPNE %s przy %s" % [name_, t.position])
				bad += 1
			t.interact()
			if t.interact_text() != "":
				print("BŁĄD %s: nie reaguje" % name_)
				bad += 1
		for i in 60 * 9:
			await get_tree().process_frame
		for t: HouseToy in toys:
			if t.interact_text() == "":
				print("BŁĄD %s/%s: nie wraca do gotowości" % [which, t.name])
				bad += 1
		print("%s: %d zabawek, rodzajów %d: %s" % [which, toys.size(), kinds.size(), ", ".join(kinds.keys())])
		house.queue_free()
		await get_tree().process_frame
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit()


## Gracz (kapsuła) stoi gdzieś w promieniu 2,4 m, a promień z oczu trafia najpierw w zabawkę.
func _reachable(t: HouseToy) -> bool:
	var space := get_world_3d().direct_space_state
	var target: Vector3 = (t.get_child(0) as Node3D).global_position
	for r: float in [0.7, 1.0, 1.4, 1.9]:
		for k in 12:
			var a: float = TAU * k / 12.0
			var side := Vector3(sin(a), 0, cos(a))
			var top: Vector3 = target + side * r
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 3.5, 1))
			if down.is_empty():
				continue
			var feet: Vector3 = down["position"]
			var q := PhysicsShapeQueryParameters3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.3
			cap.height = 1.5
			q.shape = cap
			q.transform = Transform3D(Basis(), feet + Vector3.UP * 0.85)
			q.collision_mask = 1 | 4
			if not space.intersect_shape(q, 1).is_empty():
				continue
			var eye: Vector3 = feet + Vector3.UP * 1.6
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + (target - eye).normalized() * 2.6, 1 | 4 | Door.INTERACT_LAYER))
			if not hit.is_empty() and hit["collider"] == t:
				return true
	return false
