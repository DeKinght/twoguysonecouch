class_name ClientPersona
extends RefCounted
## Klient zlecenia: wygląd (model przechodnia - Pedestrian.VARIANTS) i ksywka pasująca do postaci.
## Ta sama osoba jest na karcie zlecenia i wystawia opinię po robocie (ReviewWriter).
##   {variant: int, name: String, look: int (ziarno selfie: poza, tło, kadr)}

## Ziomek (czapka, fioletowa koszula, łańcuch) - ksywki z ulicy i z rapu.
const NAMES_ZIOMEK: Array[String] = ["Big Jay", "Lil Tony", "Dżamal z Pragi", "Darnell", "MC Kwame",
		"Young Malik", "Dre", "Kevo z Bałut", "Biggie Marcus", "Tyrone", "DJ Shaq", "Smooth Jerome",
		"Kendrick z Nowej Huty", "Lil Darius", "Ice Kofi", "Big Dawg Ade", "Jayden 2 Złote",
		"Slim Tayo", "Notorious Nate", "Lil Bonsu"]
## Kark (łysy, podkoszulek) - ksywki z siłowni, z rejonu i spod celi.
const NAMES_KARK: Array[String] = ["Maniu", "Adi", "Seba", "Dzik", "Byku", "Łysy", "Kafar", "Gruby Rysiek",
		"Mati Mięsień", "Szczena", "Brzytwa", "Młody z Rejonu", "Kiełbasa", "Zdzichu Bandzior", "Kark",
		"Grucha", "Waldi Klata", "Bolo", "Mariuszek", "Tadek Sztanga"]


static func names_for(variant: int) -> Array[String]:
	return NAMES_KARK if variant == 1 else NAMES_ZIOMEK


## Losuje klienta (rng zlecenia - u wszystkich graczy ten sam).
static func roll(rng: RandomNumberGenerator) -> Dictionary:
	var total: float = 0.0
	for v: Dictionary in Pedestrian.VARIANTS:
		total += float(v["share"])
	var r: float = rng.randf() * total
	var variant: int = 0
	for i in Pedestrian.VARIANTS.size():
		r -= float(Pedestrian.VARIANTS[i]["share"])
		if r <= 0.0:
			variant = i
			break
	var pool: Array[String] = names_for(variant)
	return {"variant": variant, "name": pool[rng.randi_range(0, pool.size() - 1)],
			"look": rng.randi_range(1, 999999)}


## Klient ze zlecenia (starsze zapisy bez klienta - zastępczy, stały dla tytułu).
static func of(job: Dictionary) -> Dictionary:
	if job.has("client"):
		return job["client"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(job.get("description", "")))
	return roll(rng)


## Gest klienta na zdjęciu zlecenia - z tego, jakie to zlecenie:
## przetarg -> pięść w górę, dużo rzeczy -> łapie się za głowę, wysokie piętra -> facepalm,
## szkło -> grozi palcem, drobnica -> ręce na biodrach, reszta -> macha.
##   {pose, boxes}
static func job_mood(job: Dictionary) -> Dictionary:
	var required: Array = JobCatalog.required_items(job)
	var floors: int = 0
	var fragile: bool = false
	for it: Dictionary in required:
		floors = maxi(floors, maxi(int(it.get("floor_from", 0)), int(it.get("floor_to", 0))))
		fragile = fragile or String(it.get("label", "")) != ""
	var pose: String = "wave"
	if job.get("tender", false):
		pose = "fist"
	elif required.size() >= 12:
		pose = "head"
	elif floors >= 2:
		pose = "facepalm"
	elif fragile:
		pose = "point"
	elif required.size() <= 5:
		pose = "hips"
	return {"pose": pose, "boxes": required.size()}
