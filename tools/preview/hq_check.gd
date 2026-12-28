extends Node
## Siedziba: przejścia (z meblem w rękach), rzeczy do noszenia, interakcje, drzwi biura, kosz, wystające i przenikające modele.
## godot --headless --path . --fixed-fps 60 res://tools/preview/hq_check.tscn

const HALF: float = 0.42     ## tyle od osi drogi musi być wolne [m]
## Drogi między drzwiami [x, z] po podłodze parteru.
const WAYS: Dictionary = {
	"hala -> biuro -> podwórko": [Vector2(6.3, 12.6), Vector2(6.3, 15.4), Vector2(3.4, 15.4)],
	"biuro -> łazienka": [Vector2(6.3, 15.6), Vector2(10.4, 15.6)],
	"łazienka: środek": [Vector2(10.5, 15.4), Vector2(11.7, 14.6), Vector2(10.9, 13.6)],
	"łazienka: kabina": [Vector2(11.7, 15.35), Vector2(12.9, 15.33), Vector2(12.9, 13.95)],
	"biuro: komputer": [Vector2(6.3, 15.6), Vector2(6.2, 17.9)],
	"biuro: kawa": [Vector2(6.0, 16.2), Vector2(5.9, 18.55), Vector2(4.4, 18.6)],
	"garaż: bus -> sklep": [Vector2(7.4, 6.6), Vector2(8.4, 9.88), Vector2(10.3, 9.88)],
	"garaż: sklep -> biuro": [Vector2(8.7, 9.88), Vector2(7.6, 11.2), Vector2(6.4, 13.4)],
}
const ROOMS: Dictionary = {
	"OfficeRoom": AABB(Vector3(2.93, -0.02, 14.46), Vector3(5.94, 5.05, 5.64)),
	"BathRoom": AABB(Vector3(9.23, -0.02, 12.46), Vector3(4.39, 5.05, 4.44)),
	"GarageRoom": AABB(Vector3(0.38, -0.02, 4.66), Vector3(9.04, 9.2, 9.44)),
}

var bad: int = 0
var hq: Node3D


func _ready() -> void:
	TestCompany.open()
	hq = (load("res://scenes/levels/hq.tscn") as PackedScene).instantiate()
	add_child(hq)
	for i in 300:
		await get_tree().physics_frame
	_ways()
	_things()
	_models()
	await _gadgets()
	await _rest()
	print("WYNIK: %s" % ("OK" if bad == 0 else "BŁĘDY: %d" % bad))
	get_tree().quit(bad)


func _ways() -> void:
	var space: PhysicsDirectSpaceState3D = hq.get_world_3d().direct_space_state
	for door: Node in hq.find_children("*", "Door", true, false):
		for cs: Node in door.find_children("*", "CollisionShape3D", true, false):
			(cs as CollisionShape3D).disabled = true
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CylinderShape3D.new()
	body.radius = HALF
	body.height = 1.4
	q.shape = body
	q.collision_mask = 1 | 4
	for way: String in WAYS:
		body.radius = 0.36 if "kabina" in way else HALF   # do kabiny nikt nie wnosi mebli
		var stops: Dictionary = {}
		var pts: Array = WAYS[way]
		for i in pts.size() - 1:
			var n: int = ceili((pts[i] as Vector2).distance_to(pts[i + 1]) / 0.15)
			for k in n + 1:
				var p: Vector2 = (pts[i] as Vector2).lerp(pts[i + 1], float(k) / n)
				q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 0.85, p.y))
				for hit: Dictionary in space.intersect_shape(q, 6):
					var c := hit["collider"] as Node
					if not c is Player:
						stops["%s @ %.1f, %.1f" % [String(c.get("item_name")) if c is Grabbable else String(c.get_parent().name) + "/" + String(c.name), p.x, p.y]] = true
		_check("droga %s%s" % [way, "" if stops.is_empty() else ": " + ", ".join(stops.keys().slice(0, 4))], stops.is_empty())


## Rzecz, która po chwili stoi gdzie indziej, niż ją postawiono, wchodziła w mebel albo wisiała.
func _things() -> void:
	var all: Array[Node] = get_tree().get_nodes_in_group("home_things")
	var moved: PackedStringArray = []
	var awake: int = 0
	for node: Node in all:
		var it := node as Grabbable
		var d: float = it.global_position.distance_to((it.get_meta("home") as Transform3D).origin)
		if d > 0.17:
			moved.append("%s/%s %.2f m" % [it.get_parent().name, it.item_name, d])
		awake += 0 if it.sleeping else 1
	_check("rzeczy do noszenia: %d, uciekło: %s" % [all.size(), moved], moved.is_empty() and all.size() > 40)
	_check("wszystko śpi (cienie za darmo), nie śpi: %d" % awake, awake == 0)
	_check("bus i wózek śpią", (hq.get_node("Van") as Van).sleeping and (hq.get_node("Forklift") as Van).sleeping)


