class_name HeistCatalog
extends RefCounted
## Nocne roboty z darkwebu ("Cicha Noc"): które domy, kto w nich śpi, co jest warte wyniesienia i jakie wymówki działają.
## Kontrakt to zwykłe zlecenie (słownik jak z JobBoard, pole heist = true), tylko bez adresu docelowego: łupy jadą do Siedziby.
## Wszystko wynika z id ("h<ziarno>_<numer domu>"), więc u każdego gracza jest takie samo.
##
## Pola domu: scene, title, note (ogłoszenie), hint (plotka: podpowiedź do wymówki), risk 1..5, rep (wymagane zaufanie),
##   owners  - domownicy: variant (Pedestrian.VARIANTS), name, bed (slot łóżka) albo post (punkty obchodu), good / bad (wymówki),
##             ears (jak dobrze słyszy), pace (jak szybko goni)
##   doors   - drzwi na dwór (zamknięte na klucz), padlock - te z nich, które mają kłódkę        keys  - gdzie mógł zostać klucz [rodzaj, x, y, z]
##   safe    - sejf [x, y, z, obrót]                     phone - skrzynka telefoniczna na ścianie [x, y, z, obrót]
##   night   - ile sekund od wejścia do świtu (dla dwóch osób)
##   alarm   - panel alarmu [x, y, z, obrót] albo brak   prize - rzecz, o którą chodzi zleceniodawcy {slot, text, pay}
## Współrzędne w układzie domu (front do -Z).

const PREFIX: String = "h"
const SCENE: String = "res://scenes/houses/%s.tscn"

## Wymówki na pytanie "a wy co tu robicie?!" (id -> co mówi gracz).
const EXCUSES: Dictionary = {
	"przeprowadzka": "Nocna przeprowadzka, -50%",
	"rodzina": "Rodzina nas przysłała",
	"gaz": "Pogotowie gazowe!",
	"telewizja": "Ukryta kamera, uśmiech!",
	"sen": "To się tylko śni",
	"remont": "Ekipa od remontu",
}

const TARGETS: Array[Dictionary] = [
	{"id": "tesciowa", "title": "Domek teściowej", "risk": 1, "rep": 0, "night": 480.0,
		"note": "Zleca zięć. Teściowa pożyczyła jego maszynę do szycia w 2009 i twierdzi, że to prezent. Śpi mocno, chrapie głośno.",
		"hint": "Wierzy w każde słowo rodziny. Gazowników kiedyś pogoniła miotłą.",
		"owners": [{"variant": 2, "name": "Teściowa Halina", "bed": "Lozko", "good": ["rodzina", "sen"], "bad": ["gaz", "remont"], "ears": 0.8, "pace": 1.0}],
		"doors": ["DrzwiWejsciowe", "DrzwiTaras"], "keys": [["wycieraczka", 0.12, 0.185, -3.95], ["doniczka", 1.0, 0.16, -3.8], ["krasnal", -4.0, 0.12, 4.75]],
		"safe": [5.55, 0.17, 0.05, 180.0], "phone": [1.75, 1.25, 4.2, 0.0],
		"prize": {"slot": "Maszyna", "text": "maszyna do szycia zięcia", "pay": 1500}},
	{"id": "babcia", "title": "Dom babci zbieraczki", "risk": 2, "rep": 0, "night": 450.0,
		"note": "Babcia nie wyrzuciła niczego od 1961. W tym wieku nawet sterta gazet jest antykiem. Podłoga skrzypi, sztuczna szczęka śpi osobno.",
		"hint": "Ogląda telewizję dzień i noc. O remoncie nawet nie wspominajcie.",
		"owners": [{"variant": 2, "name": "Babcia Genia", "bed": "Lozko", "good": ["telewizja", "sen"], "bad": ["remont", "przeprowadzka"], "ears": 1.1, "pace": 0.95}],
		"doors": ["DrzwiWejsciowe", "DrzwiTylne"], "keys": [["wycieraczka", 0.0, 0.345, -3.95], ["doniczka", 1.05, 0.33, -3.85], ["krasnal", 1.6, 0.0, 4.7]], "safe": [4.98, 0.32, -0.50, 180.0], "phone": [1.05, 1.35, 4.5, 0.0],
		"prize": {"slot": "", "kind": "m_gramofon", "text": "gramofon z oryginalną igłą", "pay": 2200}},
	{"id": "rozwod", "title": "Dom w trakcie rozwodu", "risk": 3, "rep": 3, "night": 540.0,
		"note": "Ona śpi na górze, on na dole. Każde pomyśli, że to drugie wynosi meble. Z tego da się żyć.",
		"hint": "Oboje czekają, aż ktoś wreszcie zabierze rzeczy tego drugiego: przeprowadzka brzmi jak spełnienie marzeń.",
		"owners": [{"variant": 5, "name": "Ona", "bed": "Lozko", "good": ["przeprowadzka"], "bad": ["rodzina", "telewizja"], "ears": 1.0, "pace": 1.1},
				{"variant": 1, "name": "On", "bed": "", "sofa": "m_kanapa", "good": ["przeprowadzka", "remont"], "bad": ["sen", "rodzina"], "ears": 0.7, "pace": 1.15}],
		"doors": ["DrzwiWejsciowe", "DrzwiTaras", "DrzwiGaraz"], "padlock": "DrzwiGaraz", "keys": [["wycieraczka", 0.0, 0.150, -3.95], ["doniczka", 0.85, 0.145, -3.85]], "safe": [-1.9, 2.95, 1.40, 0.0], "phone": [-0.2, 1.25, 4.8, 0.0],
		"prize": {"slot": "", "kind": "m_puchar", "text": "puchar mistrza osiedla", "pay": 3200}},
	{"id": "willa", "title": "Willa influencerki", "risk": 4, "rep": 8, "night": 540.0,
		"note": "Alarm, basen i ani jednej zasłony. Właścicielka śpi dla urody, ale telefon ładuje przy uchu. Tylko nie wejdźcie jej w kadr.",
		"hint": "Za występ w telewizji odda wszystko. Rodzina zawsze czegoś od niej chce.",
		"owners": [{"variant": 11, "name": "Klaudia, 2 mln obserwujących", "bed": "Lozko", "good": ["telewizja"], "bad": ["rodzina", "gaz"], "ears": 1.2, "pace": 1.2}],
		"doors": ["DrzwiWejsciowe", "DrzwiBasen", "DrzwiTarasGora"], "keys": [["wycieraczka", -2.35, 0.615, -3.50], ["doniczka", -1.40, 0.61, -3.35]], "safe": [-3.48, 3.45, 2.4, 270.0], "phone": [-0.6, 1.9, 4.6, 0.0], "alarm": [-2.6, 2.05, -2.15, 90.0],
		"prize": {"slot": "", "kind": "m_popiersie", "text": "popiersie w okularach", "pay": 5200}},
]

