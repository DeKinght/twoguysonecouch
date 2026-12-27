class_name GarageRoom
extends RoomDecor
## Garaż i warsztat (hala). Stół do ulepszania auta, wózek z narzędziami i regały stoją w scenie Layout, reszta tutaj.
## Wolne zostają: miejsce busa, pas do sklepu (drzwi x 9,4, z 9,3-10,5), pas do biura (x 5,7-6,9) i plac przed koszem.

## Środek obręczy kosza [w układzie Siedziby] i jej promień.
const HOOP := Vector3(8.0, 2.61, 13.63)
const HOOP_R: float = 0.30
const RIM: float = 0.016            ## grubość obręczy

const DECOR: Array = [
	[HQ, "szyld_firmy", Vector3(0.405, 4.55, 7.58), W, 1.0, false],
	[HQ, "kanapa_na_haku", Vector3(3.1, 5.35, 7.6), 0.35, 1.0, false],   # nad busem; łańcuch dochodzi do belki pod dachem,
	[HQ, "warsztat_sufit", Vector3(0, 0.3, 0), S, 1.0, false],
	[MEBLE, "rower", Vector3(7.75, 2.74, 5.6), 0.12, 0.95, false],   # wisi na dwuteowniku
	[HQ, "kosz", Vector3(8.0, 2.45, 14.07), N, 1.0, [[Vector3(0, 0.4, 0.06), Vector3(1.24, 0.84, 0.05)]]],
	[HQ, "girlanda_ostrzegawcza", Vector3(4.9, 0, 10.48), S, 1.0, false],
	[HQ, "stojak_opon", Vector3(4.72, 0, 13.24), W, 0.96, [[Vector3(-0.1, 0.4, 0.32), Vector3(1.3, 0.8, 0.6)]]],
	[HQ, "kompresor", Vector3(2.6, 0, 12.22), 0.12, 1.0, [[Vector3(-0.05, 0.38, 0), Vector3(0.95, 0.76, 0.4)]]],
	[HQ, "tab_warsztat", Vector3(9.39, 2.3, 11.75), E, 1.0, false],
	[HQ, "tab_wypadek", Vector3(9.39, 1.5, 8.35), E, 1.0, false],
	[HQ, "tab_kluczyki", Vector3(9.39, 1.42, 10.86), E, 0.8, false],
	[HQ, "tab_kask", Vector3(5.25, 1.62, 14.07), N, 0.85, false],
	[SHOP, "girlanda", Vector3(7.2, 3.35, 10.0), S, 1.1, false],
]
const LOOSE: Array = [
	[HQ, "pilka", "Piłka", Vector3(8.25, 0, 12.95), 0.3, 1.0, 1.0],
	[HQ, "pilka", "Piłka", Vector3(7.95, 0, 13.3), 1.3, 1.0, 1.0],
	[HQ, "opona", "Opona", Vector3(5.46, 0, 11.4), 0.4, 1.0, 9.0],
	[HQ, "opona", "Opona", Vector3(5.46, 0.195, 11.4), 1.4, 1.0, 9.0],
	[HQ, "skrzynka_piwa", "Skrzynka oranżady", Vector3(3.6, 0, 12.28), 0.1, 1.0, 9.0],
	[HQ, "skrzynka_piwa", "Skrzynka oranżady", Vector3(3.6, 0.245, 12.28), 0.25, 1.0, 9.0],
	[NEW, "barrel_blue", "Beczka", Vector3(4.24, 0, 12.2), 0.5, 0.9, 22.0],
	[NEW, "traffic_cone", "Pachołek", Vector3(2.4, 0, 10.15), 0.0, 0.75, 2.5],
	[NEW, "traffic_cone", "Pachołek", Vector3(4.35, 0, 10.05), 0.4, 0.75, 2.5],
	[NEW, "traffic_cone", "Pachołek", Vector3(5.2, 0, 5.2), 0.8, 0.75, 2.5],
	[NEW, "box_taped", "Karton", Vector3(9.05, 0, 7.72), 0.15, 0.58, 7.0],
	[NEW, "box_taped", "Karton", Vector3(9.05, 0.5, 7.72), -0.2, 0.5, 5.0],
	[NEW, "tote_yellow", "Skrzynka", Vector3(9.05, 0.919, 7.72), 0.05, 0.6, 3.5],
	[NEW, "hand_truck", "Wózek ręczny", Vector3(4.55, 0, 5.12), 0.1, 1.1, 8.0],
	[NEW, "step_ladder", "Drabinka", Vector3(7.25, 0, 13.7), 0.3, 1.1, 6.0],
	[PROPS, "hard_hat", "Kask", Vector3(9.0, 1.005, 13.35), 0.8, 1.0, 0.8],
	[PROPS, "tool_drill", "Wiertarka", Vector3(9.0, 1.005, 13.0), 1.9, 1.0, 2.0],
	[PROPS, "paint_can_red", "Farba", Vector3(3.05, 0, 10.75), 0.5, 1.0, 3.0],
	[PROPS, "paint_can_white", "Farba", Vector3(3.3, 0, 10.95), 1.5, 1.0, 3.0],
	[PROPS, "paint_can_blue", "Farba", Vector3(3.18, 0.0, 11.25), 2.5, 1.0, 3.0],
	[PROPS, "bowling_pin", "Kręgiel", Vector3(5.5, 0, 12.1), 0.0, 1.0, 1.4],
	[HQ, "pilka", "Piłka", Vector3(8.62, 0, 13.4), 2.2, 1.0, 1.0],
]
const GADGETS: Array = [
	[Vector3(2.6, 0.5, 12.15), Vector3(1.1, 0.95, 0.6), "kompresor", S],
]

