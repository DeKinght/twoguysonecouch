@tool
class_name CasinoHouse
extends JobHouse
## Kasyno „Złota Kanapa”: budynek (scenes/casino/kasyno.tscn z tools/buildings/casino.py) i wszystkie gry w środku. Pula to dziecko „Bank”.
## Piwnica schodzi 3,35 m pod ulicę, więc grunt pod działką 18 × 9 m musi mieć dziurę (mapa testowa: casino_level.gd).

## Podłogi: PLAN_KASYNA.md, piętra z CasinoCatalog.FLOORS. Te same liczby co YB, Y0, Y1 w generatorze.
const FLOOR_Y: Dictionary = {"piwnica": -3.35, "parter": 0.15, "salon": 3.9}
## Węzeł -> [skrypt, piętro, x, z, obrót °]. Przód gry to jej +Z; front budynku to -Z. Kilka automatów ma ten sam skrypt.
const PLACES: Dictionary = {
	# parter
	"bandyta": [preload("res://scripts/casino/games/slot_game.gd"), "parter", 5.35, 3.85, 180.0],
	"bandyta2": [preload("res://scripts/casino/games/slot_game.gd"), "parter", 4.55, 3.85, 180.0],
	"bandyta3": [preload("res://scripts/casino/games/slot_game.gd"), "parter", 3.75, 3.85, 180.0],
	"bandyta4": [preload("res://scripts/casino/games/slot_game.gd"), "parter", 2.95, 3.85, 180.0],
	"kolo": [preload("res://scripts/casino/games/wheel_game.gd"), "parter", 0.0, 3.74, 180.0],
	"ruletka": [preload("res://scripts/casino/games/roulette_game.gd"), "parter", 4.15, 0.35, 180.0],
	"gonitwa": [preload("res://scripts/casino/games/race_game.gd"), "parter", -5.6, -2.74, 0.0],
	"zsyp": [preload("res://scripts/casino/games/chute_game.gd"), "parter", -3.9, 3.98, 180.0],
	"winda": [preload("res://scripts/casino/games/lift_game.gd"), "parter", -6.8, 2.15, 90.0],
	# piwnica
	"ulica": [preload("res://scripts/casino/games/cross_game.gd"), "piwnica", -6.6, -2.22, 180.0],
	"kosci": [preload("res://scripts/casino/games/dice_game.gd"), "piwnica", -0.7, 2.98, 180.0],
	"czwarte": [preload("res://scripts/casino/games/tower_game.gd"), "piwnica", 2.7, 3.9, 180.0],
	"lotto": [preload("res://scripts/casino/games/lotto_game.gd"), "piwnica", 5.4, 3.48, 180.0],
	"kubki": [preload("res://scripts/casino/games/cups_game.gd"), "piwnica", 2.4, -3.15, 0.0],
	"kartony": [preload("res://scripts/casino/games/boxes_game.gd"), "piwnica", -2.2, -3.5, 0.0],
	# salon
	"moneta": [preload("res://scripts/casino/games/coin_game.gd"), "salon", -7.87, 0.3, 90.0],
	"oczko": [preload("res://scripts/casino/games/jack_game.gd"), "salon", 3.6, 2.85, 180.0],
	"bakarat": [preload("res://scripts/casino/games/baccarat_game.gd"), "salon", -0.6, 2.85, 180.0],
	"ciezsze": [preload("res://scripts/casino/games/weigh_game.gd"), "salon", -3.7, 3.82, 180.0],
	"poker": [preload("res://scripts/casino/games/poker_game.gd"), "salon", -4.6, -3.1, 0.0],
}

var games: Dictionary = {}      ## nazwa węzła małymi literami -> gra
var bank: CasinoBank
var decor: CasinoDecor
var city: bool = false           ## stoi w mieście: ma kasę i rangi pięter (na mapie testowej wszystko otwarte)
var desk: CasinoDesk
var evening: CasinoEvening      ## odciąganie kumpla, wyzwania, podsumowanie, ochroniarz
const INSIDE := AABB(Vector3(-8.7, -3.6, -4.3), Vector3(17.4, 10.9, 8.6))
const FLOOR_KEYS: Array[String] = ["rule:casino", "rule:casino_basement", "rule:casino_salon"]      ## kolejność jak CasinoCatalog.FLOORS
var scale_: CasinoScale          ## waga na meble przy kasie
const SCALE_AT := Vector3(2.16, 0.15, -2.72)


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	bank = CasinoBank.new()
	bank.name = "Bank"
	add_child(bank)
	for key: String in PLACES:
		var p: Array = PLACES[key]
		var g: CasinoGame = p[0].new()
		g.name = key.capitalize().replace(" ", "")
		g.position = Vector3(p[2], FLOOR_Y[p[1]], p[3])
		g.rotation_degrees.y = p[4]
		add_child(g)
		games[key] = g
	decor = CasinoDecor.new()
	decor.name = "Wystroj"
	scale_ = CasinoScale.new()
	scale_.name = "Waga"
	scale_.bank = bank
	scale_.decor = decor
	scale_.position = SCALE_AT
	add_child(scale_)
	add_child(decor)
	evening = CasinoEvening.new()
	evening.name = "Wieczor"
	evening.house = self
	evening.bank = bank
	add_child(evening)
	if city:
		desk = CasinoDesk.new()
		desk.name = "Kasa"
		desk.house = self
		desk.bank = bank
		add_child(desk)
		_rope(1, Vector3(7.92, 0.15, 3.12))
		_rope(2, Vector3(7.92, 0.15, -2.62))
		RenderTuning.limit_range(self, _inside)
		RoomTextures.watch(self, _inside, PackedStringArray(["res://assets/textures/malowane/rek_kas_", "res://assets/textures/kasyno/",
				"res://assets/textures/wnetrza/kasyno_"]))
	RenderTuning.mark_interior(self, _inside)


func floor_open(n: int) -> bool:
	return not city or n == 0 or Company.is_open(FLOOR_KEYS[n])


## Sznur w poprzek schodów, dopóki firma nie ma rangi. Goście przechodzą, ekipa nie.
func _rope(n: int, at: Vector3) -> void:
	if floor_open(n):
		return
	var w := CasinoWindow.new()
	w.name = "Sznur%d" % n
	w.text = func() -> String: return "%s: companies of rank %d and up only" % [CasinoCatalog.FLOORS[n][0], ProgressCatalog.rank_for(FLOOR_KEYS[n])]
	w.act = func() -> void: decor.ask_bouncer(n)
	w.collision_layer = 1 | Door.INTERACT_LAYER
	w.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 2.6, 0.12)
	cs.shape = box
	cs.position.y = 1.3
	w.add_child(cs)
	add_child(w)
	w.position = at
	for part: Array in [["rek_kas_sznur", -0.65], ["rek_kas_slupek", 0.65]]:
		var m: Node3D = (load(CasinoDecor.MODELS % part[0]) as PackedScene).instantiate()
		w.add_child(m)
		m.position.x = part[1]
	for back: float in [0.0, PI]:
		var l := Label3D.new()
		l.text = "RANK %d AND UP" % ProgressCatalog.rank_for(FLOOR_KEYS[n])
		l.font_size = 64
		l.pixel_size = 0.002
		l.modulate = Color("ffcf5a")
		l.outline_modulate = Color("3a1a14")
		l.outline_size = 18
		w.add_child(l)
		l.rotation.y = back
		l.position = Vector3(0, 0.98, 0.05 if back == 0.0 else -0.05)
