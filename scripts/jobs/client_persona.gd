class_name ClientPersona
extends RefCounted
## Klient zlecenia: wygląd (model przechodnia - Pedestrian.VARIANTS) i ksywka pasująca do postaci.
## Ta sama osoba jest na karcie zlecenia i wystawia opinię po robocie (ReviewWriter).
##   {variant: int, name: String, look: int (ziarno zdjęcia: obrót, tło), trait: String}
## Charakter (TRAITS) widać na karcie zlecenia - od niego zależy, co klient robi w mieszkaniu
## (JobClient), jak szybko się wkurza i co z tego ma firma (premie przy rozliczeniu).

## Ziomek (czapka, fioletowa koszula, łańcuch) - ksywki z ulicy i z rapu.
const NAMES_ZIOMEK: Array[String] = ["Big Jay", "Lil Tony", "Jamal from Eighth Street", "Darnell", "MC Kwame",
		"Young Malik", "Trey", "Kev-O", "Big Marcus", "Tyrone", "DJ Trunk Space", "Smooth Jerome",
		"Kenny From the Block Over", "Lil Darius", "Ice Kofi", "Big Dawg Ade", "Jayden Two Bucks",
		"Slim Tayo", "Notoriously Nate", "Lil Bonsu"]
## Kark (łysy, podkoszulek) - ksywki z siłowni, z rejonu i spod celi.
const NAMES_KARK: Array[String] = ["Manny", "Eddie", "Shaun", "The Boar", "Bull", "Shiny Pete", "Tank", "Fat Rick",
		"Matty Muscle", "Jaws", "Razor", "Youngblood", "Sausage", "Stan the Bandit", "Neck",
		"Speed Bag Sal", "Wally Chest Day", "Bolo", "Little Mario", "Ted Barbell"]
## Babcia (kok, okulary, bordowy sweter, laska) - pani z ławki pod blokiem.
const NAMES_BABCIA: Array[String] = ["Miss Doris", "Grandma Edna", "Mrs. Kowalski", "Grandma Mabel",
		"Miss Bernice", "Grandma Stella", "Mrs. Weaver on Three", "Aunt Dottie", "Grandma Gene",
		"Miss Irene", "Grandma Helen", "Mrs. Mitchell", "Grandma Barb", "Mrs. Lodge from Number Seven",
		"Grandma Kay", "Miss Hedwig", "Grandma Wanda", "Miss Sophie From the Bench", "Grandma Terry", "Miss Gladys"]
## Grubas (brzuch, podkoszulek w plamach, dresy, klapki ze skarpetami) - pan spod Żabki, z kanapy i z grilla.
const NAMES_GRUBAS: Array[String] = ["Hal", "Randall", "Mike the Belly", "Hank", "Tubs", "Rick From the Corner Store",
		"Stanley", "Doug", "Wally Burrito", "Chris on Three", "Mitch", "Lester Couch", "Jerry Grill",
		"Andy", "Stu Cold One", "Darren", "Teddy Ribs", "Joe", "Wes", "Ed Remote"]
## Nerd (grube okulary, sweter w romby, etui z długopisami) - pierwszy raz wyprowadza się od mamy.
const NAMES_NERD: Array[String] = ["Kasper", "The IT Guy", "Bart the Computer Kid", "Simon From the Basement", "Matthew",
		"Jacob Four-Eyes", "Sebastian From IT", "Christian", "Davey", "Tom Open Source", "Mr. Programmer", "Little Pete",
		"Max Pixel", "Luke Spreadsheet", "Cameron Modem", "Adrian", "Martin From the Server Room", "Walter Wi-Fi",
		"Patrick Ctrl+Z", "Simon Figurine"]
## Tonya (fioletowy dres, kok, różowe paznokcie) - z Los Angeles, od dwudziestu lat na polskim osiedlu.
const NAMES_TONYA: Array[String] = ["Tonya", "Tonya From Eight", "Tasha", "Monique", "Keisha", "Denise the Nail Lady",
		"Tonya Jackson", "Latoya", "Yolanda", "Tamika", "Rhonda", "Vanessa", "Crystal", "Miss Angela", "Jasmine",
		"Renee", "Kim", "Shante", "Tonya Nails", "Miss Monique"]

