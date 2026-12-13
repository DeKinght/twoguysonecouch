class_name LootModels
extends RefCounted
## Modele drobnych łupów (LootCatalog) składane w kodzie z prostych brył - w stylu mebli
## Kenney (płaskie kolory, lekko kreskówkowe proporcje: trochę większe niż w rzeczywistości,
## żeby dało się je zauważyć i złapać).
##
## scene(kind) daje PackedScene dla Grabbable.model (kolizja i środek liczą się z wymiarów),
## build(kind) - sam węzeł (np. do podglądu), size(kind) - wymiary [m].
## Przód modelu w stronę +Z, podstawa w y = 0.

static var _scenes: Dictionary = {}
static var _sizes: Dictionary = {}
static var _mats: Dictionary = {}
static var _tex: Dictionary = {}


static func scene(kind: String) -> PackedScene:
	if not _scenes.has(kind):
		var root: Node3D = build(kind)
		_own(root, root)
		var packed := PackedScene.new()
		packed.pack(root)
		root.free()
		_scenes[kind] = packed
	return _scenes[kind]


static func size(kind: String) -> Vector3:
	if not _sizes.has(kind):
		var root: Node3D = build(kind)
		var box := AABB()
		var first: bool = true
		for mi: MeshInstance3D in _meshes(root):
			var b: AABB = _to_root(mi, root) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		root.free()
		_sizes[kind] = box.size
	return _sizes[kind]


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Loot_" + kind
	match kind:
		"cash":
			_cash(root)
		"envelope":
			_envelope(root)
		"watch":
			_watch(root)
		"phone":
			_phone(root)
		"jewelry":
			_jewelry(root)
		"console":
			_console(root)
		"whisky":
			_whisky(root)
		"piggy":
			_piggy(root)
		_:
			_box(root, Vector3(0.15, 0.1, 0.15), Vector3(0, 0.05, 0), _mat(Color(0.8, 0.2, 0.8)))
	return root


# --- Modele ------------------------------------------------------------------------------------

## Plik stówek w banderoli + jedna luźna na wierzchu.
static func _cash(root: Node3D) -> void:
	var w: float = 0.19
	var d: float = 0.095
	var h: float = 0.042
	_box(root, Vector3(w, h, d), Vector3(0, h * 0.5, 0), _mat(Color(0.8, 0.86, 0.74), 0.9))
	_note(root, Vector2(w, d), Transform3D(Basis.IDENTITY, Vector3(0, h + 0.0012, 0)))
	_note(root, Vector2(w, d), Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.0012, 0)))
	_box(root, Vector3(0.036, h + 0.006, d + 0.006), Vector3(-0.02, h * 0.5, 0), _mat(Color(0.86, 0.7, 0.45), 0.8))
	_note(root, Vector2(w, d), Transform3D(Basis(Vector3.UP, 0.28), Vector3(0.012, h + 0.008, 0.004)))


## Szara koperta, z której wystają banknoty.
static func _envelope(root: Node3D) -> void:
	var paper: StandardMaterial3D = _mat(Color(0.8, 0.66, 0.46), 0.95)
	_box(root, Vector3(0.24, 0.014, 0.125), Vector3(0, 0.007, 0), paper)
	# Klapka: trójkąt na wierzchu (lekko ciemniejszy), czubkiem do środka.
	var flap := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.125, 0.07, 0.002)
	flap.mesh = prism
	flap.material_override = _mat(Color(0.72, 0.58, 0.4), 0.95)
	flap.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5),
			Vector3(0.085, 0.0152, 0))
	root.add_child(flap)
	# Banknoty wysunięte z otwartego końca.
	_box(root, Vector3(0.12, 0.008, 0.1), Vector3(-0.1, 0.007, 0.004), _mat(Color(0.8, 0.86, 0.74), 0.9))
	_note(root, Vector2(0.12, 0.1), Transform3D(Basis(Vector3.UP, 0.06), Vector3(-0.1, 0.0115, 0.004)))


