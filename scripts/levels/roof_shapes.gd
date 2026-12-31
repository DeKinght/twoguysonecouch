class_name RoofShapes
extends RefCounted
## Kolizja dachów z generatora budynków (tools/buildings/geo.py `roof`): bez niej przez spadowy dach wpadało się do środka.
## Kształty są wspólne dla wszystkich egzemplarzy modelu.

static var _made: Dictionary = {}   ## nazwa modelu -> [[kształt, środek], ...]


## pieces: pudełka [x0, x1, y0, y1, z0, z1] i bryły wypukłe [x, y, z, x, y, z, ...].
static func add(body: Node, model: String, pieces: Array, at: Transform3D = Transform3D.IDENTITY) -> void:
	if not _made.has(model):
		_made[model] = pieces.map(_shape)
	for made: Array in _made[model]:
		var cs := CollisionShape3D.new()
		cs.shape = made[0]
		cs.transform = at * Transform3D(Basis.IDENTITY, made[1])
		body.add_child(cs)


static func _shape(p: Array) -> Array:
	if p.size() == 6:
		var box := BoxShape3D.new()
		box.size = Vector3(p[1] - p[0], p[3] - p[2], p[5] - p[4])
		return [box, Vector3(p[0] + p[1], p[2] + p[3], p[4] + p[5]) * 0.5]
	var points := PackedVector3Array()
	for i in range(0, p.size(), 3):
		points.append(Vector3(p[i], p[i + 1], p[i + 2]))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	return [hull, Vector3.ZERO]
