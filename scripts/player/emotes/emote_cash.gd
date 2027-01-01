class_name EmoteCash
extends EmoteFx
## Emotka "Bez faktury": rozgląda się, wyciąga plik banknotów, przelicza go kciukiem, „ćśś” i wręcza.

const T_COUNT: float = 1.8
const T_COUNT_END: float = 3.45
const RATE: float = 3.6
## Środek rulonu w lewej dłoni i czubki palców, które szczypią banknot, w prawej (WorkerMotion.hold).
const GRIP := Vector3(0.112, 0.0, 0.028)
const PINCH := Vector3(0.165, 0.065, 0.015)
const NOTE: float = 0.17              ## długość banknotu [m]
const LONG: float = 0.20              ## długość rulonu [m]
const WAD: String = "res://assets/models/sprzet/falszywe_banknoty.glb"

var _wad: Node3D
var _at_hand: Dictionary
var _note: MeshInstance3D
var _at_pinch: Dictionary
var _inks: Dictionary = {}


func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["cash"]


func begin() -> void:
	var hand: Dictionary = hand_rest("L")
	var center: Vector3 = model.bone_transform(hand["bone"], true).origin + (hand["finger"] as Vector3) * GRIP.x + (hand["index"] as Vector3) * GRIP.y + (hand["palm"] as Vector3) * GRIP.z
	_wad = Node3D.new()
	add_child(_wad)
	var visual: Node3D = (load(WAD) as PackedScene).instantiate()
	_wad.add_child(visual)
	var box: AABB = GearFx.mesh_bounds(visual)
	visual.scale = Vector3.ONE * (LONG / maxf(box.size.x, maxf(box.size.y, box.size.z)))
	visual.position = -box.get_center() * visual.scale.x
	_at_hand = attach(hand["bone"], Transform3D(basis_along(hand["index"]), center))
	var right: Dictionary = hand_rest("R")
	_at_pinch = attach(right["bone"], Transform3D(Basis.IDENTITY, model.bone_transform(right["bone"], true).origin + (right["finger"] as Vector3) * PINCH.x
			+ (right["index"] as Vector3) * PINCH.y + (right["palm"] as Vector3) * PINCH.z))
	_note = MeshInstance3D.new()
	_note.mesh = ImmediateMesh.new()
	_note.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_note)


## Banknot napięty między rulonem a palcami: pasek wygięty łukiem, z ciemniejszą ramką i kółkiem z nominałem.
func _draw_note(from: Vector3, to: Vector3, width: Vector3, bend: Vector3) -> void:
	var mesh := _note.mesh as ImmediateMesh
	mesh.clear_surfaces()
	for layer: Array in [[0.0, 1.0, 0.5, Color(0.50, 0.74, 0.50), 0.0], [0.06, 0.94, 0.42, Color(0.78, 0.95, 0.72), 0.0015], [0.38, 0.62, 0.24, Color(0.46, 0.70, 0.46), 0.003]]:
		if not _inks.has(layer[3]):
			_inks[layer[3]] = mat(layer[3], 0.25)
			(_inks[layer[3]] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _inks[layer[3]])
		for n in 9:
			var u: float = lerpf(layer[0], layer[1], n / 8.0)
			var at: Vector3 = from.lerp(to, u) + bend * sin(u * PI)
			var up: Vector3 = width.cross(to - from).normalized()
			for side: float in [-1.0, 1.0]:
				mesh.surface_set_normal(up)
				mesh.surface_add_vertex(at + width * side * float(layer[2]) + up * float(layer[4]))
		mesh.surface_end()


func update(prev: float, t: float) -> void:
	_wad.visible = t > 1.15 and t < 6.0
	if _wad.visible:
		_wad.global_transform = place(_at_hand)
	# Palce szczypią banknot na rulonie i ściągają go w bok, aż strzeli; potem następny.
	var step: float = (t - T_COUNT) * RATE
	var k: float = fposmod(step, 1.0)
	_note.visible = t > T_COUNT and t < T_COUNT_END and k > 0.12 and k < 0.72
	if _note.visible:
		var roll: Transform3D = place(_at_hand)
		var to: Vector3 = place(_at_pinch).origin
		var from: Vector3 = to + (roll * Vector3(0, LONG * 0.28, 0) + Vector3.UP * 0.055 - to).limit_length(NOTE)      # banknot się nie rozciąga, tylko wysuwa
		_note.visible = from.distance_to(to) > 0.02
		_note.global_transform = Transform3D.IDENTITY
		_draw_note(from, to, roll.basis.y * 0.075, Vector3.UP * 0.03 * (1.0 - smoothstep(0.3, 0.55, k)))
	if t > T_COUNT and t < T_COUNT_END and floori(step + 0.45) != floori((prev - T_COUNT) * RATE + 0.45):
		play("bill")
	if crossed(prev, t, 3.65):
		play("shh")
