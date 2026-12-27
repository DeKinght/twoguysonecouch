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
	"babcia": [preload("res://scripts/casino/games/cross_game.gd"), "piwnica", -6.6, -2.22, 180.0],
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
	var decor := CasinoDecor.new()
	decor.name = "Wystroj"
	scale_ = CasinoScale.new()
	scale_.name = "Waga"
	scale_.bank = bank
	scale_.decor = decor
	scale_.position = SCALE_AT
	add_child(scale_)
	add_child(decor)
	RenderTuning.mark_interior(self, _inside)
