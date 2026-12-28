class_name EmoteUse
extends EmoteFx
## Rekwizyty i dźwięki przy rzeczach w Siedzibie (HqGadget): kubek, gazeta, krople, bąbelki, nutki. Pozy: WorkerEmotes.

const T_SIP: float = 2.7
const T_SIP_END: float = 4.0
const T_TOSS: float = 4.5
const T_PUSH: float = 7.2
const T_RELIEF: float = 9.4

var id: String = ""
var _prop: Node3D
var _held: Dictionary = {}
var _drops: CPUParticles3D
var _toss := Vector3.ZERO


func begin() -> void:
	match id:
		"kubek", "kawa":
			_prop = _make_cup(id == "kawa")
			var h: Dictionary = hand_rest("R")
			var up: Vector3 = h["index"]
			_held = attach(h["bone"], Transform3D(basis_along(up), (h["knuckle"] as Vector3) + (h["palm"] as Vector3) * 0.05 + up * 0.055))
		"tron":
			_prop = _make_paper()
		"mycie", "prysznic":
			_drops = CPUParticles3D.new()
			_drops.amount = 26 if id == "mycie" else 40
			_drops.lifetime = 0.9
			var ball := SphereMesh.new()
			ball.radius = 0.022
			ball.height = 0.044
			ball.radial_segments = 8
			ball.rings = 4
			ball.material = mat(Color(1, 1, 1, 0.55), 0.0, true)
			_drops.mesh = ball
			_drops.gravity = Vector3(0, -0.4, 0)
			_drops.spread = 70.0
			_drops.direction = Vector3.UP
			_drops.initial_velocity_min = 0.15
			_drops.initial_velocity_max = 0.45
			_drops.scale_amount_min = 0.5
			_drops.scale_amount_max = 1.4
			_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			_drops.emission_sphere_radius = 0.09 if id == "mycie" else 0.28
			_drops.emitting = false
			_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_drops)
	if _prop != null:
		add_child(_prop)
		_prop.visible = false


func update(prev: float, t: float) -> void:
	match id:
		"mycie":
			_drops.emitting = t > 0.6 and t < 3.6
			_drops.global_position = model.global_transform * Vector3(0, 0.90, -0.48)
		"prysznic":
			_drops.emitting = t > 0.3 and t < 8.4
			_drops.global_position = model.global_transform * Vector3(0, 0.85, -0.1)
			if t > 5.0 and t < 8.6 and floori(t / 0.55) != floori(prev / 0.55):
				_note(floori(t / 0.55))
			if crossed(prev, t, 5.0):
				play("whistle_tune")
		"kubek":
			_cup_at(t, 0.35, T_TOSS)
			if crossed(prev, t, 1.95) or crossed(prev, t, 2.5) or crossed(prev, t, 3.0):
				play("gulp")
			if crossed(prev, t, 3.4):
				play("aah")
			if crossed(prev, t, T_TOSS):
				play("toss")
		"kawa":
			_cup_at(t, 0.8, 99.0)
			if crossed(prev, t, T_SIP):
				play("sniff")
			if crossed(prev, t, T_SIP + 0.6):
				play("gulp")
			if crossed(prev, t, 4.7):
				play("whistle_hey")
		"tron":
			_prop.visible = t > 1.05 and t < 12.5
			var flutter: float = sin(t * 2.0) * 1.5 + (30.0 * WorkerEmotes.on(t, 4.0, 4.7, 0.2)) + randf_range(-1.0, 1.0) * WorkerEmotes.on(t, T_PUSH, T_RELIEF)
			_prop.global_transform = model.global_transform * Transform3D(Basis.from_euler(Vector3(deg_to_rad(-22.0 + flutter * 0.3), 0, 0)), Vector3(0, 0.90, -0.17))
			(_prop.get_child(1) as Node3D).rotation_degrees.y = -14.0 + flutter
			if crossed(prev, t, 4.1):
				play("bill")
			if crossed(prev, t, T_PUSH + 0.3):
				play("sniff")
			if crossed(prev, t, T_RELIEF - 0.5):
				play("fart")
			if crossed(prev, t, T_RELIEF + 0.2):
				play("aah")
		"siad":
			if crossed(prev, t, 0.6):
				play("exhale")
		"lustro":
			if crossed(prev, t, 4.35):
				play("whistle_hey")