## Szef (kaszkiet, ciemne okulary, złoty łańcuch, sweter w fale) - nigdy nie podnosi głosu, a i tak wszyscy słuchają.
const NAMES_SZEF: Array[String] = ["Big Moe", "The Laundromat Godfather", "Big Lou", "Extra Large", "Papa Curtis",
		"Big Otis", "President Leroy", "Don Marcellus", "Fat Bass", "Fat Reggie", "Uncle Cedric", "Big Earl",
		"Golden Vernon", "Mr. Calm", "King Clarence", "DJ Cheesecake", "Sweater Joe", "The Brooklyn Chairman",
		"Tony Three Laundromats", "Big Wendell"]
## Taryfiarz (kowbojski kapelusz, wąs, koszula w kratę) - złotówa z Guadalajary, zna każdy skrót i ma kuzyna od wszystkiego.
const NAMES_TARYFIARZ: Array[String] = ["Don Pedro", "Señor Gómez", "Paco Shortcut", "Pablo Taxi", "Don Ernesto",
		"Uncle Chucho", "Ramírez Night Rate", "El Bigote", "Miguel From the Cab Stand", "Don Hernando", "José Detour",
		"Mister Sánchez", "Rodrigo No Change", "Felipe Five Minutes", "Raúl the Hat", "Don Alfonso", "Diego Freeway",
		"Señor Taximeter", "Manolo From the Station", "Black Mustache"]
## Turysta (kapelusik, okrągłe okulary, aparat na brzuchu, skarpety do sandałów) - zachwycony wszystkim, gada bez przerwy.
const NAMES_TURYSTA: Array[String] = ["Mr. Li", "Mr. Wang From the Tour", "Mr. Chen", "Director Zhang", "Uncle Liu",
		"Mr. Huang", "Mr. Zhao Two Lenses", "Mr. Wu", "Mr. Lin Five Stars", "Manager Sun", "Mr. Zhou",
		"Mr. Xu the Photographer", "Director Gao", "Mr. Ma One More", "Mr. Guo", "Uncle Deng", "Mr. Feng",
		"Mr. Song With a Guidebook", "Mr. Tang", "Mr. Hu in Sandals"]
## Ważniak (garnitur, krawat, łysina, złoty zegarek) - zna wszystkich świętych, tylko nikt od niego nie odbiera.
const NAMES_WAZNIAK: Array[String] = ["The Director", "HOA Chairman", "President Barnaby", "Counselor Whiskers",
		"Councilman Second Ballot", "Director of the Department of Matters", "The Chief of Something", "President of the Co-op", "Manager of Managers",
		"Almost-Senator Richard", "Director Gold Watch", "Deputy Deputy", "Mr. Consul (Honorary)", "Counselor Bartholomew",
		"President of Himself", "Mr. Minutes", "Vice President of Neckties", "Director Wesley Procedure",
		"Mr. Do You Know Who I Am", "Chancellor of Stairwell B"]
## Janusz (garnitur, wąs, gniazdo na czubku głowy, zegarek na mankiecie, teczka) - prezes firmy Januszex: najniższa krajowa,
## owocowe czwartki i wszystko w koszty.
const NAMES_JANUSZ: Array[String] = ["Gary", "Gary Gross", "Chris Net", "Zach Invoice",
		"Boyd Investments", "President Stan", "Andy Pallet", "Mario Lease", "Hank Wholesale", "Tad Grant",
		"Wally Import-Export", "Myron Tax", "Jerry Lowest Bid", "Edward Expense", "Director Zane",
		"Les Freelance", "Casey Overtime", "Richard Deposit", "CEO Roman", "Gary Unlimited, Inc."]
## Influ (różowe futerko, szpilki, okulary na włosach) - żyje ze współprac i kodów rabatowych, mąż trzyma lampę.
const NAMES_INFLU: Array[String] = ["Claudia Glow", "Madison Reach", "Sandra the Unboxer", "Vicky Hashtag",
		"Olivia Collab", "Patty Reel", "Amelia Stories", "Roxanne Promo Code", "Jessica Filter", "Angelica Live",
		"Vanessa Gifted", "Veronica Before and After", "Julia From the Story", "Karina Link in Bio", "Natalie Sponsored", "Ola Follow",
		"Marcy Algorithm", "Lena Hit the Bell", "Sarah Golden Hour", "Blanca Unfollow", "Justa", "Angela", "Jessica",
		"Patty", "Sandra", "Madison", "Justa Official", "Angela Glow", "Jessica No Filter", "Patty Promo Code",
		"Sandra Lifestyle", "Madison Reels", "Angelica Whisper of Luxury", "Roxanne Giveaway", "Vanessa Broken Nail",
		"Olivia Story", "Claudia Golden Hour", "Jessica Collab", "Maya From the Maldives", "Justa Almost a Million"]
const NAMES_MAFIOZO: Array[String] = ["Don Steve", "Don Cardboard", "Sal Suspenders", "Rocco the Quiet", "Gino the Trunk", "Marcello Alibi",
		"Carmine the Hat", "Angelo No Address", "Dino the Rugs", "Bruno Concrete", "Silvio the Ring", "Enzo I Wasn't There", "Nino Pinstripe",
		"Tommy Two Notebooks", "Frankie Violin Case", "Don Favor", "Lorenzo Back Room", "Aldo Olive Oil", "Rico From the Right Window", "Uncle Carmine",
		"Don Tomato", "Luciano Cufflinks", "Steve Smith (really)", "Steve From Ohio", "Guido the Witness", "Paolo Three Passports", "Don Snitch",
		"Mario Silence", "Vinnie the Tie", "Nobody Important"]
const NAMES_DZIADEK: Array[String] = ["Mr. Nathan", "Nathan Hinge", "Simon the Wardrobe Man", "Grandpa Simon", "Isaac Doorknob", "Joseph Shellac",
		"Samuel Oak", "Samuel From the Workshop", "David Plane", "Jacob Dowel", "Master Jacob", "Benjamin Veneer", "Elias Drawer", "Mr. Elias", "Abram Sideboard", "Master Abram",
		"Henry Lacquer", "Aaron the Chair Man", "Grandpa Aaron", "Leon Tape Measure", "Leon Dead Level", "Moses Woodstain", "Solomon Footstool", "Reuben Fireside",
		"Mr. Maurice", "Maurice It'll Come in Handy", "Grandpa Box of String", "Hinge and Son", "Mr. Benjamin (I'll Fix It)", "Nathan No Hurry"]
const NAMES_DILER: Array[String] = ["Kyle I'm Not Holding", "Hood", "Quiet Matty", "A Friend of a Friend", "Little Rat", "Patrick Package", "Young Meetup", "Jake No Receipt", "Alan Oregano",
		"Gray Smoke", "Ralph Never Met Him", "Three Phones", "Bart Since Thursday", "Marvin (Not Kyle)", "Dominic Two for One", "Cam Fanny Pack", "Mr. Nobody",
		"Luke Be There in Five", "Block Three", "Perry Five Minutes", "Chris Good Deal", "Jumpy Alex", "David Around the Corner", "Victor Beef Stick",
		"Conrad Free Sample", "Mysterious Tim", "Igor I Owe You", "Mikey From the Stairwell", "Burner Number", "Greg Allergies"]
const NAMES_ZUL: Array[String] = ["Stan Plastic Bag", "Old Mitch", "Hank From the Station", "Rick Eighty Proof", "Stu Park Bench", "Wally Tin Can", "Casey Point Two", "Eddie Bottle Cap",
		"Lucian From Stairwell B", "Chester Two Bucks", "Marion Yesterday", "Jerry One More", "Bo Cork", "Lester Slight Lean", "Professor Brandy",
		"Gene No Chaser", "Ted Hiccup", "Walt on Credit"]

