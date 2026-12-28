extends "res://scripts/levels/level.gd"
## Sala testowa kasyna: wszystkie gry z CasinoHall.PLACES w jednym pomieszczeniu, z gotową pulą żetonów. Do grania i sprawdzania gier, zanim
## powstanie budynek (menu: test lokalny -> mapa „Kasyno (test gier)”). Pula nie rusza konta firmy, a [F5] nalewa ją od nowa. [F6] kładzie na wadze mebel klienta.

const ROOM := Vector3(30.0, 4.0, 17.0)
const LIMIT: int = 1000
## Gra -> [skrypt, miejsce, obrót °]. Przód gry to +Z. Ta sama lista wymiarów trafi do budynku (PLAN_KASYNA.md, „Ile miejsca zajmuje gra”).
const PLACES: Dictionary = {
	"bandyta": [preload("res://scripts/casino/games/slot_game.gd"), Vector3(-13.6, 0, -7.9), 0.0],
	"kolo": [preload("res://scripts/casino/games/wheel_game.gd"), Vector3(-11.2, 0, -7.8), 0.0],
	"ruletka": [preload("res://scripts/casino/games/roulette_game.gd"), Vector3(-10.5, 0, -1.2), 0.0],
	"gonitwa": [preload("res://scripts/casino/games/race_game.gd"), Vector3(-7.4, 0, -7.6), 0.0],
	"zsyp": [preload("res://scripts/casino/games/chute_game.gd"), Vector3(-4.0, 0, -8.2), 0.0],
	"winda": [preload("res://scripts/casino/games/lift_game.gd"), Vector3(-1.6, 0, -6.6), 0.0],
	"kosci": [preload("res://scripts/casino/games/dice_game.gd"), Vector3(3.0, 0, -7.2), 0.0],
	"kubki": [preload("res://scripts/casino/games/cups_game.gd"), Vector3(5.9, 0, -6.6), 0.0],
	"kartony": [preload("res://scripts/casino/games/boxes_game.gd"), Vector3(8.2, 0, -7.7), 0.0],
	"czwarte": [preload("res://scripts/casino/games/tower_game.gd"), Vector3(10.2, 0, -8.2), 0.0],
	"lotto": [preload("res://scripts/casino/games/lotto_game.gd"), Vector3(12.9, 0, -7.6), 0.0],
	"oczko": [preload("res://scripts/casino/games/jack_game.gd"), Vector3(-12.0, 0, 4.6), 0.0],
	"bakarat": [preload("res://scripts/casino/games/baccarat_game.gd"), Vector3(-8.2, 0, 4.6), 0.0],
	"poker": [preload("res://scripts/casino/games/poker_game.gd"), Vector3(-5.0, 0, 3.0), 0.0],
	"ciezsze": [preload("res://scripts/casino/games/weigh_game.gd"), Vector3(-2.4, 0, 3.4), 0.0],
	"moneta": [preload("res://scripts/casino/games/coin_game.gd"), Vector3(4.8, 0, 3.0), 0.0],
	"ulica": [preload("res://scripts/casino/games/cross_game.gd"), Vector3(12.6, 0, 5.2), 0.0],
}

var games: Dictionary = {}
var bank: CasinoBank


func _ready() -> void:
	_build_room()
	bank = CasinoBank.new()
	bank.name = "Bank"
	add_child(bank)
	for id: String in PLACES:
		var g: CasinoGame = PLACES[id][0].new()
		g.name = id.capitalize()
		g.position = PLACES[id][1]
		g.rotation_degrees.y = PLACES[id][2]
		add_child(g)
		games[id] = g
	super()
	_mood()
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
	var q: Array = [["Armchair", "meble/fotel_uszak", 180], ["Refrigerator", "meble/lodowka_retro", 320], ["Couch", "meble/sofa_pastelowa", 400], ["Piano", "meble/pianino", 750]].pick_random()
	bank.server_put_item(q[0], q[1], q[2])


func _build_room() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var carpet := StandardMaterial3D.new()
	carpet.albedo_color = Color("8c3a4a")
	carpet.roughness = 0.95
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color("7d4a68")
	wall.roughness = 0.9
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2b2036")
	for b: Array in [[Vector3(0, -0.25, 0), Vector3(ROOM.x, 0.5, ROOM.z), carpet], [Vector3(0, ROOM.y + 0.1, 0), Vector3(ROOM.x, 0.2, ROOM.z), dark],
			[Vector3(0, ROOM.y * 0.5, -ROOM.z * 0.5 - 0.1), Vector3(ROOM.x, ROOM.y, 0.2), wall], [Vector3(0, ROOM.y * 0.5, ROOM.z * 0.5 + 0.1), Vector3(ROOM.x, ROOM.y, 0.2), wall],
			[Vector3(-ROOM.x * 0.5 - 0.1, ROOM.y * 0.5, 0), Vector3(0.2, ROOM.y, ROOM.z), wall], [Vector3(ROOM.x * 0.5 + 0.1, ROOM.y * 0.5, 0), Vector3(0.2, ROOM.y, ROOM.z), wall]]:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = b[1]
		mesh.material = b[2]
		mi.mesh = mesh
		mi.position = b[0]
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = b[1]
		cs.shape = shape
		cs.position = b[0]
		body.add_child(cs)
	for ix in 5:
		for iz in 3:
			var l := OmniLight3D.new()
			l.position = Vector3((ix - 2) * 6.0, 3.5, (iz - 1) * 5.4)
			l.light_color = Color("ffdca8")
			l.light_energy = 3.2
			l.omni_range = 7.5
			l.shadow_enabled = iz == 1 and ix % 2 == 0
			add_child(l)


## We wnętrzu nie ma słońca ani nieba.
func _mood() -> void:
	for child: Node in get_children():
		if child is DirectionalLight3D:
			(child as DirectionalLight3D).visible = false
		elif child is WorldEnvironment:
			var env: Environment = (child as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("140d1c")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("cdb6d8")
			env.ambient_light_energy = 1.1
			env.fog_enabled = false
	var clouds: Node = get_node_or_null("Clouds")
	if clouds != null:
		clouds.queue_free()
