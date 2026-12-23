class_name RoomDecor
extends Node3D
## Meble i dekoracje pokoju Siedziby z tabeli: [ścieżka, model, miejsce spodu (na środku), obrót, skala, kolizja].
## Kolizja: false, true (bryła na cały model) albo lista brył [środek, rozmiar] w układzie modelu.
## Bez sieci: u każdego gracza powstaje to samo.

const NEW: String = "res://nowe_assety/%s.glb"
const MEBLE: String = "res://assets/models/meble/%s.glb"
## Obroty: przy której ścianie stoi mebel (przodem patrzy na pokój).
const E: float = -PI / 2
const W: float = PI / 2
const N: float = PI
const S: float = 0.0


func furnish(list: Array) -> void:
	for d: Array in list:
		var node: Node3D = _put(d[0] % d[1], d[2], d[3], d[4])
		var b: AABB = GearFx.mesh_bounds(node)
		if d[0] == NEW:  # te modele mają początek w środku
			node.position.y -= b.position.y * float(d[4])
		if d[5] is Array:
			var solid: StaticBody3D = _solid(node)
			for box: Array in d[5]:
				_box(solid, box[0], box[1])
		elif d[5]:
			_box(_solid(node), b.get_center(), b.size * Vector3(0.94, 1.0, 0.94))


func _put(path: String, at: Vector3, turn: float, k: float) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	add_child(node)
	node.position = at
	node.rotation.y = turn
	node.scale = Vector3.ONE * k
	return node


func _solid(parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	body.position = parent.position
	body.rotation = parent.rotation
	body.set_meta("k", parent.scale.x)
	return body


## Skala idzie w rozmiar bryły, bo fizyka nie lubi przeskalowanych ciał.
func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var k: float = body.get_meta("k")
	shape.size = size * k
	cs.shape = shape
	cs.position = at * k
	body.add_child(cs)


## Gotowe plakaty z assets/posters: [numer, środek na ścianie, obrót, wysokość, przekrzywienie w stopniach].
func hang(list: Array) -> void:
	for p: Array in list:
		var tex := load("res://assets/posters/poster_%d.jpg" % p[0]) as Texture2D
		var size := Vector2(tex.get_width(), tex.get_height()) / tex.get_height() * float(p[3])
		var holder := Node3D.new()
		add_child(holder)
		holder.position = p[1]
		holder.rotation = Vector3(0.0, p[2], deg_to_rad(p[4]))
		var sheet := QuadMesh.new()
		sheet.size = size
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = tex
		paint.roughness = 0.8
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		sheet.material = paint
		var face := MeshInstance3D.new()
		face.mesh = sheet
		face.position.z = 0.006
		holder.add_child(face)
		for x: float in [-1.0, 1.0]:  # taśma na górnych rogach
			var tape := MeshInstance3D.new()
			var strip := QuadMesh.new()
			strip.size = Vector2(0.09, 0.028)
			var yellow := StandardMaterial3D.new()
			yellow.albedo_color = Color(0.95, 0.76, 0.2)
			yellow.roughness = 0.6
			strip.material = yellow
			tape.mesh = strip
			tape.position = Vector3(x * size.x * 0.48, size.y * 0.485, 0.009)
			tape.rotation.z = -x * PI / 4
			holder.add_child(tape)