## Charaktery klientów:
##   name, short (opis na karcie), plus / minus (zaleta i wada na karcie), anger (jak szybko się
##   wkurza - mnożnik złych wydarzeń), calm (jak szybko mu przechodzi - nastrój na sekundę
##   w stronę MOOD_REST), share (jak często się trafia).
const TRAITS: Dictionary = {
	"nerwus": {"name": "Short Fuse", "short": "Follows you around, rushes you and gets underfoot.",
			"plus": "pays extra for a fast job (+15%)", "minus": "loses his temper in a flash",
			"anger": 1.8, "calm": 0.03, "share": 1.0, "color": Color(0.93, 0.36, 0.3)},
	"wyluz": {"name": "Laid-Back", "short": "Stands aside and stays out of the way. Not much bothers him.",
			"plus": "+20% time for the job", "minus": "a symbolic tip at best",
			"anger": 0.5, "calm": 0.12, "share": 1.0, "color": Color(0.35, 0.75, 0.45)},
	"pedant": {"name": "Neat Freak", "short": "Watches your hands and makes sure everything stands straight.",
			"plus": "+15% if everything's in the right place", "minus": "every scratch hurts him twice as much",
			"anger": 1.2, "calm": 0.05, "share": 0.9, "color": Color(0.35, 0.55, 0.9)},
	"gadula": {"name": "Chatterbox", "short": "Follows you around and talks. Nonstop. About everything.",
			"plus": "when happy, buys you a round (+10%)", "minus": "chats you up and gets underfoot",
			"anger": 0.7, "calm": 0.08, "share": 0.9, "color": Color(0.85, 0.6, 0.2)},
	"sknera": {"name": "Tightwad", "short": "Stands in the doorway and counts every dollar.",
			"plus": "half the usual penalty for being late", "minus": "counts damage at x1.5, never tips",
			"anger": 1.0, "calm": 0.05, "share": 0.8, "color": Color(0.6, 0.5, 0.35)},
	"pomocny": {"name": "Handyman", "short": "Itching to help. Carries small stuff out of the house himself.",
			"plus": "carries small items out for you", "minus": "sometimes drops one",
			"anger": 0.9, "calm": 0.07, "share": 0.8, "color": Color(0.65, 0.4, 0.8)},
}
## Wyluzowany: tyle razy więcej czasu na zlecenie.
const CALM_TIME: float = 1.2
const TRAIT_ORDER: Array[String] = ["nerwus", "wyluz", "pedant", "gadula", "sknera", "pomocny"]


static func names_for(variant: int) -> Array[String]:
	return [NAMES_ZIOMEK, NAMES_KARK, NAMES_BABCIA, NAMES_GRUBAS, NAMES_NERD, NAMES_TONYA,
			NAMES_SZEF, NAMES_TARYFIARZ, NAMES_TURYSTA, NAMES_WAZNIAK,
			NAMES_JANUSZ, NAMES_INFLU, NAMES_MAFIOZO, NAMES_DZIADEK, NAMES_DILER, NAMES_ZUL][clampi(variant, 0, 15)]


## Losuje klienta (rng zlecenia - u wszystkich graczy ten sam).
static func roll(rng: RandomNumberGenerator) -> Dictionary:
	var total: float = 0.0
	for v: Dictionary in Pedestrian.VARIANTS:
		total += float(v.get("client_share", v["share"]))
	var r: float = rng.randf() * total
	var variant: int = 0
	for i in Pedestrian.VARIANTS.size():
		r -= float(Pedestrian.VARIANTS[i].get("client_share", Pedestrian.VARIANTS[i]["share"]))
		if r <= 0.0:
			variant = i
			break
	var pool: Array[String] = names_for(variant)
	var look: int = rng.randi_range(1, 999999)
	while variant == ClientLines.DZIADEK and trait_for(look) == "sknera":  # on nie skąpi, on naprawia
		look = rng.randi_range(1, 999999)
	return {"variant": variant, "name": pool[rng.randi_range(0, pool.size() - 1)],
			"look": look, "trait": trait_for(look)}


## Dom z własnym klientem (JobHouse.mission_client): zawsze ta sama osoba w swoich kolorach, charakter zostaje wylosowany.
static func cast(client: Dictionary, kind: String, who: String) -> Dictionary:
	for i in Pedestrian.VARIANTS.size():
		if kind != "" and Pedestrian.VARIANTS[i]["name"] == kind:
			client["variant"] = i
			client["look"] = PedLook.plain_look(i)
			client["name"] = who if who != "" else names_for(i)[0]
	return client


## Charakter z ziarna klienta (bez dodatkowego losowania - starsze zlecenia też go mają).
static func trait_for(look: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash(look * 92821 + 17)
	var total: float = 0.0
	for id: String in TRAIT_ORDER:
		total += float(TRAITS[id]["share"])
	var x: float = r.randf() * total
	for id: String in TRAIT_ORDER:
		x -= float(TRAITS[id]["share"])
		if x <= 0.0:
			return id
	return TRAIT_ORDER[0]


## Charakter klienta ze zlecenia (id z TRAITS).
static func trait_of(job: Dictionary) -> String:
	var c: Dictionary = of(job)
	return String(c.get("trait", trait_for(int(c.get("look", 1)))))


static func trait_info(id: String) -> Dictionary:
	return TRAITS.get(id, TRAITS["wyluz"])


## Klient ze zlecenia (starsze zapisy bez klienta - zastępczy, stały dla tytułu).
static func of(job: Dictionary) -> Dictionary:
	if job.has("client"):
		return job["client"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(job.get("description", "")))
	return roll(rng)
