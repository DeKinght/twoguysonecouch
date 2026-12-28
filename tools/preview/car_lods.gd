extends Node
## Wyjmuje siatki aut NPC do JSON-a, z którego tools/buildings/cars.py robi uproszczone auta na parkingi piętrowe.
## godot --headless --path . res://tools/preview/car_lods.tscn -- <wynik.json>

const CARS: Array[String] = ["sedan", "kombi", "hatchback", "garbus", "suv", "terenowka", "coupe", "minivan", "gruz", "muscle"]


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: Dictionary = {}
	for n: String in CARS:
		var car: Node3D = NpcCars.load_scene(n).instantiate()
		var sum: Dictionary = {"v": [], "n": [], "slot": [], "wheels": []}
		for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("wheel"):
				var box: AABB = mi.mesh.get_aabb()
				sum["wheels"].append([mi.position.x, mi.position.y, mi.position.z, box.size.y * 0.5, box.size.x])
				continue
			var a: Array = mi.mesh.surface_get_arrays(0)
			for i: int in a[Mesh.ARRAY_INDEX]:
				_put(sum, mi.transform * (a[Mesh.ARRAY_VERTEX][i] as Vector3), mi.transform.basis * (a[Mesh.ARRAY_NORMAL][i] as Vector3), int((a[Mesh.ARRAY_TEX_UV][i] as Vector2).x * 36.0))
		out[n] = sum
		car.free()
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	get_tree().quit()


func _put(sum: Dictionary, p: Vector3, n: Vector3, slot: int) -> void:
	sum["v"].append_array([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)])
	sum["n"].append_array([snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(n.z, 0.001)])
	sum["slot"].append(slot)
