class_name LootModels
extends RefCounted
## Modele drobiazgów klienta (LootCatalog): assets/models/meble/lup_<rodzaj>.glb z tools/furniture/build.py (funkcje lup_*).
## Przód modelu w stronę +Z, podstawa w y = 0, wymiary w metrach.

const PATH: String = "res://assets/models/meble/lup_%s.glb"

static var _sizes: Dictionary = {}


static func scene(kind: String) -> PackedScene:
	return load(PATH % kind) as PackedScene


static func size(kind: String) -> Vector3:
	if not _sizes.has(kind):
		var root: Node3D = scene(kind).instantiate()
		var box := AABB()
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (node as MeshInstance3D).transform * (node as MeshInstance3D).get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		root.free()
		_sizes[kind] = box.size
	return _sizes[kind]
