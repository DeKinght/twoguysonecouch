class_name GarageCars
extends RefCounted
## Auta stojące na parkingach piętrowych tła (BuildingCatalog, pole "cars"). To te same modele, które jeżdżą po mieście, tylko
## uproszczone (tools/buildings/cars.py), wspólne dla wszystkich miejsc: jeden MultiMesh na model. Nie da się ich ruszyć.

const PATH: String = "res://assets/models/buildings/auta.glb"
const MATERIAL: ShaderMaterial = preload("res://assets/models/buildings/building_material.tres")
const RANGE: float = 120.0
## Lakiery z tablicy CAR w shaders/building.gdshaderinc: najwięcej bieli, srebra i czerni, jak na prawdziwym parkingu.
const PAINTS: Array[int] = [0, 1, 3, 2, 5, 0, 4, 1, 2, 7, 3, 6, 9, 0, 8, 1, 10, 2, 5, 11]

static var _meshes: Dictionary = {}


## Stawia auta na parkingach `spots` = [[Transform3D parkingu, Color wyglądu], ...] (układ węzła `parent`).
static func add(parent: Node3D, cars: Array, spots: Array) -> void:
	if _meshes.is_empty():
		var scene: Node = (load(PATH) as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		scene.free()
	var by_model: Dictionary = {}
	for car: Array in cars:
		if not by_model.has(car[0]):
			by_model[car[0]] = []
		(by_model[car[0]] as Array).append(car)
	for model: String in by_model:
		var list: Array = by_model[model]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _meshes[model]
		mm.instance_count = list.size() * spots.size()
		var i: int = 0
		for spot: Array in spots:
			for car: Array in list:
				var paint: int = PAINTS[(int(car[1]) + int((spot[1] as Color).a)) % PAINTS.size()]
				mm.set_instance_transform(i, (spot[0] as Transform3D) * Transform3D(Basis(Vector3.UP, car[5]), Vector3(car[2], car[3], car[4])))
				mm.set_instance_custom_data(i, Color(paint / 5, paint % 5, 0.0 if car[6] else 1.0, i))
				i += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = MATERIAL
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # cień jest namalowany na posadzce
		mmi.visibility_range_end = RANGE
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(mmi)
