extends Node
## Dane do symulacji pieniędzy (tools/balans/ekonomia.py): prawdziwe oferty z giełdy dla rang i wszystkie ceny, w JSON-ie.
## godot --headless --path . res://tools/preview/economy_dump.tscn -- <plik.json> <pierwsze ziarno> <dni na rangę> <ranga> [ranga ...]


func _ready() -> void:
	TestCompany.open()
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var out: Dictionary = {"days": {}, "parts": {}, "gear": {}, "rates": Company.LOAN_RATES, "step": ProgressCatalog.PAY_STEP, "start": Company.START_MONEY, "need": ProgressCatalog.RANKS.map(func(r: Dictionary) -> int: return r["need"])}
	for c: Dictionary in UpgradeCatalog.CATEGORIES:
		out["parts"][c["id"]] = {"tiered": c.get("tiered", false), "levels": range(1, UpgradeCatalog.level_count(c["id"])).map(func(l: int) -> Array:
			return [int(UpgradeCatalog.level(c["id"], l).get("price", 0)), ProgressCatalog.rank_for(ProgressCatalog.part(c["id"], l)), not DeedCatalog.for_part(c["id"], l).is_empty()])}
	for id: String in GearCatalog.ITEMS:
		var g: Dictionary = GearCatalog.ITEMS[id]
		if not g.get("black", false):
			out["gear"][id] = [g["price"], ProgressCatalog.rank_for("gear:" + id), g["uses"]]
	for r: String in a.slice(3):
		out["days"][r] = []
		for k in int(a[2]):
			out["days"][r].append(JobBoard.generate(int(a[1]) + k, int(r), int(r)).map(func(o: Dictionary) -> Array:
				return [roundi(JobCatalog.perfect_pay(o) / (1.0 + float(o["renown"]))), int(o["level"]), o["tender"], JobBoard.house_id(o["pickup"]["scene"])]))
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	get_tree().quit()
