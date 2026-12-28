extends "res://scripts/levels/level.gd"
## Mapa „Kasyno (budynek)”: Złota Kanapa przy kawałku ulicy, do chodzenia i grania poza miastem. [F5] nalewa pulę od nowa, [F6] kładzie na wadze pierwszy wolny mebel z chodnika.

const HOUSE: PackedScene = preload("res://scenes/casino/kasyno.tscn")
const LIMIT: int = 1000
const LOT := Rect2(-9.0, -4.5, 18.0, 9.0)      ## tu grunt ma dziurę: resztę działki ma sam budynek
const SIZE: float = 60.0
## Meble na chodniku: [rodzaj z ItemCatalog, model].
const STOCK: Array = [["m_fotel", "fotel_uszak"], ["m_szafka_nocna", "szafka_nocna"], ["m_lodowka", "lodowka_retro"], ["m_kanapa", "sofa_pastelowa"], ["m_mikrofalowka", "mikrofala_retro"], ["m_globus", "globus"]]

static var city: bool = false     ## testy: kasa, zegar i rangi jak w mieście
var house: CasinoHouse
var games: Dictionary:
	get: return house.games
var bank: CasinoBank:
	get: return house.bank


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	_build_ground()
	house = HOUSE.instantiate()
	house.name = "Casino"
	house.city = city
	add_child(house)
	_build_furniture()
	super()
	if multiplayer.is_server():
		refill()


func refill() -> void:
	if city:
		return
	bank.server_open(LIMIT, LIMIT, CasinoCatalog.GAMES.keys().pick_random())


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or not multiplayer.is_server():
		return
	if k.physical_keycode == KEY_F5:
		refill()
	elif k.physical_keycode == KEY_F6:
		put_furniture()


## Skrót do sprawdzania: pierwszy wolny mebel z chodnika od razu ląduje na wadze.
func put_furniture() -> void:
	for it: Node in get_node("Furniture").get_children():
		if it is Grabbable and not (it as Grabbable)._destroyed and it != house.scale_.on and bank.item.is_empty():
			(it as Grabbable).global_transform = Transform3D(Basis.IDENTITY, house.scale_.to_global(Vector3(0, 0.08 + (it as Grabbable).size.y * 0.5, 0)))
			(it as Grabbable).linear_velocity = Vector3.ZERO
			return


## Meble jak z busa, na chodniku po lewej od drzwi: do noszenia na wagę. Te same u wszystkich graczy.
func _build_furniture() -> void:
	var root := Node3D.new()
	root.name = "Furniture"
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x: float = 2.6
	for m: Array in STOCK:
		var it: Dictionary = ItemCatalog.roll_item(m[0], rng, PackedStringArray([m[1]]))
		var g: Grabbable = (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate()
		g.name = "Mebel_" + m[1]
		g.model = load(ItemCatalog.model_path(m[1]))
		g.model_scale = ItemCatalog.model_scale(m[1])
		g.item_name = it.get("name", m[1])
		g.mass = it.get("mass", 10.0)
		g.value = it.get("value", 100)
		g.durability = it.get("durability", 100.0)
		root.add_child(g)
		var size: Vector3 = ItemCatalog.model_size(m[1])
		x += size.x * 0.5
		g.global_position = Vector3(x, size.y * 0.5 + 0.02, -5.9)
		x += size.x * 0.5 + 0.5


## Płyta dookoła działki: chodnik, jezdnia i trawnik.
func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Grunt"
	add_child(body)
	var walk := Color("8d867e")
	var road := Color("3a3a40")
	var lawn := Color("4c5a34")
	var h: float = SIZE * 0.5
	for b: Array in [[Rect2(-h, LOT.position.y - 2.5, SIZE, 2.5), walk], [Rect2(-h, LOT.position.y - 10.5, SIZE, 8.0), road], [Rect2(-h, -h, SIZE, h + LOT.position.y - 10.5), lawn],
			[Rect2(-h, LOT.position.y, h + LOT.position.x, LOT.size.y), lawn], [Rect2(LOT.end.x, LOT.position.y, h - LOT.end.x, LOT.size.y), lawn], [Rect2(-h, LOT.end.y, SIZE, h - LOT.end.y), lawn]]:
		var r: Rect2 = b[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = b[1]
		mat.roughness = 0.95
		var mesh := BoxMesh.new()
		mesh.size = Vector3(r.size.x, 1.0, r.size.y)
		mesh.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var at := Vector3(r.get_center().x, -0.5, r.get_center().y)
		mi.position = at
		body.add_child(mi)
		var shape := BoxShape3D.new()
		shape.size = mesh.size
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = at
		body.add_child(cs)