## Modele wystrojów: nic nie wystaje poza pokój i duże meble nie wchodzą w siebie.
func _models() -> void:
	for room: String in ROOMS:
		var box: AABB = ROOMS[room]
		var parts: Array = []
		var out: PackedStringArray = []
		var name_of: Dictionary = {}
		for node: Node in hq.get_node(room).get_children():
			if node is Node3D and node.scene_file_path != "" and not node is Grabbable:
				var file: String = node.scene_file_path.get_file().get_basename()
				var b: AABB = (node as Node3D).transform * GearFx.mesh_bounds(node as Node3D)
				if not box.encloses(b) and not file.ends_with("_podloga"):
					out.append("%s %.2v..%.2v" % [file, b.position, b.end])
				if not (file.ends_with("_sciany") or file.ends_with("_podloga") or file.ends_with("_sufit") or file == "rower" or file.begins_with("lampki") or file == "dywan" or file == "dywanik"):
					var core: AABB = b.grow(-0.03)
					if core.size.x > 0.0 and core.size.y > 0.0 and core.size.z > 0.0:   # cieńsze niż 6 cm i tak w nic nie wejdą na 3 cm
						parts.append([file, core])
					name_of[file] = true
		var clash: PackedStringArray = []
		for i in parts.size():
			for j in range(i + 1, parts.size()):
				var both: AABB = (parts[i][1] as AABB).intersection(parts[j][1])
				if "%s|%s" % [parts[i][0], parts[j][0]] in ["wentylator_trzon|wentylator", "szafka_segregatory|akwarium_kula", "kabina|sedes", "kabina|papier_uchwyt"]:
					continue   # tak ma być
				if both.size.x > 0.03 and both.size.y > 0.03 and both.size.z > 0.03:
					clash.append("%s x %s %.2v" % [parts[i][0], parts[j][0], both.size])
		_check("%s: wystaje %s" % [room, out], out.is_empty())
		_check("%s: nachodzą na siebie %s" % [room, clash], clash.is_empty())


func _gadgets() -> void:
	var me: Player = Net.get_player(1)
	var seen: Dictionary = {}
	for room: String in ROOMS:
		for node: Node in hq.get_node(room).get_children():
			var g := node as HqGadget
			if g == null:
				continue
			me.global_position = g.global_position + g.global_basis.z * 1.0 - Vector3(0, g.global_position.y - 0.05, 0)
			await _sec(0.2)
			if me.emotes.is_playing():
				me.request_emote("")
			g.interact()
			await _sec(0.7)
			var act: String = HqGadget.KINDS[g.kind].get("act", "")
			var ok: bool = g.on and (act == "" or me.emotes.current == act)
			var free: bool = not me.test_move(me.global_transform, Vector3(0, 0.02, 0)) if act != "" else true
			if not ok or not free:
				_check("%s w %s: działa %s, emotka '%s', wolne miejsce %s" % [g.kind, room, g.on, me.emotes.current, free], false)
			seen[g.kind] = true
			if me.emotes.is_playing():
				me.request_emote("")
			await _sec(0.3)
	_check("interakcje: %d rodzajów z %d" % [seen.size(), HqGadget.KINDS.size()], seen.size() == HqGadget.KINDS.size())


func _rest() -> void:
	var pc := hq.get_node("Computer") as JobComputer
	_check("drzwi biura zamknięte bez zlecenia: %s" % pc.front_door.interact_text(), pc.front_door != null and pc.front_door.locked_reason != "")
	pc.front_door.is_open = true
	pc.accepted_job = "x"
	_check("otwarte drzwi blokują koniec: %s" % pc.finish_blocker(), "office door" in pc.finish_blocker())
	pc.accepted_job = ""
	pc.front_door.is_open = false
	# Kosz.
	var room := hq.get_node("GarageRoom") as GarageRoom
	var ball: Grabbable = get_tree().get_nodes_in_group("home_things").filter(func(n: Node) -> bool: return (n as Grabbable).item_name == "Basketball")[0]
	ball.sleeping = false
	ball.global_position = room.to_global(GarageRoom.HOOP) + Vector3.UP * 0.7
	ball.linear_velocity = Vector3.ZERO
	await _sec(1.2)
	_check("piłka przez obręcz = %d pkt" % room._hits, room._hits >= 2)
	ball.global_position = Vector3(-60, 1, 0)
	RoomDecor.bring_home(get_tree(), hq._at_hq)
	_check("rzecz wywieziona w miasto wraca", ball.global_position.distance_to((ball.get_meta("home") as Transform3D).origin) < 0.2)


func _check(what: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + what)
	bad += 0 if ok else 1


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout
