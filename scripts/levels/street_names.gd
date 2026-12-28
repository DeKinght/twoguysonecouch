class_name StreetNames
extends RefCounted
## Nazwy ulic. Każda ulica (cała prosta linia miasta, także po drugiej stronie skrzyżowania) ma jedną nazwę, tę samą u wszystkich graczy.
## Tabliczki stoją na skrzyżowaniach (CityDecor.crossing), numer nazwy = miejsce w atlasie assets/models/decor/street_names.webp.
## Po zmianie listy: python tools/decor/streets.py. Najwyżej 64 nazwy, krótkie (tabliczka ma 1 m), po angielsku.

const NAMES: Array[String] = [
	"DEAD END AVE", "WRONG WAY", "BAD DECISION BLVD", "DIVORCE COURT", "MIDLIFE CRESCENT", "PIVOT PLACE", "COUCH ST", "STAINED SOFA ST",
	"LOWER BACK LN", "SLIPPED DISC DR", "UNPAID INTERN WAY", "SECOND MORTGAGE RD", "CRYPTO CRASH CT", "TAX EVASION TER", "NO REFUNDS RD", "LAWSUIT LN",
	"ALIMONY ALLEY", "REGRET ST", "HANGOVER HTS", "LAST CALL CT", "SIDE HUSTLE ST", "PASSIVE INCOME PKWY", "PASSIVE AGGRESSIVE AVE", "SKIPPED THERAPY ST",
	"BURNOUT BLVD", "EX-WIFE HILL", "COUSIN'S COUCH CT", "MOTHER-IN-LAW LN", "SNITCH ST", "PLEA BARGAIN PL", "[REDACTED] ST", "PAROLE BLVD",
	"HIT & RUN RD", "EXPIRED TAG TRL", "OOPS ST", "PANIC ATTACK PL", "SELF CHECKOUT CT", "GLUTEN FREEWAY", "KALE TRAIL", "YOGA PANTS PASS",
	"UNSOLICITED ADVICE AVE", "REPLY-ALL RD", "COULD'VE BEEN AN EMAIL AVE", "SPAM CALL CIR", "FREE TRIAL TRL", "AUTO-RENEWAL AVE", "TERMS & CONDITIONS CT", "NO SIGNAL ST",
	"LOW BATTERY BLVD", "DAD JOKE DR", "WEIRD UNCLE WAY", "GRANDMA DRIFT DR", "OVERSHARE AVE", "FAKE TAN TER", "LIP FILLER LN", "PONZI PKWY",
	"SLUMLORD ST", "RENT DUE DR", "U-TURN YOUR LIFE RD", "MOIST LN", "EASY ST (CLOSED)", "WHAT WAS IT CALLED LN", "KEVIN ST", "ALSO KEVIN ST",
]

var _order: Array = []            ## nazwy w kolejności losowania
var _line: Dictionary = {}        ## Vector2i(0 = wzdłuż X / 1 = wzdłuż Z, numer rzędu albo kolumny) -> numer nazwy


func _init(world_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed * 53 + 17
	_order = range(NAMES.size())
	for i in range(_order.size() - 1, 0, -1):
		var k: int = rng.randi_range(0, i)
		var keep: int = _order[i]
		_order[i] = _order[k]
		_order[k] = keep
	# „ALSO KEVIN ST” ma sens dopiero, gdy jest KEVIN ST: zawsze tuż po niej.
	var kevin: int = NAMES.size() - 2
	_order.erase(kevin + 1)
	_order.insert(_order.find(kevin) + 1, kevin + 1)


## Nadaje nazwy wszystkim ulicom miasta, od najdłuższej (gdyby ulic było więcej niż nazw, powtórzą się najkrótsze).
## `mask` = WorldGenerator._road_mask: moduł -> bity wyjazdów.
func plan(mask: Dictionary) -> void:
	var length: Dictionary = {}
	for m: Vector2i in mask:
		if int(mask[m]) & (WorldGenerator.E | WorldGenerator.W):
			length[Vector2i(0, m.y)] = int(length.get(Vector2i(0, m.y), 0)) + 1
		if int(mask[m]) & (WorldGenerator.N | WorldGenerator.S):
			length[Vector2i(1, m.x)] = int(length.get(Vector2i(1, m.x), 0)) + 1
	var lines: Array = length.keys()
	lines.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return p < q if length[p] == length[q] else length[p] > length[q])
	for i in lines.size():
		_line[lines[i]] = _order[i % _order.size()]


## Numer nazwy ulicy biegnącej przez moduł `m` (along_x = wzdłuż osi X).
func number(m: Vector2i, along_x: bool) -> int:
	return _line.get(Vector2i(0, m.y) if along_x else Vector2i(1, m.x), 0)


func text(m: Vector2i, along_x: bool) -> String:
	return NAMES[number(m, along_x)]
