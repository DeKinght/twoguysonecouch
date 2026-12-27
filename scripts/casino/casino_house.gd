@tool
class_name CasinoHouse
extends JobHouse
## Kasyno „Złota Kanapa”: budynek (scenes/casino/kasyno.tscn z tools/buildings/casino.py) i wszystkie gry w środku. Pula to dziecko „Bank”.
## Piwnica schodzi 3,35 m pod ulicę, więc grunt pod działką 18 × 9 m musi mieć dziurę (mapa testowa: casino_level.gd).

## Podłogi: PLAN_KASYNA.md, piętra z CasinoCatalog.FLOORS. Te same liczby co YB, Y0, Y1 w generatorze.
const FLOOR_Y: Dictionary = {"piwnica": -3.35, "parter": 0.15, "salon": 3.9}
## Węzeł -> [skrypt, piętro, x, z, obrót °]. Przód gry to jej +Z; front budynku to -Z. Kilka automatów ma ten sam skrypt.
const PLACES: Dictionary = {}

var games: Dictionary = {}      ## nazwa węzła małymi literami -> gra
var bank: CasinoBank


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
