extends "res://scripts/levels/level.gd"
## Mapa „Kasyno (budynek)”: Złota Kanapa przy kawałku ulicy, do chodzenia i grania poza miastem. [F5] nalewa pulę od nowa, [F6] kładzie na wadze mebel klienta.

const HOUSE: PackedScene = preload("res://scenes/casino/kasyno.tscn")
const LIMIT: int = 1000
const LOT := Rect2(-9.0, -4.5, 18.0, 9.0)      ## tu grunt ma dziurę: resztę działki ma sam budynek
const SIZE: float = 60.0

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
	house.name = "Kasyno"
	add_child(house)
	super()
	if multiplayer.is_server():
		refill()


func refill() -> void:
	bank.server_open(LIMIT, LIMIT, CasinoCatalog.GAMES.keys().pick_random())
	if bank.item.is_empty():
		put_furniture()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or not multiplayer.is_server():
		return
	if k.physical_keycode == KEY_F5:
		refill()
	elif k.physical_keycode == KEY_F6:
		put_furniture()


## Udaje mebel wniesiony z busa: losowy grat na wagę.
func put_furniture() -> void:
	var q: Array = [["Fotel", "meble/fotel_uszak", 180], ["Lodówka", "meble/lodowka_retro", 320], ["Kanapa", "meble/sofa_pastelowa", 400], ["Pianino", "meble/pianino", 750]].pick_random()
	bank.server_put_item(q[0], q[1], q[2])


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
