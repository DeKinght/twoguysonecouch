class_name RoomDecor
extends Node3D
## Meble i dekoracje pokoju Siedziby z tabeli: [ścieżka, model, miejsce spodu (na środku), obrót, skala, kolizja].
## Kolizja: false, true (bryła na cały model) albo lista brył [środek, rozmiar] w układzie modelu.
## Bez sieci: u każdego gracza powstaje to samo.

const NEW: String = "res://nowe_assety/%s.glb"
const MEBLE: String = "res://assets/models/meble/%s.glb"
const HQ: String = "res://assets/models/siedziba/%s.glb"     ## tools/furniture/hq.py
const EKIPA: String = "res://assets/models/ekipa/%s.glb"
const SHOP: String = "res://assets/models/sklep/%s.glb"
const PROPS: String = "res://scenes/props/decor/%s.tscn"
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
	var parts: Array[MeshInstance3D] = []
	for node: Node in get_children():
		if not node is Grabbable and not node is Door:
			parts.append_array(node.find_children("*", "MeshInstance3D", true, false))
	RenderTuning.merge_shadow(self, parts)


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


## Rzeczy do noszenia i rzucania: [ścieżka, model, nazwa, miejsce spodu, obrót, skala, kg]. Nic nie kosztują, a po zleceniu
## wracają na swoje miejsca (bring_home).
func scatter(list: Array) -> void:
	var things: Dictionary = {}
	for i in list.size():
		var d: Array = list[i]
		var it := (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate() as Grabbable
		it.name = "Rzecz%d" % i   # stała nazwa = ta sama ścieżka u wszystkich
		it.model = load(d[0] % d[1])
		it.model_scale = d[5]
		it.item_name = d[2]
		it.mass = d[6]
		it.value = 0.0
		it.roller = d[1] == "pilka"
		if it.roller:
			it.physics_material_override = PhysicsMaterial.new()
			it.physics_material_override.bounce = 0.72
			it.physics_material_override.friction = 0.7
		it.spawn_from_bottom = true
		it.transform = Transform3D(Basis(Vector3.UP, d[4]), d[3] + Vector3(0, 0.004, 0))
		add_child(it)
		it.add_to_group("home_things")
		it.set_meta("home", it.global_transform)
		it.sleeping = true
		var meshes: Array[MeshInstance3D] = []
		meshes.assign(it.find_children("*", "MeshInstance3D", true, false))
		things[it] = meshes
	RenderTuning.merge_shadows(things, 0.1)


## Host: wszystko, co wyjechało z Siedziby (`keep` mówi, co jeszcze w niej jest) albo gdzieś wypadło, wraca do domu.
static func bring_home(tree: SceneTree, keep: Callable) -> void:
	for node: Node in tree.get_nodes_in_group("home_things"):
		var it := node as Grabbable
		if it.holder_count > 0 or (keep.call(it.global_position) and it.global_position.y > -1.0):
			continue
		it.linear_velocity = Vector3.ZERO
		it.angular_velocity = Vector3.ZERO
		it.global_transform = it.get_meta("home")


## Stosy (kartony, opony) drżą w silniku o ułamki milimetra i nigdy nie zasypiają, a każda drżąca rzecz każe lampom rysować
## cienie od nowa. Co prawie stoi, to zasypia; dotknięte budzi się samo.
static func calm(tree: SceneTree) -> void:
	for node: Node in tree.get_nodes_in_group("home_things"):
		var it := node as Grabbable
		if not it.sleeping and it.holder_count == 0 and it.linear_velocity.length() < 0.09 and it.angular_velocity.length() < 0.25:
			it.linear_velocity = Vector3.ZERO
			it.angular_velocity = Vector3.ZERO
			it.sleeping = true


## Miękkie światło bez cienia (żarówki przy lustrze, lampa w kącie).
func glow(at: Vector3, reach: float, power: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = reach
	light.light_energy = power
	light.light_color = Color(1.0, 0.8, 0.55)
	light.set_meta("glow", true)
	add_child(light)


## Rzeczy na E: [środek, rozmiar, rodzaj, obrót] - co robią, mówi HqGadget.
func gadgets(list: Array) -> void:
	for i in list.size():
		var g := HqGadget.new()
		g.name = "Uzyj%d" % i
		g.position = list[i][0]
		g.size = list[i][1]
		g.kind = list[i][2]
		g.rotation.y = list[i][3]
		add_child(g)


## Minigierka z tabeli [nazwa węzła, miejsce, obrót]; stała nazwa = ta sama ścieżka RPC u wszystkich.
func add_game(game: MiniGame, row: Array) -> void:
	game.name = row[0]
	game.position = row[1]
	game.rotation.y = row[2]
	add_child(game)


func tell(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)