## Minigierki: [nazwa węzła, miejsce, obrót].
const GAMES: Array = [["Automat", Vector3(9.03, 0, 6.95), E], ["Silomierz", Vector3(9.0, 0, 5.95), E]]

var contest: HoopContest
var _score: Label3D
var _hits: int = 0
var _last_hit: Dictionary = {}   ## rzecz -> czas ostatniego trafienia


func _ready() -> void:
	furnish(DECOR)
	scatter(LOOSE)
	gadgets(GADGETS)
	add_game(ArcadeGame.new(), GAMES[0])
	add_game(StrengthGame.new(), GAMES[1])
	_score = Label3D.new()
	_score.font = UITheme.hud_font(900)
	_score.font_size = 80
	_score.pixel_size = 0.0026
	_score.outline_size = 24
	_score.outline_modulate = UITheme.INK
	_score.modulate = UITheme.HUD_YELLOW
	_score.position = Vector3(8.46, 2.74, 13.985)
	_score.rotation.y = N
	_score.text = "0"
	add_child(_score)
	contest = HoopContest.new()
	contest.name = "Konkurs"
	contest.screen = _score
	contest.position = Vector3(8.0, 1.32, 14.07)
	contest.rotation.y = N
	add_child(contest)
	_rim()


## Obręcz, od której piłka się odbija: pierścień z krótkich prętów i łapa przy tablicy. Tablica ma swoją bryłę w DECOR.
func _rim() -> void:
	var body := StaticBody3D.new()
	body.name = "Obrecz"
	body.collision_mask = 0
	body.position = HOOP
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = 0.35
	var n: int = 18
	for i in n:
		var a: float = TAU * i / n
		var cs := CollisionShape3D.new()
		var rod := CapsuleShape3D.new()
		rod.radius = RIM
		rod.height = TAU * HOOP_R / n + RIM * 2.0
		cs.shape = rod
		cs.transform = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(cos(a), 0, sin(a)) * HOOP_R)
		body.add_child(cs)
	var arm := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.26, 0.03, 0.10)
	arm.shape = box
	arm.position = Vector3(0, -0.005, HOOP_R + 0.03)
	body.add_child(arm)
	add_child(body)


## Host: piłka, która przeleciała przez obręcz z góry na dół, to punkt (3 z daleka). Reszta rzeczy się nie liczy.
func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server():
		return
	for node: Node in get_tree().get_nodes_in_group("home_things"):
		var it := node as Grabbable
		if it.holder_count > 0 or it.linear_velocity.y > -0.4:
			continue
		var d: Vector3 = to_local(it.global_position) - HOOP
		if absf(d.y) > 0.16 or Vector2(d.x, d.z).length() > HOOP_R:
			continue
		var now: int = Time.get_ticks_msec()
		if now - int(_last_hit.get(it.name, -9999)) < 1200:
			continue
		_last_hit[it.name] = now
		it.linear_velocity *= Vector3(0.3, 0.7, 0.3)   # siatka wyhamowuje
		if not it.roller:
			tell(&"_rpc_cheat", [])
			continue
		var who: Player = Net.get_player(it.last_holder_id)
		var far: float = Vector2(to_local(who.global_position).x - HOOP.x, to_local(who.global_position).z - HOOP.z).length() if who != null else 0.0
		var points: int = 3 if far > 3.4 else 2
		contest.server_basket(it.last_holder_id, points)
		tell(&"_rpc_basket", [points])


@rpc("authority", "call_local", "reliable")
func _rpc_basket(points: int) -> void:
	_hits += points
	contest.add(points)
	if contest.left < 0.0:
		_score.text = str(_hits)
	_score.scale = Vector3.ONE * 1.6
	create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(_score, "scale", Vector3.ONE, 0.6)
	var at: Vector3 = to_global(HOOP)
	GearFx.word(get_tree(), "ZA TRZY!" if points == 3 else "KOSZ!", at + Vector3(0, 0.35, 0), UITheme.HUD_YELLOW)
	GearFx.confetti(get_tree(), at, Vector3(0, 0.6, -1))


## Ktoś wrzucił do kosza coś, co nie jest piłką.
@rpc("authority", "call_local", "reliable")
func _rpc_cheat() -> void:
	GearFx.word(get_tree(), "TYLKO PIŁKA!", to_global(HOOP) + Vector3(0, 0.35, 0), UITheme.HUD_RED)
	GearFx.sound(get_tree(), MiniGame.SOUNDS % "tyk", to_global(HOOP), -4.0)