## Złoty zegarek w otwartym etui.
static func _watch(root: Node3D) -> void:
	var velvet: StandardMaterial3D = _mat(Color(0.12, 0.15, 0.36), 0.95)
	var cream: StandardMaterial3D = _mat(Color(0.95, 0.92, 0.84), 0.9)
	var gold: StandardMaterial3D = _mat(Color(0.95, 0.74, 0.28), 0.3, 1.0)
	var w: float = 0.13
	var d: float = 0.1
	_box(root, Vector3(w, 0.048, d), Vector3(0, 0.024, 0), velvet)
	_box(root, Vector3(w - 0.016, 0.006, d - 0.016), Vector3(0, 0.049, 0), cream)
	# Wieczko odchylone do tyłu na zawiasie przy tylnej krawędzi.
	var hinge := Node3D.new()
	hinge.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-100.0)), Vector3(0, 0.048, -d * 0.5))
	root.add_child(hinge)
	_box(hinge, Vector3(w, 0.014, d), Vector3(0, 0.007, d * 0.5), velvet)
	_box(hinge, Vector3(w - 0.016, 0.002, d - 0.016), Vector3(0, -0.001, d * 0.5), cream)
	# Zegarek: koperta, tarcza, wskazówki i pasek.
	var y: float = 0.052
	_box(root, Vector3(0.026, 0.006, 0.092), Vector3(0, y + 0.003, 0), _mat(Color(0.36, 0.2, 0.1), 0.7))
	_cyl(root, 0.03, 0.012, Vector3(0, y + 0.008, 0), gold)
	_cyl(root, 0.025, 0.002, Vector3(0, y + 0.0145, 0), _mat(Color(0.98, 0.97, 0.93), 0.5))
	var ink: StandardMaterial3D = _mat(Color(0.08, 0.08, 0.1), 0.6)
	_box(root, Vector3(0.003, 0.0015, 0.018), Vector3(0, y + 0.0158, -0.008), ink)
	var hour := _box(root, Vector3(0.003, 0.0015, 0.013), Vector3(0.005, y + 0.0162, 0.003), ink)
	hour.rotation.y = 2.2
	_cyl(root, 0.004, 0.006, Vector3(0, y + 0.008, -0.033), gold)  # koronka


## Smartfon ekranem do góry (ekran świeci: zablokowany, godzina).
static func _phone(root: Node3D) -> void:
	_box(root, Vector3(0.085, 0.012, 0.17), Vector3(0, 0.006, 0), _mat(Color(0.07, 0.07, 0.08), 0.3, 0.4))
	var screen := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.076, 0.158)
	screen.mesh = quad
	var m := StandardMaterial3D.new()
	m.albedo_texture = _phone_texture()
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.7
	m.roughness = 0.15
	screen.material_override = m
	screen.position = Vector3(0, 0.0122, 0)
	root.add_child(screen)
	# Aparat z tyłu (od spodu).
	_box(root, Vector3(0.03, 0.004, 0.03), Vector3(-0.018, -0.001, -0.058), _mat(Color(0.12, 0.12, 0.14), 0.3, 0.5))


