class_name Occluders
extends Resource
## Zasłony (occlusion culling): czego nie widać zza budynku albo ściany, tego karta nie rysuje. Bez nich gracz
## w łazience klienta rysował całe miasto za ścianą (3 tys. wywołań, 2,7 mln trójkątów).
## Miasto: bryły budynków z BuildingCatalog (WorldGenerator). Domy: pełne kawałki ścian i stropów - bez okien -
## policzone raz przez tools/preview/occluders.tscn (-> PATH). Siedziba: siatki jej ścian (hq_level.gd).

const PATH: String = "res://assets/models/zlecenia/zaslony.res"
## Bryła budynku jest w środku ścian - tyle ją zwężamy, żeby nie zasłoniła niczego przy samej elewacji [m].
const INSET: float = 0.25
## Budynki, przez które coś widać.
const SEE_THROUGH: Array[String] = ["wiezowiec_szklany", "parking"]
## Mniejsze bryły (ganek, komin) i tak niczego nie zasłonią [m].
const MIN_SIDE: float = 2.5

## plik domu -> {"mark": znacznik kolizji, "quads": PackedVector3Array - po 4 rogi, w układzie domu}
@export var houses: Dictionary = {}

static var _data: Occluders


static func data() -> Occluders:
	if _data == null:
		_data = load(PATH) as Occluders if ResourceLoader.exists(PATH) else Occluders.new()
	return _data


# --- Domy ---------------------------------------------------------------------------------------------------

## Pudła kolizji domu, z których robi się zasłony: [transform względem domu, rozmiar]. Bez drzwi i mebli.
static func walls(house: Node3D) -> Array:
	var out: Array = []
	var body: Node = house.get_node_or_null("Shell/Sciany")
	if body == null:
		return out
	for node: Node in body.get_children():
		var cs := node as CollisionShape3D
		if cs == null or not cs.shape is BoxShape3D:
			continue
		var size: Vector3 = (cs.shape as BoxShape3D).size
		var broad: float = size.x * size.y * size.z / maxf(size[size.min_axis_index()], 0.001)
		if broad < 1.5 or size[size.min_axis_index()] > 0.8:
			continue
		var t: Transform3D = cs.transform
		var up: Node = cs.get_parent()
		while up != house:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		out.append([t, size])
	return out


## Po czym poznać, że ściany domu są te same, co przy liczeniu zasłon.
static func mark(list: Array) -> String:
	var sum := Vector3.ZERO
	for w: Array in list:
		sum += (w[0] as Transform3D).origin.abs() + (w[1] as Vector3)
	return "%d|%.1v" % [list.size(), sum]


static func add_house(house: Node3D) -> void:
	var saved: Dictionary = data().houses.get(house.scene_file_path.get_file(), {})
	if saved.is_empty():
		return
	if saved["mark"] != mark(walls(house)):
		push_warning("Zasłony: %s ma inne ściany - uruchom tools/preview/occluders.tscn" % house.scene_file_path)
		return
	var quads: PackedVector3Array = saved["quads"]
	var index := PackedInt32Array()
	for i in range(0, quads.size(), 4):
		index.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	_add(house, quads, index)


# --- Miasto i Siedziba --------------------------------------------------------------------------------------

## Dopisuje bryły budynku `building` (nazwa z BuildingCatalog) stojącego w `t`.
static func box_building(building: String, t: Transform3D, points: PackedVector3Array, index: PackedInt32Array) -> void:
	if building in SEE_THROUGH:
		return
	for c: Array in (BuildingCatalog.DATA.get(building, {}) as Dictionary).get("col", []):
		var lo := Vector3(c[0] + INSET, c[2], c[4] + INSET)
		var hi := Vector3(c[1] - INSET, c[3] - INSET, c[5] - INSET)
		if hi.x - lo.x < MIN_SIDE or hi.z - lo.z < MIN_SIDE or hi.y - lo.y < 2.0:
			continue
		var k: int = points.size()
		for i in 8:
			points.append(t * Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z))
		for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			index.append_array([k + f[0], k + f[1], k + f[2], k + f[0], k + f[2], k + f[3]])


## Siatki, które same są ścianami (mają wycięte okna i drzwi).
static func add_meshes(parent: Node3D, meshes: Array[MeshInstance3D]) -> void:
	var points := PackedVector3Array()
	for mi: MeshInstance3D in meshes:
		var t: Transform3D = parent.global_transform.affine_inverse() * mi.global_transform
		points.append_array(t * mi.mesh.get_faces())
	_add(parent, points, PackedInt32Array(range(points.size())))


static func _add(parent: Node3D, points: PackedVector3Array, index: PackedInt32Array) -> void:
	if index.is_empty():
		return
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(points, index)
	var node := OccluderInstance3D.new()
	node.name = "Zaslony"
	node.occluder = shape
	parent.add_child(node)


static func add_city(parent: Node3D, points: PackedVector3Array, index: PackedInt32Array) -> void:
	_add(parent, points, index)