## Paser: jaką część wartości daje za mebel albo sprzęt (drobiazgi mają własne stawki w LootCatalog).
const RATES: Dictionary = {"Elektronika": 0.35, "Obrazy i antyki": 0.25, "Rowery i sprzęt": 0.30, "Meble": 0.15}
const ELECTRONICS: Array[String] = ["telewizor", "komputer", "laptop", "konsola", "sprzet_audio", "gramofon", "mikrofal", "serwer", "drukarka", "ekspres", "monitor", "lampa_ring", "radio"]
const ANTIQUES: Array[String] = ["obraz", "zegar", "witryna", "kredens", "sekretarzyk", "wazon", "popiersie", "maszyna", "puchar", "krasnal", "portret", "fortepian",
		"pianino", "wiolonczela", "akordeon", "gitara", "globus", "skrzynia", "trybik", "lustro"]
const SPORTS: Array[String] = ["rower", "hantle", "bieznia", "grill"]

static var _jobs: Dictionary = {}


## Czas od wejścia do świtu [s] dla dwóch osób (HeistSession wydłuża go samotnikom).
static func night_time(job: Dictionary) -> float:
	return float(target(job).get("night", 480.0))


static func is_heist(job_id: String) -> bool:
	return job_id.begins_with(PREFIX) and job_id.length() > 1 and job_id[1].is_valid_int()