## Drewniana szkatułka z uchylonym wieczkiem - w środku perły, złoty łańcuszek i pierścionek.
static func _jewelry(root: Node3D) -> void:
	var wood: StandardMaterial3D = _mat(Color(0.42, 0.18, 0.1), 0.45)
	var gold: StandardMaterial3D = _mat(Color(0.95, 0.74, 0.28), 0.3, 1.0)
	var velvet: StandardMaterial3D = _mat(Color(0.62, 0.08, 0.14), 0.95)
	var w: float = 0.22
	var d: float = 0.15
	var h: float = 0.08
	_box(root, Vector3(w, h, d), Vector3(0, h * 0.5, 0), wood)
	_box(root, Vector3(w - 0.02, 0.004, d - 0.02), Vector3(0, h + 0.001, 0), velvet)
	for z: float in [-d * 0.5, d * 0.5]:
		_box(root, Vector3(w + 0.004, 0.008, 0.008), Vector3(0, h - 0.004, z), gold)
	_box(root, Vector3(0.02, 0.016, 0.006), Vector3(0, h - 0.016, d * 0.5 + 0.003), gold)  # zamek
	var hinge := Node3D.new()
	hinge.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-62.0)), Vector3(0, h, -d * 0.5))
	root.add_child(hinge)
	_box(hinge, Vector3(w, 0.03, d), Vector3(0, 0.015, d * 0.5), wood)
	_box(hinge, Vector3(w + 0.004, 0.008, 0.008), Vector3(0, 0.026, d), gold)
	_box(hinge, Vector3(w - 0.02, 0.003, d - 0.02), Vector3(0, -0.0005, d * 0.5), velvet)
	# Perły: łuk na aksamicie.
	var pearl: StandardMaterial3D = _mat(Color(0.97, 0.95, 0.9), 0.25, 0.1)
	for i in 13:
		var a: float = PI * (0.15 + 0.7 * i / 12.0)
		_ball(root, 0.0085, Vector3(-0.03 + cos(a) * 0.065, h + 0.009, 0.01 - sin(a) * 0.045), pearl)
	# Złoty łańcuszek przewieszony przez przednią krawędź.
	for i in 9:
		_ball(root, 0.0055, Vector3(0.04 + i * 0.008, h + 0.006 - maxf(0.0, i - 5) * 0.012,
				d * 0.5 - 0.02 + maxf(0.0, i - 4) * 0.006), gold)
	# Pierścionek z oczkiem.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.009
	torus.outer_radius = 0.014
	ring.mesh = torus
	ring.material_override = gold
	ring.position = Vector3(0.06, h + 0.005, -0.03)
	root.add_child(ring)
	_ball(root, 0.0075, Vector3(0.06, h + 0.012, -0.044), _mat(Color(0.35, 0.85, 1.0), 0.1, 0.2, 0.6))


## Konsola (bez marki) z padem na wierzchu.
static func _console(root: Node3D) -> void:
	var w: float = 0.3
	var d: float = 0.24
	var h: float = 0.065
	_box(root, Vector3(w, h, d), Vector3(0, h * 0.5, 0), _mat(Color(0.07, 0.07, 0.08), 0.45))
	_box(root, Vector3(w - 0.02, 0.006, d - 0.02), Vector3(0, h + 0.003, 0), _mat(Color(0.94, 0.94, 0.95), 0.35))
	_box(root, Vector3(0.18, 0.006, 0.004), Vector3(0.02, h * 0.55, d * 0.5 + 0.001), _mat(Color(0.25, 0.6, 1.0), 0.3, 0.0, 2.2))
	_box(root, Vector3(0.014, 0.008, 0.004), Vector3(-0.115, h * 0.55, d * 0.5 + 0.001), _mat(Color(0.85, 0.85, 0.9), 0.4))
	var vent: StandardMaterial3D = _mat(Color(0.02, 0.02, 0.02), 0.8)
	for i in 6:
		_box(root, Vector3(0.006, h * 0.6, 0.004), Vector3(-0.1 + i * 0.04, h * 0.5, -d * 0.5 - 0.001), vent)
	# Pad leży na konsoli, lekko obrócony.
	var pad := Node3D.new()
	pad.transform = Transform3D(Basis(Vector3.UP, 0.35), Vector3(-0.02, h + 0.006, 0.01))
	root.add_child(pad)
	var dark: StandardMaterial3D = _mat(Color(0.16, 0.16, 0.18), 0.5)
	_box(pad, Vector3(0.12, 0.026, 0.058), Vector3(0, 0.017, -0.008), dark)
	for x: float in [-0.052, 0.052]:
		var grip := _ball(pad, 0.026, Vector3(x, 0.016, 0.016), dark)
		grip.scale = Vector3(1.0, 0.62, 1.35)
	var black: StandardMaterial3D = _mat(Color(0.03, 0.03, 0.03), 0.6)
	for x: float in [-0.022, 0.022]:
		_cyl(pad, 0.009, 0.012, Vector3(x, 0.034, 0.004), black)
	var colors: Array = [Color(0.9, 0.2, 0.2), Color(0.2, 0.8, 0.3), Color(0.25, 0.45, 1.0), Color(1.0, 0.85, 0.15)]
	var offs: Array = [Vector3(0.012, 0, 0), Vector3(0, 0, 0.012), Vector3(-0.012, 0, 0), Vector3(0, 0, -0.012)]
	for i in 4:
		_ball(pad, 0.0055, Vector3(0.042, 0.031, -0.012) + (offs[i] as Vector3) * 0.75, _mat(colors[i], 0.3))
	_box(pad, Vector3(0.022, 0.004, 0.007), Vector3(-0.042, 0.031, -0.012), black)
	_box(pad, Vector3(0.007, 0.004, 0.022), Vector3(-0.042, 0.031, -0.012), black)


