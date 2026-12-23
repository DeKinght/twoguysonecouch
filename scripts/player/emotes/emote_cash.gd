class_name EmoteCash
extends EmoteFx
## Emotka "Bez faktury": rozgląda się, wyciąga plik banknotów, przelicza go kciukiem, „ćśś” i wręcza.

const T_COUNT: float = 1.8
const T_COUNT_END: float = 3.45
const RATE: float = 6.0
const WAD: String = "res://assets/models/sprzet/falszywe_banknoty.glb"

var _wad: Node3D
var _at_hand: Dictionary
var _note: MeshInstance3D


func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["cash"]


func begin() -> void:
	var hand: Dictionary = hand_rest("L")
	var center: Vector3 = (hand["knuckle"] as Vector3) + (hand["palm"] as Vector3) * 0.035
	_wad = Node3D.new()
	add_child(_wad)
	var visual: Node3D = (load(WAD) as PackedScene).instantiate()
	_wad.add_child(visual)
	var box: AABB = GearFx.mesh_bounds(visual)
	visual.scale = Vector3.ONE * (0.19 / maxf(box.size.x, maxf(box.size.y, box.size.z)))
	visual.position = -box.get_center() * visual.scale.x
	_at_hand = attach(hand["bone"], Transform3D(basis_along(hand["index"]), center))
	_note = MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(0.15, 0.002, 0.07)
	quad.material = mat(Color(0.55, 0.78, 0.5))
	_note.mesh = quad
	add_child(_note)


func update(prev: float, t: float) -> void:
	_wad.visible = t > 1.15 and t < 6.0
	if _wad.visible:
		_wad.global_transform = place(_at_hand)
	var counting: bool = t > T_COUNT and t < T_COUNT_END
	_note.visible = counting
	if counting:
		# Banknot przeskakuje z pliku do drugiej ręki.
		var k: float = fposmod(t * RATE, 1.0)
		var b: Basis = model.global_basis.orthonormalized()
		var from: Vector3 = _wad.global_position + Vector3.UP * 0.05
		_note.global_transform = Transform3D(b * Basis(Vector3.BACK, PI * k), from + b.x * 0.13 * k + Vector3.UP * 0.06 * sin(PI * k))
		if floori(t * RATE) != floori(prev * RATE):
			play("bill")
	if crossed(prev, t, 3.65):
		play("shh")