func _cup_at(t: float, from: float, until: float) -> void:
	_prop.visible = t >= from
	if t < until:
		_prop.global_transform = place(_held)
		var level := Basis(Vector3.UP, model.global_rotation.y)   # nie wylewa: kubek trzyma pion, dopóki ktoś nie pije
		_prop.global_basis = _prop.global_basis.slerp(level, 0.8).orthonormalized()
		var tilt: float = WorkerEmotes.on(t, 1.95, 3.2, 0.3) if id == "kubek" else WorkerEmotes.on(t, T_SIP, T_SIP_END, 0.3) * 0.6
		_prop.rotate_object_local(Vector3.RIGHT, tilt * 1.15)
		_toss = _prop.global_position
	else:   # kubek leci łukiem za siebie
		var d: float = t - until
		_prop.global_position = _toss + forward() * 1.5 * d + Vector3.UP * (2.0 * d - 4.6 * d * d)
		_prop.rotate_x(0.25)
		_prop.visible = d < 0.75


func _note(n: int) -> void:
	var l := Label3D.new()
	l.text = "♪" if n % 2 else "♫"
	l.font_size = 96
	l.outline_size = 22
	l.modulate = Color("8fdcff") if n % 2 else Color("ffcb45")
	l.outline_modulate = Color("2b1a10")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.0018
	add_child(l)
	l.global_position = model.global_transform * Vector3(0.3 if n % 2 else -0.3, 1.2, -0.2)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.55, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.chain().tween_callback(l.queue_free)


## Kubek: papierowy z paskiem albo gruby z uchem i kawą. Środek w zerze.
static func _make_cup(coffee: bool) -> Node3D:
	var root := Node3D.new()   # większy niż w życiu, jak dłonie robotnika - inaczej ginie w pięści
	var paint: Color = Color("c8452f") if coffee else Color("fff6e2")
	var side := cylinder(0.0672, 0.152, mat(paint))
	(side.mesh as CylinderMesh).bottom_radius = 0.0672 if coffee else 0.0512
	(side.mesh as CylinderMesh).radial_segments = 22
	root.add_child(side)
	var drink := cylinder(0.0576, 0.0064, mat(Color("4a2a16") if coffee else Color("7fd0ee")))
	drink.position.y = 0.0755
	root.add_child(drink)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.0576
	ring.outer_radius = 0.072
	ring.material = mat(paint.lightened(0.15))
	rim.mesh = ring
	rim.position.y = 0.0755
	root.add_child(rim)
	if coffee:
		var ear := MeshInstance3D.new()
		var loop := TorusMesh.new()
		loop.inner_radius = 0.0288
		loop.outer_radius = 0.0512
		loop.material = mat(paint)
		ear.mesh = loop
		ear.rotation_degrees = Vector3(90, 0, 0)
		ear.position = Vector3(0.083, 0, 0)
		root.add_child(ear)
	else:
		var stripe := cylinder(0.0632, 0.0352, mat(Color("2c8a84")))
		root.add_child(stripe)
	return root


## Rozłożona gazeta: dwie kartki z nagłówkiem, zawias w środku.
static func _make_paper() -> Node3D:
	var root := Node3D.new()
	for s: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.rotation_degrees.y = s * 14.0 * -1.0
		root.add_child(hinge)
		var page := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.27, 0.36, 0.004)
		box.material = mat(Color("efe6d0"))
		page.mesh = box
		page.position.x = s * 0.137
		hinge.add_child(page)
		for face: float in [-1.0, 1.0]:
			var head := Label3D.new()
			head.text = "COUCH TO\nTHE FOURTH FLOOR!" if s > 0.0 else "ELEVATOR'S\nBROKEN AGAIN"
			head.font = UITheme.hud_font(900)
			head.font_size = 44
			head.pixel_size = 0.00072
			head.modulate = Color("2b1a10")
			head.outline_size = 0
			head.position = Vector3(s * 0.137, 0.115, face * 0.0035)
			head.rotation.y = 0.0 if face > 0.0 else PI
			hinge.add_child(head)
			for i in 6:
				var row := MeshInstance3D.new()
				var bar := BoxMesh.new()
				bar.size = Vector3(0.21 - 0.03 * ((i * 7) % 3), 0.010, 0.001)
				bar.material = mat(Color("8d8474"))
				row.mesh = bar
				row.position = Vector3(s * 0.137, 0.045 - i * 0.030, face * 0.0025)
				hinge.add_child(row)
	return root
