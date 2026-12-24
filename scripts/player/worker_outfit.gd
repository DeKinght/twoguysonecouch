class_name WorkerOutfit
extends RefCounted
## Wygląd robotnika: kolory i wzory ubrania, skóra, włosy oraz które części modelu widać.
## Części to węzły "<kategoria>_<numer>" w worker_parts.glb (tools/characters/worker_parts.py):
## hat_1 = kask, beard_1 = wąs; numer 0 = nic. Kolory i wzory liczy shaders/worker_outfit.gdshader.
##
## Strój to słownik: "hat" / "beard" (numer części) i parametry shadera. Czego w nim nie ma,
## bierze się z DEFAULT, więc pusty słownik = robotnik jak zawsze.

const SHADER: Shader = preload("res://shaders/worker_outfit.gdshader")
const TEXTURE_DIR: String = "res://assets/characters/worker/"
const TEXTURES: Dictionary = {
	"paint_tex": "worker_texture_0.png", "surface_tex": "worker_texture_0_metallic_roughness.png",
	"detail_tex": "parts_detail.png", "zones_a": "parts_zones_a.png",
	"zones_b": "parts_zones_b.png", "normal_tex": "parts_normal.png",
}
const PARTS: Array[String] = ["hat", "beard"]
## Wzory tkanin (shirt_pattern, pants_pattern).
enum Pattern { PLAIN, PLAID, STRIPES, HAWAII, CAMO, LEOPARD, PAINT, HIVIS }

const DEFAULT: Dictionary = {
	"hat": 1, "beard": 1,
	"skin_color": Color("feb590"), "hair_color": Color("3e221e"),
	"hat_color": Color("fbcc34"),
	"hair_sides": 1.0, "hair_top": 0.0, "stubble": 1.0,
	"shirt_pattern": Pattern.PLAID, "shirt_a": Color("db4240"),
	"shirt_b": Color(1.0, 0.6, 0.58), "shirt_c": Color("ffccc7"),
	"pants_pattern": Pattern.PLAIN, "pants_a": Color("275684"),
	"pants_b": Color.WHITE, "pants_c": Color(0.8, 0.8, 0.8), "pants_metal": 0.0,
	"long_sleeves": 0.0, "gloves": 0.0, "gloves_color": Color(0.85, 0.65, 0.25),
	"belt_color": Color("80522d"), "metal_color": Color("cdcdcd"),
	"boots_color": Color("7a5430"), "boots_metal": 0.0,
}

var _materials: Array[ShaderMaterial] = []
var _parts: Dictionary = {}  ## kategoria -> {numer: MeshInstance3D}
var _worn: Dictionary = {}
var _hat_on: bool = true


## Podpina materiały do części modelu (root = wczytana scena worker_parts.glb).
func setup(root: Node3D) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var bits: PackedStringArray = String(mesh.name).rsplit("_", true, 1)
		var kind: int = 0
		if bits.size() == 2 and bits[0] in PARTS:
			kind = PARTS.find(bits[0]) + 1
			(_parts.get_or_add(bits[0], {}) as Dictionary)[int(bits[1])] = mesh
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("part", kind)
		for key: String in TEXTURES:
			mat.set_shader_parameter(key, load(TEXTURE_DIR + TEXTURES[key]))
		mesh.material_override = mat
		_materials.append(mat)
	apply({})


func apply(outfit: Dictionary) -> void:
	_worn = outfit
	for cat: String in _parts:
		var number: int = 0 if cat == "hat" and not _hat_on else int(outfit.get(cat, DEFAULT[cat]))
		for i: int in _parts[cat]:
			(_parts[cat][i] as MeshInstance3D).visible = i == number
	for key: String in DEFAULT:
		if key in PARTS:
			continue
		var value: Variant = outfit.get(key, DEFAULT[key])
		if value is Color:  # shader mnoży kolory w sRGB, więc dostaje je bez przeliczania
			value = Vector3(value.r, value.g, value.b)
		for mat in _materials:
			mat.set_shader_parameter(key, value)


func skin_color() -> Color:
	return _worn.get("skin_color", DEFAULT["skin_color"])


func hair_color() -> Color:
	return _worn.get("hair_color", DEFAULT["hair_color"])


## Warstwy renderowania modelu (własna postać ma inne niż cudza).
func layers() -> int:
	return (_parts["hat"][1] as MeshInstance3D).layers


## Kominiarka na głowie: układ głowy (metry gry) dla shadera, który chowa pod nią czaszkę i uszy.
func set_masked(on: bool, head: Transform3D = Transform3D.IDENTITY) -> void:
	for mat in _materials:
		mat.set_shader_parameter("masked", 1.0 if on else 0.0)
		if on:
			mat.set_shader_parameter("to_head", head.affine_inverse())


## Rękawiczki z darkwebu: ciemne dłonie zamiast koloru stroju.
func show_gloves(on: bool) -> void:
	for mat in _materials:
		mat.set_shader_parameter("gloves", 1.0 if on else float(_worn.get("gloves", DEFAULT["gloves"])))
		var c: Color = Color("33363f") if on else _worn.get("gloves_color", DEFAULT["gloves_color"])
		mat.set_shader_parameter("gloves_color", Vector3(c.r, c.g, c.b))


func show_hat(on: bool) -> void:
	if on != _hat_on:
		_hat_on = on
		apply(_worn)


const HAT_HALF: float = 0.21  ## pół wysokości kasku [m]


## Sam kask jako osobna, wyśrodkowana siatka (null = strój bez kasku).
func hat_copy(scale: float) -> Node3D:
	var src: MeshInstance3D = _parts.get("hat", {}).get(int(_worn.get("hat", DEFAULT["hat"])))
	if src == null:
		return null
	var out := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	mi.material_override = src.material_override
	mi.scale = Vector3.ONE * scale
	mi.position = Vector3(0, HAT_HALF - src.mesh.get_aabb().end.y, 0) * scale
	out.add_child(mi)
	return out
