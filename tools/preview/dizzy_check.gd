extends "res://tools/preview/ragdoll_dump.gd"
## Gwiazdki i skowronki nad powalonym (DizzyStars): pojawiają się po upadku, idą za głową, ćwierkają na szynie Voices, znikają po wstaniu.
## godot --headless --path . --fixed-fps 60 res://tools/preview/dizzy_check.tscn
## Z oknem i katalogiem po "--" zapisuje też klatki (z boku i z oczu powalonego): --resolution 640x360 ... -- <katalog> [przod tyl lewo przechodnie]

var _dir: String = ""
var _bad: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_dir = args[0] if not args.is_empty() else ""
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80), self)
	_scenery()
	seed(5)
	RenderingServer.render_loop_enabled = false  # rysujemy tylko zapisywane klatki
	var which: Array = Array(args.slice(1))
	if which.is_empty():
		which = ["przod", "tyl", "lewo", "przechodnie"]
	var falls: Array = which.filter(func(n: String) -> bool: return FALLS.has(n))
	if not falls.is_empty():
		await _player(falls)
	if "przechodnie" in which:
		await _pedestrian()
	print("WYNIK: ", "OK" if _bad == 0 else "%d ŹLE" % _bad)
	get_tree().quit(mini(_bad, 1))


func _check(ok: bool, what: String) -> void:
	_bad += int(not ok)
	print("OK   " if ok else "ŹLE  ", what)


func _player(falls: Array) -> void:
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.name = "1"
	add_child(p)
	p.global_position = Vector3(0, 0.05, 0)
	await _frames(20)
	for hud: Node in p.find_children("*", "CanvasLayer", true, false):
		(hud as CanvasLayer).visible = false
	for fall: String in falls:
		var side := Camera3D.new()
		side.fov = 40
		add_child(side)
		p.camera.make_current()
		p.knock_down(FALLS[fall][1], 2.5, FALLS[fall][2])
		await _frames(2)
		var rag: Ragdoll = p.get_ragdoll()
		var d: DizzyStars = rag._dizzy
		_check(d != null and not d._stars.visible, "%s: w locie jeszcze bez gwiazdek" % fall)
		await _frames(60)
		_check(d._stars.visible and d.global_position.distance_to(p.camera.global_position) < 0.1, "%s: własne gwiazdki krążą przed kamerą" % fall)
		_check(d._birds.playing and d._birds.bus == &"Voices", "%s: skowronki ćwierkają (szyna %s)" % [fall, d._birds.bus])
		for i in 3:
			await _frames(7)
			await _shot("%s_oczy_%d" % [fall, i])
		p.get_model().set_render_layers(1)
		side.make_current()
		for i in 3:
			var at: Vector3 = rag.pelvis_position()
			side.look_at_from_position(at + Vector3(1.4, 1.5, 1.7), at + Vector3(0, 0.1, 0))
			await _frames(7)
			await _shot("%s_bok_%d" % [fall, i])
		var gap: float = d.global_position.distance_to(rag.visual_transform("head").origin)
		var speed: float = rag.body("head").linear_velocity.length()  # tocząca się głowa trochę wyprzedza pierścień
		_check(gap < 0.05 + speed * 0.1, "%s: z boku pierścień przy głowie (%.2f m, głowa %.1f m/s)" % [fall, gap, speed])
		while p.is_down():
			await get_tree().physics_frame
		await _frames(25)
		_check(not is_instance_valid(d), "%s: po wstaniu gwiazdek nie ma" % fall)
		await _frames(90)
		side.free()
	# Przewrócenie i natychmiastowe sprzątnięcie (np. wyjście z gry) - nic nie zostaje.
	p.knock_down(Vector3(0, 1, 3), 2.0, 1.0)
	await _frames(50)
	var last: DizzyStars = p.get_ragdoll()._dizzy
	p.get_ragdoll().clear()
	await _frames(1)
	_check(not is_instance_valid(last), "clear(): gwiazdki znikają od razu")
	p.free()


func _pedestrian() -> void:
	for kind in Pedestrian.VARIANTS.size():
		var holder := Node3D.new()
		add_child(holder)
		holder.position = Vector3(kind * 1.7 - 3.0, 0.03, 0)
		var visual: Node3D = Pedestrian.make_visual(kind)
		holder.add_child(visual)
		var sk := visual.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var rag := Ragdoll.new()
		rag.character = holder
		var v: Dictionary = Pedestrian.VARIANTS[kind]
		rag.mass_scale = Pedestrian.RAG_MASS_SCALE * float(v["mass"])
		rag.girth = v.get("rag_girth", {})
		rag.belly = float(v.get("rag_belly", 0.0))
		rag.bone_map = func(n: String) -> String: return CharacterModel.MIXAMO_BONES.get(n, n)
		sk.add_child(rag)
		await get_tree().process_frame
		rag.start(Vector3.ZERO, Vector3(0, 1, 3 if kind % 2 else -3), Vector3.FORWARD, 1.1)
		holder.set_meta("rag", rag)
	var cam := Camera3D.new()
	cam.fov = 60
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(cam)
	cam.look_at_from_position(Vector3(Pedestrian.VARIANTS.size() * 0.85 - 3.0, 9.0, 15.0), Vector3(Pedestrian.VARIANTS.size() * 0.85 - 3.0, 0, 0))
	cam.make_current()
	await _frames(100)
	var with: int = 0
	for n: Node in get_children():
		if n.has_meta("rag"):
			var rag: Ragdoll = n.get_meta("rag")
			with += int(rag._dizzy._stars.visible and rag._dizzy.global_position.distance_to(rag.visual_transform("head").origin) < 0.1)
	_check(with == Pedestrian.VARIANTS.size(), "przechodnie z gwiazdkami: %d z %d" % [with, Pedestrian.VARIANTS.size()])
	await _shot("przechodnie")


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(n: String) -> void:
	if _dir == "":
		return
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(n + ".png"))
	RenderingServer.render_loop_enabled = false


func _scenery() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(80, 80)
	add_child(floor_mesh)