## Butelka whisky z korkiem i etykietą (szkło - łatwo stłuc).
static func _whisky(root: Node3D) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.72, 0.38, 0.1, 0.82)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.metallic_specular = 0.9
	var r: float = 0.043
	_cyl(root, r, 0.19, Vector3(0, 0.095, 0), glass)
	var shoulder := _cyl(root, r, 0.04, Vector3(0, 0.21, 0), glass)
	(shoulder.mesh as CylinderMesh).top_radius = 0.017
	_cyl(root, 0.017, 0.055, Vector3(0, 0.2575, 0), glass)
	_cyl(root, 0.0205, 0.03, Vector3(0, 0.297, 0), _mat(Color(0.28, 0.16, 0.08), 0.6))
	_cyl(root, 0.021, 0.011, Vector3(0, 0.2855, 0), _mat(Color(0.95, 0.74, 0.28), 0.3, 1.0))
	_cyl(root, r + 0.0008, 0.08, Vector3(0, 0.1, 0), _mat(Color(0.93, 0.87, 0.72), 0.8))
	_cyl(root, r + 0.0012, 0.014, Vector3(0, 0.1, 0), _mat(Color(0.1, 0.08, 0.06), 0.6))
	_cyl(root, r + 0.0014, 0.004, Vector3(0, 0.1, 0), _mat(Color(0.95, 0.74, 0.28), 0.3, 1.0))


## Różowa świnka-skarbonka (ceramika - stłuczona sypie monetami, czyli łup przepada).
static func _piggy(root: Node3D) -> void:
	var pink: StandardMaterial3D = _mat(Color(0.96, 0.6, 0.68), 0.22, 0.05)
	var body := _ball(root, 0.075, Vector3(0, 0.09, 0), pink)
	body.scale = Vector3(0.95, 0.88, 1.25)
	var snout := _cyl(root, 0.028, 0.026, Vector3(0, 0.092, 0.098), pink)
	snout.rotation.x = PI * 0.5
	var dark: StandardMaterial3D = _mat(Color(0.45, 0.16, 0.22), 0.5)
	for x: float in [-0.009, 0.009]:
		var nostril := _cyl(root, 0.005, 0.004, Vector3(x, 0.092, 0.111), dark)
		nostril.rotation.x = PI * 0.5
	var eye: StandardMaterial3D = _mat(Color(0.05, 0.05, 0.05), 0.2)
	for x: float in [-0.03, 0.03]:
		_ball(root, 0.0075, Vector3(x, 0.122, 0.07), eye)
		var ear := _cyl(root, 0.0, 0.03, Vector3(x * 1.25, 0.158, 0.035), pink)
		(ear.mesh as CylinderMesh).bottom_radius = 0.019
		ear.rotation.z = -signf(x) * 0.35
	for x: float in [-0.04, 0.04]:
		for z: float in [-0.05, 0.05]:
			_cyl(root, 0.015, 0.03, Vector3(x, 0.015, z), pink)
	_box(root, Vector3(0.006, 0.004, 0.04), Vector3(0, 0.156, -0.01), _mat(Color(0.12, 0.05, 0.07), 0.6))  # szpara
	var tail := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.006
	torus.outer_radius = 0.011
	tail.mesh = torus
	tail.material_override = pink
	tail.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.1, -0.095))
	root.add_child(tail)


