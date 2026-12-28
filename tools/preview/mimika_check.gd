extends Node3D
## Test mimiki (PedFace): siatka z położeniem spoczynkowym, mruganie, miny z charakteru, tonu, gestu i stanu.
## godot --headless --path . res://tools/preview/mimika_check.tscn

var _errors: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("BŁĄD: ", what)


func _ped(want: int, k: int, at: Vector3, temper: String = "") -> Pedestrian:
	var id: int = 1 + k * 1000
	while Pedestrian.variant_for(id) != want or (temper != "" and PedSocial.temper_for(id, want) != temper):
		id += 1
	var p := Pedestrian.new()
	p.id = id
	add_child(p)
	p.global_position = at
	p.gesture = ""
	return p


func _live(peds: Array, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		await get_tree().process_frame
		var dt: float = get_process_delta_time()
		t += dt
		for p: Pedestrian in peds:
			if p.state != Pedestrian.DOWN:
				p._update_anim(0.0, p.state, dt)


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	add_child(floor_body)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.5, 6)
	cam.make_current()

	var peds: Array = []
	for v in PedLook.NAMES.size():
		var who: String = PedLook.NAMES[v]
		_check(PedFace.DATA.has(who), who + ": brak danych twarzy")
		var scene: Node = (load(Pedestrian.VARIANTS[v]["scene"]) as PackedScene).instantiate()
		var was: ArrayMesh = PedFace.skins(scene)[0].mesh
		var t0: int = Time.get_ticks_usec()
		var p: Pedestrian = _ped(v, v, Vector3(v % 8 - 3.5, 0, -float(v / 8)))
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		peds.append(p)
		var mesh: ArrayMesh = p.face._skins[0].mesh
		var a: Array = mesh.surface_get_arrays(0)
		var b: Array = was.surface_get_arrays(0)
		_check(a[Mesh.ARRAY_VERTEX] == b[Mesh.ARRAY_VERTEX] and a[Mesh.ARRAY_INDEX] == b[Mesh.ARRAY_INDEX], who + ": inna siatka niż w pliku")
		_check(a[Mesh.ARRAY_BONES] == b[Mesh.ARRAY_BONES], who + ": inne kości")
		_check((a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).size() == (b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 3, who + ": brak położenia spoczynkowego")
		var la: Array = RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", [])
		var lb: Array = RenderingServer.mesh_get_surface(was.get_rid(), 0).get("lods", [])
		_check(la.size() == lb.size(), "%s: poziomów LOD %d zamiast %d" % [who, la.size(), lb.size()])
		var m := p.face._skins[0].get_active_material(0) as ShaderMaterial
		_check(m.get_shader_parameter("to_head") != null, who + ": nie wiadomo, gdzie jest głowa")
		print("%-12s %5.1f ms, oczy: %s" % [who, ms, PedFace.DATA[who].has("x")])
		scene.free()

	# Każdy mruga, ale nikt nie stoi z zamkniętymi oczami.
	var shut: Array = []
	var open: Array = []
	shut.resize(peds.size())
	open.resize(peds.size())
	shut.fill(0)
	open.fill(0)
	var t: float = 0.0
	while t < 12.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		for i in peds.size():
			var lid: float = (peds[i] as Pedestrian).face._sent.x
			shut[i] += int(lid > 0.85)
			open[i] += int(lid < 0.5)
	for i in peds.size():
		_check(shut[i] > 3, PedLook.NAMES[i] + ": nie mruga")
		_check(open[i] > shut[i] * 6, "%s: za długo ma zamknięte oczy (%d / %d klatek)" % [PedLook.NAMES[i], shut[i], open[i]])

	# Charakter widać na co dzień, ton i gest na chwilę, a po awanturze jeszcze się boczy.
	var merry: Pedestrian = _ped(PedLook.NAMES.find("nerd"), 40, Vector3(0, 0, 2), "wesoly")
	var coward: Pedestrian = _ped(PedLook.NAMES.find("nerd"), 41, Vector3(1, 0, 2), "tchorz")
	var all: Array = [merry, coward]
	await _live(all, 1.5)
	_check(merry.face._sent.y > 0.35, "wesoły się nie uśmiecha: %.2f" % merry.face._sent.y)
	_check(coward.face._sent.z > 0.35, "tchórz nie ma zmartwionych brwi: %.2f" % coward.face._sent.z)
	merry.face.say("angry", 3.0)
	await _live(all, 1.0)
	_check(merry.face._sent.y < -0.6 and merry.face._sent.z < -0.7, "nie zezłościł się: %s" % merry.face._sent)
	_check(merry.face._sent_talk > 0.0, "nie rusza ustami, kiedy mówi")
	await _live(all, 3.5)
	_check(merry.face._sent.z < -0.2, "od razu mu przeszło: %s" % merry.face._sent)
	_check(merry.face._sent_talk == 0.0, "nadal rusza ustami")
	merry.face.say("happy", 3.0)
	coward.gesture = "fist"
	await _live(all, 1.0)
	_check(merry.face._sent.y > 0.8, "nie ucieszył się: %s" % merry.face._sent)
	_check(coward.face._sent.z < -0.7, "grozi pięścią bez złości: %s" % coward.face._sent)
	coward.gesture = ""

	# Nastrój klienta.
	_check(PedFace.of_mood(95.0).x > 0.9 and PedFace.of_mood(10.0).y < -0.9 and absf(PedFace.of_mood(55.0).x) < 0.2, "nastrój klienta: złe miny")

	# Znokautowany ma zamknięte oczy, śpiący w łóżku też; z daleka nic się nie liczy.
	merry.knock(Vector3.ZERO, Vector3(0, 0.3, -2.5), 1.05)
	await _live(all, 1.0)
	_check(merry.state == Pedestrian.DOWN and merry.face._sent.x > 0.9, "leży z otwartymi oczami: %s" % merry.face._sent)
	var bed := Node3D.new()
	add_child(bed)
	coward.rest(bed)
	await _live(all, 1.0)
	_check(coward.face._sent.x > 0.95, "śpi z otwartymi oczami: %s" % coward.face._sent)
	coward.rest(null)
	await _live(all, 1.5)
	_check(coward.face._sent.x < 0.9 or coward.face._blink_t < 0.3, "obudzony nie otworzył oczu")
	cam.position = Vector3(0, 1.5, 40)
	await _live(all, 0.5)
	var last: Vector4 = coward.face._sent
	coward.face.say("angry", 3.0)
	await _live(all, 1.0)
	_check(coward.face._sent == last, "liczy miny, których nie widać")
	cam.position = Vector3(0, 1.5, 6)

	var t1: int = Time.get_ticks_usec()
	for k in 200:
		for p: Pedestrian in peds:
			p.face._process(0.016)
	print("16 twarzy z bliska: %.3f ms na klatkę" % ((Time.get_ticks_usec() - t1) / 200000.0))
	print("BŁĘDÓW: ", _errors)
	get_tree().quit(1 if _errors > 0 else 0)