## Cztery roboty na dziś: zawsze jest choć jedna dla świeżaków.
static func contracts(seed_value: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in TARGETS.size():
		var job: Dictionary = get_job("%s%d_%d" % [PREFIX, seed_value, i])
		if not job.is_empty():
			out.append(job)
	return out


static func get_job(job_id: String) -> Dictionary:
	if not is_heist(job_id):
		return {}
	if _jobs.has(job_id):
		return _jobs[job_id]
	var bits: PackedStringArray = job_id.substr(1).split("_")
	if bits.size() != 2 or int(bits[1]) >= TARGETS.size():
		return {}
	var job: Dictionary = _make(job_id, TARGETS[int(bits[1])])
	if _jobs.size() > 16:
		_jobs.clear()
	_jobs[job_id] = job
	return job


static func _make(job_id: String, t: Dictionary) -> Dictionary:
	var path: String = SCENE % t["id"]
	var info: Dictionary = {}
	for h: Dictionary in JobBoard.houses():
		if h["path"] == path:
			info = h
	if info.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([job_id, "wlam"])
	var items: Array = []
	var supports: Dictionary = {}
	for s: Dictionary in info["layouts"][0]["slots"]:
		var it: Dictionary = ItemCatalog.roll_item(s["kind"], rng, s["only"])
		if it.is_empty():
			continue
		it["slot"] = s["path"]
		it["node"] = String(s["path"]).get_file()
		it["required"] = false
		items.append(it)
		if s["support"] != "":
			supports[s["support"]] = true
	var prize: Dictionary = (t["prize"] as Dictionary).duplicate()
	for it: Dictionary in items:
		if prize.has("node"):
			break
		if it["node"] == prize["slot"] or (prize["slot"] == "" and it["kind"] == prize.get("kind", "")):
			prize["node"] = it["node"]
			prize["name"] = it["name"]
	var tools: Array = ["gloves", "lockpick"]          # co radzi zleceniodawca (karta na darkwebie)
	if int(t["risk"]) >= 2:
		tools.append("balaclava")
	if t.has("padlock"):
		tools.append("bolt_cutter")
	if t.has("alarm"):
		tools.append("alarm_jammer")
	if not (t["safe"] as Array).is_empty():
		tools.append("safe_drill")
	var job: Dictionary = {"id": job_id, "tools": tools, "fee": int(prize["pay"]), "heist": true, "target": t["id"], "title": t["title"], "note": t["note"], "hint": t["hint"], "risk": t["risk"], "rep": t["rep"],
			"pickup": {"scene": path, "layout": 0, "name": info["name"], "district": info["district"]}, "items": items, "scrap": false, "prize": prize,
			"key": rng.randi_range(0, maxi((t["keys"] as Array).size() - 1, 0)), "address": _address(rng)}
	job["loot"] = _loot(rng, items, supports, int(info.get("kitchen", 0)), int(t["risk"]), not (t["safe"] as Array).is_empty())
	var worth: float = float(prize["pay"])
	for it: Dictionary in items:
		worth += sale_price(it["kind"], int(it["value"])) * 0.5       # wszystkiego i tak nikt nie wyniesie
	for lt: Dictionary in job["loot"]:
		worth += LootCatalog.fence_price(lt["kind"], int(lt["value"]))
	job["value"] = roundi(worth / 100.0) * 100
	return job


static func target(job: Dictionary) -> Dictionary:
	for t: Dictionary in TARGETS:
		if t["id"] == job.get("target", ""):
			return t
	return {}


static func _address(rng: RandomNumberGenerator) -> String:
	var streets: Array[String] = ["Lipowa", "Słoneczna", "Akacjowa", "Ogrodowa", "Kwiatowa", "Polna", "Sosnowa", "Wiśniowa", "Cicha", "Jaśminowa"]
	return "ul. %s %d" % [streets[rng.randi_range(0, streets.size() - 1)], rng.randi_range(2, 48)]


## Drobiazgi: więcej niż w dzień, w szufladach i na wierzchu; w sejfie gotówka i biżuteria (on = SAFE).
const SAFE: String = "@sejf"


static func _loot(rng: RandomNumberGenerator, items: Array, supports: Dictionary, kitchen: int, risk: int, safe: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var drawers: Array = []
	for it: Dictionary in items:
		for i in int(Storage.MODELS.get(String(it["model"]), 0)):
			drawers.append([it["node"], i])
	for i in kitchen:
		drawers.append([LootCatalog.HOUSE, i])
	var tops: Array = items.filter(func(it: Dictionary) -> bool: return not supports.has(it["slot"]))
	var used: Dictionary = {}
	for i in 5 + risk:
		var kind: String = LootCatalog._pick_kind(rng, false)
		var small: bool = bool(LootCatalog.KINDS[kind].get("small", false))
		if small and not drawers.is_empty() and rng.randf() < 0.65:
			out.append(LootCatalog._entry(rng, out.size(), kind, drawers.pop_at(rng.randi_range(0, drawers.size() - 1))))
			continue
		var spots: Array = tops.filter(func(it: Dictionary) -> bool:
			return not used.has(it["node"]) and String(it["kind"]).trim_prefix("m_") in (LootCatalog.KINDS[kind]["on"] as Array) and LootCatalog._fits(kind, String(it["model"])))
		if not spots.is_empty():
			var spot: Dictionary = spots[rng.randi_range(0, spots.size() - 1)]
			used[spot["node"]] = true
			out.append(LootCatalog._entry(rng, out.size(), kind, [spot["node"], -1]))
	for kind: String in ["teeth", "album", "remote"]:
		if drawers.size() > 1 and rng.randf() < 0.4:
			out.append(LootCatalog._entry(rng, out.size(), kind, drawers.pop_at(rng.randi_range(0, drawers.size() - 1))))
	if safe:
		for i in 3:
			var lt: Dictionary = LootCatalog._entry(rng, out.size(), ["cash", "cash", "watch"][i], [SAFE, 0])
			lt["value"] = roundi(rng.randf_range(500.0, 900.0) * (0.7 + 0.4 * risk) / 50.0) * 50
			lt["yaw"] = [0.0, 0.25, -0.1][i]
			lt["shift"] = [Vector3(-0.085, 0, 0), Vector3(-0.085, 0.085, 0), Vector3(0.11, 0, 0)][i]
			out.append(lt)
	return out


## Ile paser da za mebel albo sprzęt.
static func category(kind: String) -> String:
	var k: String = kind.trim_prefix("m_")
	for pair: Array in [["Elektronika", ELECTRONICS], ["Obrazy i antyki", ANTIQUES], ["Rowery i sprzęt", SPORTS]]:
		for part: String in pair[1]:
			if k.begins_with(part):
				return pair[0]
	return "Meble"


static func sale_price(kind: String, value: int) -> int:
	return roundi(value * float(RATES[category(kind)]) / 10.0) * 10