# --- Klocki ------------------------------------------------------------------------------------

static func _box(parent: Node3D, box_size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _ball(parent: Node3D, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


## Banknot (płaski prostokąt z teksturą stówki).
static func _note(parent: Node3D, note_size: Vector2, tf: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = note_size
	mi.mesh = quad
	if not _mats.has("note"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _note_texture()
		m.roughness = 0.9
		_mats["note"] = m
	mi.material_override = _mats["note"]
	mi.transform = tf
	parent.add_child(mi)


static func _mat(color: Color, rough: float = 0.7, metal: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s|%.2f|%.2f|%.2f" % [color.to_html(), rough, metal, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]


## Stówka: zielona, z ramką, owalem z portretem i "100" z klocków.
static func _note_texture() -> Texture2D:
	if _tex.has("note"):
		return _tex["note"]
	var w: int = 192
	var h: int = 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base := Color(0.55, 0.72, 0.5)
	var dark := Color(0.2, 0.38, 0.22)
	var light := Color(0.78, 0.88, 0.72)
	img.fill(base)
	img.fill_rect(Rect2i(0, 0, w, 5), dark)
	img.fill_rect(Rect2i(0, h - 5, w, 5), dark)
	img.fill_rect(Rect2i(0, 0, 5, h), dark)
	img.fill_rect(Rect2i(w - 5, 0, 5, h), dark)
	img.fill_rect(Rect2i(9, 9, w - 18, 2), light)
	img.fill_rect(Rect2i(9, h - 11, w - 18, 2), light)
	# Owal z portretem po lewej.
	var c := Vector2(52, 48)
	for y in h:
		for x in 104:
			var q: Vector2 = (Vector2(x, y) - c) / Vector2(30, 34)
			var r: float = q.length()
			if r < 1.0:
				img.set_pixel(x, y, light if r < 0.86 else dark)
				var head: float = ((Vector2(x, y) - Vector2(52, 40)) / Vector2(11, 13)).length()
				var chest: float = ((Vector2(x, y) - Vector2(52, 72)) / Vector2(22, 16)).length()
				if head < 1.0 or chest < 1.0:
					img.set_pixel(x, y, dark.lerp(base, 0.35))
	# "100" po prawej z prostokątów.
	var ox: int = 112
	img.fill_rect(Rect2i(ox, 30, 8, 36), dark)
	for k in 2:
		var x0: int = ox + 16 + k * 28
		img.fill_rect(Rect2i(x0, 30, 22, 7), dark)
		img.fill_rect(Rect2i(x0, 59, 22, 7), dark)
		img.fill_rect(Rect2i(x0, 30, 7, 36), dark)
		img.fill_rect(Rect2i(x0 + 15, 30, 7, 36), dark)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex["note"] = tex
	return tex


## Ekran blokady telefonu: gradient i godzina z klocków.
static func _phone_texture() -> Texture2D:
	if _tex.has("phone"):
		return _tex["phone"]
	var w: int = 64
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var t: float = float(y) / h
		var col: Color = Color(0.12, 0.2, 0.55).lerp(Color(0.55, 0.2, 0.5), t)
		for x in w:
			img.set_pixel(x, y, col)
	var white := Color(0.95, 0.95, 1.0)
	img.fill_rect(Rect2i(14, 26, 14, 3), white)  # "21:37" - umownie dwie kreski i kropki
	img.fill_rect(Rect2i(36, 26, 14, 3), white)
	img.fill_rect(Rect2i(14, 34, 36, 10), white)
	img.fill_rect(Rect2i(31, 30, 2, 2), white)
	img.fill_rect(Rect2i(24, 110, 16, 3), white)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex["phone"] = tex
	return tex


# --- Pomocnicze --------------------------------------------------------------------------------

static func _own(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		_own(c, owner_node)


static func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		out.append_array(_meshes(c))
	return out


static func _to_root(node: Node3D, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != root and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
