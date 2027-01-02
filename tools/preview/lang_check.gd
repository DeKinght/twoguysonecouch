extends Node
## Język gry (Lang): tłumaczenie całych tekstów, wzorów z liczbami i nazwami, zwrotów, opinii i formy żeńskiej; angielski bez zmian.
## godot --headless --path . res://tools/preview/lang_check.tscn

const CASES: Array = [
	["Settings", "Ustawienia"],
	["Language", "Język"],
	["In the van: 3 of 5 items", "W busie: 3 z 5 rzeczy"],
	["$12,340", "12\u00a0340\u00a0zł"],
	["Company rating: 4.5 ★  (3 reviews)", "Ocena firmy: 4,5 ★  (3 opinie)"],
	["Day 4   5 jobs", "Dzień 4   5 zleceń"],
	["Day 4   2 jobs", "Dzień 4   2 zlecenia"],
	["2 darts", "2 lotki"],
	["192.168.0.12", "192.168.0.12"],
	["\"HR has been notified. There is no HR.\"", "„HR został poinformowany. HR nie istnieje.”"],
	["%d%% paid off" % 40, "spłacone 40%"],
	["John", "John"],
	["Payment due $10,000, in 2 days, $8,000 short", "Rata 10\u00a0000\u00a0zł za 2 dni, brakuje 8\u00a0000\u00a0zł"],
	["On the board: Elevator, As Is, Modern Art, Startup, Shut Down.", "Na giełdzie: Winda Jaka Jest, Każdy Widzi, Sztuka Nowoczesna, Startup Się Skończył."],
	["In the game: Insurance. In the mod shop: Brakes: Sport, \"Taxi\" livery.", "W grze: Polisa. W warsztacie: Hamulce: Sportowe, Okleina „Taxi”."],
	["pays back $96.3 per $100", "wraca 96,3\u00a0zł ze 100"],
	["Player 2 is betting EVERYTHING: $500!", "Gracz 2 stawia WSZYSTKO: 500\u00a0zł!"],
	["3x couch", "3x kanapa"],
	["Heavier x1.46", "Cięższe x1,46"],
	["High-Rise: 2 doors", "Wieżowiec: 2 drzwi"],
	["$12,340, due", "12\u00a0340\u00a0zł, due"],
	["Legends of the City III", "Legenda miasta III"],
]
var bad: int = 0


func _ready() -> void:
	var was: String = Settings.language
	Lang.use("pl")
	for c: Array in CASES:
		_same(c[0], Lang.t(c[0]), c[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_talk(rng)
	_reviews(rng)
	# kontrolka przełącza się na żywo
	var l := Label.new()
	l.text = "Settings"
	add_child(l)
	await get_tree().process_frame
	var wide: float = l.get_minimum_size().x
	Lang.use("en")
	await get_tree().process_frame
	_ok("etykieta zmienia się razem z językiem", l.get_minimum_size().x != wide)
	_same("angielski bez zmian", Lang.t("Settings"), "Settings")
	_same("znak dla tłumacza znika", Lang.t(ClientLines.feminine("Settings")), "Settings")
	Lang.use(was)
	print("LANG: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(mini(bad, 1))


## Prawdziwe kwestie klientów i przechodniów: każda ma mieć polską wersję.
func _talk(rng: RandomNumberGenerator) -> void:
	var things: Array[String] = ["Armchair", "Old TV", "Couch"]
	var left: Dictionary = {}
	var n: int = 0
	for variant in ClientLines.VOICES:
		for pool: Array in _pools(ClientLines.COMMON) + _pools(ClientLines.BY_VOICE.get(variant, {})) + _pools(PedLines.LINES):
			for line: Variant in pool:
				if not line is String:
					continue
				var said: String = ClientLines.feminine(line) if ClientLines.is_female(variant) else String(line)
				said = ClientLines.voice(ClientLines.fill(said, things[n % 3]), variant, rng, [20.0, 50.0, 90.0][n % 3])
				n += 1
				if _english(said) and not _english(Lang._unmark(Lang._now._exact.get(line, ""))):
					left[said] = 1
	_list("kwestie po angielsku", left, n)


func _reviews(rng: RandomNumberGenerator) -> void:
	var left: Dictionary = {}
	var tonya: Dictionary = {}
	var n: int = 0
	for voice in ClientLines.VOICES:
		if not ReviewWriter.OPEN.has(voice):      # drogowcy nie bywają klientami, więc nie piszą opinii
			continue
		var vars: Dictionary = {"ekipa": "guys", "name": "Mrs. Kowalski", "items": "old TV, couch and armchair", "ritems": "couch", "firma": "FurniTrans", "loot": "lamp", "worst": "armchair",
				"zl": "1250", "min": "4", "n_missing": "3", "n_police": "2", "n_peds": "5", "n_crash": "7", "n_throw": "33"}
		for key: String in ReviewWriter.EVENTS:
			for pool: Array in [ReviewWriter.EVENTS[key], (ReviewWriter.VOICE_EVENTS[voice] as Dictionary).get(key, [])]:
				for line: String in pool:
					var stars: int = rng.randi_range(1, 5)
					var text: String = " ".join([ReviewWriter._pick(rng, ReviewWriter.OPEN[voice][stars]), ReviewWriter._fill(line, vars), ReviewWriter._fill(ReviewWriter._pick(rng, ReviewWriter.CLOSE[voice][stars]), vars)])
					n += 1
					if _english(text):
						(tonya if voice == ClientLines.TONYA else left)[text] = 1
	_list("opinie po angielsku (Tonya celowo wtrąca: %d)" % tonya.size(), left, n)
	print("  przykład: ", Lang.t("My furniture flew 33 feet. No parachute and no respect."))


func _pools(d: Dictionary) -> Array:
	var out: Array = []
	for v: Variant in d.values():
		if v is Array:
			out.append(v)
		elif v is Dictionary:
			out.append_array(_pools(v))
	return out


## Po polsku nie ma słów "the", "you", "and"... (wtręty Tonyi i taryfiarza się nie liczą).
func _english(line: String) -> bool:
	var pl: String = " " + Lang.t(line).to_lower() + " "
	for w: String in [" the ", " and ", " you ", " is ", " my ", " it's ", " of ", " i'm "]:
		if pl.contains(w):
			return true
	return pl.strip_edges() == Lang._unmark(line).to_lower() and line.count(" ") > 2


func _list(what: String, left: Dictionary, n: int) -> void:
	_ok("%s: %d z %d" % [what, left.size(), n], left.size() <= n * 0.015)              # Tonya celowo wtrąca po angielsku
	for k: String in left.keys().slice(0, 25):
		print("    ", k, "  ->  ", Lang.t(k))


func _same(what: String, got: String, want: String) -> void:
	_ok(what + ("" if got == want else "   jest: %s   miało być: %s" % [got, want]), got == want)


func _ok(what: String, good: bool) -> void:
	print("  ", "ok   " if good else "ŹLE  ", what)
	bad += int(not good)
