class_name ClientPersona
extends RefCounted
## Klient zlecenia: wygląd (model przechodnia - Pedestrian.VARIANTS) i ksywka pasująca do postaci.
## Ta sama osoba jest na karcie zlecenia i wystawia opinię po robocie (ReviewWriter).
##   {variant: int, name: String, look: int (ziarno zdjęcia: obrót, tło), trait: String}
## Charakter (TRAITS) widać na karcie zlecenia - od niego zależy, co klient robi w mieszkaniu
## (JobClient), jak szybko się wkurza i co z tego ma firma (premie przy rozliczeniu).

## Ziomek (czapka, fioletowa koszula, łańcuch) - ksywki z ulicy i z rapu.
const NAMES_ZIOMEK: Array[String] = ["Big Jay", "Lil Overdraft", "MC Zero Plays", "Featuring Nobody", "DJ Quiet Hours", "MC Mom's Asleep", "Ten-Year Demo",
		"Chain on Layaway", "Kev Almost Platinum", "King of Stairwell C", "Unsigned Darnell", "Lil Autotune"]
## Kark (łysy, podkoszulek) - ksywki z siłowni, z rejonu i spod celi.
const NAMES_KARK: Array[String] = ["Shaun Good Behavior", "Razor (Barber)", "Bull in Therapy", "Tank, Kindergarten Security", "Matty Skipped Leg Day",
		"Ted He Fell", "Little Mario Loves His Mom", "Eddie Creatine", "Rick on Probation", "The Boar", "Sausage",
		"Speed Bag Sal"]
## Babcia (kok, okulary, bordowy sweter, laska) - pani z ławki pod blokiem.
const NAMES_BABCIA: Array[String] = ["Miss Doris", "Mrs. Kowalski, Surveillance", "Aunt Dottie Changed the Will", "Grandma Stella, Twice Widowed",
		"Miss Irene, Anonymous Tip", "Grandma Gene Moonshine", "Grandma Helen Off-Prescription", "Grandma Barb All In",
		"Mrs. Weaver Called the Landlord", "Grandma Edna Saw That", "Miss Sophie From the Bench", "Miss Hedwig Back in My Day"]
## Grubas (brzuch, podkoszulek w plamach, dresy, klapki ze skarpetami) - pan spod Żabki, z kanapy i z grilla.
const NAMES_GRUBAS: Array[String] = ["Mike Starting Monday", "Randall Sick Leave", "Hank, Armchair Coach", "Lester Couch", "Hal Seconds", "Ed Remote",
		"Jerry Grill", "Doug Pulled Something", "Stu Cold One", "Chris Elevator's Out", "Teddy Ribs", "Wally One Size Up"]
## Nerd (grube okulary, sweter w romby, etui z długopisami) - pierwszy raz wyprowadza się od mamy.
const NAMES_NERD: Array[String] = ["Davey Technically", "Kasper First Laundry", "Christian, Senior Intern", "Matthew the Moderator", "Walter Crypto",
		"Sebastian Prefers Email", "Patrick Don't Touch the Figurines", "Luke Spreadsheet", "Simon From the Basement",
		"Martin From the Server Room", "Cameron Off and On Again", "Tom Linux"]
## Tonya (fioletowy dres, kok, różowe paznokcie) - z Los Angeles, od dwudziestu lat na polskim osiedlu.
const NAMES_TONYA: Array[String] = ["Tonya", "Randy's Widow (Randy's Fine)", "Yolanda No Walk-Ins", "Keisha Heard Everything", "Vanessa Just Being Honest",
		"Miss Angela Wants the Manager", "Denise, Manager of Everything", "Rhonda Two Stars", "Latoya, Divorce Pending",
		"Kim Not My Business", "Monique Gel", "Crystal, Three Husbands Later"]

## Szef (kaszkiet, ciemne okulary, złoty łańcuch, sweter w fale) - nigdy nie podnosi głosu, a i tak wszyscy słuchają.
const NAMES_SZEF: Array[String] = ["Big Moe", "Tony Three Laundromats", "Marcellus Clean Cash", "Papa Curtis, Philanthropist",
		"Big Otis, Retired (Allegedly)", "Mr. Calm", "Leroy Don't Ask", "Big Lou No Receipt", "Uncle Cedric Does Favors",
		"The Foundation Chairman", "Vernon Tumble Dry", "Sweater Joe"]
## Taryfiarz (kowbojski kapelusz, wąs, koszula w kratę) - złotówa z Guadalajary, zna każdy skrót i ma kuzyna od wszystkiego.
const NAMES_TARYFIARZ: Array[String] = ["Don Pedro", "Paco Scenic Route", "Felipe Card Reader's Down", "Rodrigo No Change", "Miguel Two Minutes Away",
		"Manolo Conversation Fee", "Diego Yellow Means Go", "José Detour", "Ramírez Night Rate", "Señor Taximeter",
		"Cousin Chucho", "Raúl Last Fare"]
## Turysta (kapelusik, okrągłe okulary, aparat na brzuchu, skarpety do sandałów) - zachwycony wszystkim, gada bez przerwy.
const NAMES_TURYSTA: Array[String] = ["Mr. Li, 4,000 Photos", "Mr. Wang Lost His Tour", "Mr. Chen One More", "Mr. Wu, Memory Full",
		"Director Zhang on Vacation", "Manager Sun, Out of Office", "Mr. Guo All-Inclusive", "Mr. Huang, Flash On",
		"Uncle Liu Five Stars", "Mr. Tang Fridge Magnet", "Mr. Feng, Socks and Sandals", "Mr. Zhou Standing in Traffic"]
## Ważniak (garnitur, krawat, łysina, złoty zegarek) - zna wszystkich świętych, tylko nikt od niego nie odbiera.
const NAMES_WAZNIAK: Array[String] = ["Director Pending Inquiry", "Senator Don't Recall", "President of Himself", "Deputy Deputy", "Counselor Limitations",
		"Chief Not My Department", "President Barnaby, Call You Back", "Almost-Senator Richard", "Counselor No Charges Filed",
		"Chairman of the Committee Committee", "Mr. Consul (Honorary)", "Chancellor of Stairwell B"]
## Janusz (garnitur, wąs, gniazdo na czubku głowy, zegarek na mankiecie, teczka) - prezes firmy Januszex: najniższa krajowa,
## owocowe czwartki i wszystko w koszty.
const NAMES_JANUSZ: Array[String] = ["President Stan, We're a Family Here", "Les, Wife's Company", "Casey Unpaid Overtime", "Richard Third Bankruptcy",
		"Chris Under the Table", "Andy Contract Tomorrow", "Edward Pizza Friday", "Zach Invoice", "Gary Gross", "Tad Grant",
		"Myron Tax-Free", "Gary Unlimited, Inc."]
## Influ (różowe futerko, szpilki, okulary na włosach) - żyje ze współprac i kodów rabatowych, mąż trzyma lampę.
const NAMES_INFLU: Array[String] = ["Claudia Glow", "Vanessa Pays in Exposure", "Roxanne Apology Video", "Madison Bought Followers",
		"Karina No Filter (Filter)", "Maya From the Maldives (Backdrop)", "Jessica Promo Code", "Patty Detox Tea",
		"Angelica, Life Coach", "Justa Almost a Million", "Olivia Paid Partnership", "Sandra, Husband Holds the Light"]
const NAMES_MAFIOZO: Array[String] = ["Steve From Ohio", "Steve Smith (Really)", "Guido Changed His Statement", "Vinnie Coincidence",
		"Carmine Workplace Accident", "Enzo I Wasn't There", "Marcello Alibi", "Bruno Concrete", "Gino the Trunk",
		"Paolo Three Passports", "Rocco the Quiet", "Nobody Important"]
const NAMES_DZIADEK: Array[String] = ["Hinge & Son (Son Declined)", "David Nine Fingers", "Leon Two Millimeters Off", "Abram Glue It Tomorrow",
		"Elias Crooked Floor", "Benjamin Don't Touch That", "Samuel Solid Wood", "Aaron the Chair Man (Standing)",
		"Maurice It'll Come in Handy", "Jacob They Don't Make Them", "Nathan Hinge", "Isaac Doorknob"]
const NAMES_DILER: Array[String] = ["Kyle I'm Not Holding", "Marvin (Not Kyle)", "Conrad Personal Use", "Jake Supplements", "Ralph Never Met Him",
		"Alan Oregano", "Luke Be There in Five", "A Friend of a Friend", "Three Phones", "Igor I Owe You", "Jumpy Alex",
		"Greg Allergies"]
const NAMES_ZUL: Array[String] = ["Jerry, Former CEO", "Rick Quits Tomorrow", "Wally Bus Fare", "Professor Brandy", "Marion Yesterday",
		"Casey Point Two", "Gene No Chaser", "Walt on Credit", "Lester Slight Lean", "Lucian From Stairwell B",
		"Stu Park Bench", "Stan Plastic Bag"]
const NAMES_ROBOTNIK: Array[String] = ["Kid With a Shovel", "Ronnie on Break", "Kyle First Day", "Danny Eleven Cones", "Fifth Guy Watching", "Tyler Back in Five", "Boss's Nephew",
		"Bobby Trial Period", "Jimmy Wrong Pipe", "Shovel Steve", "Travis Monday Morning", "Cody Hit a Cable", "Wes Detour", "Luke Until Friday"]
const NAMES_BRYGADZISTA: Array[String] = ["Foreman Mustache", "Frank Crooked Again", "Boss Seven A.M.", "Big Hank Asphalt", "Chester Bad Back", "Walter Where's the Kid", "Norman By Friday",
		"Gus Second Bratwurst", "Earl Load-Bearing", "Ray Spirit Level", "Vern Thermos", "Roy Four Years to Go", "Lou Detour", "Otto Concrete"]
const NAMES_KAMERDYNER: Array[String] = ["Mortimer, Some Assembly Required"]
const NAMES_PIMP: Array[String] = ["Silky From the Velvet Paw", "Leopard Lenny", "Velvet Vic", "Smooth Operator Stan", "Daddy Longcoat", "Mister Ten Percent", "Priscilla's Plus One",
		"Disco Maurice", "Feather in the Hat", "Lilac Cadillac", "Fur in July", "Three-Ring Ray", "Johnny Warm Milk"]
const NAMES_MOHEROWA: Array[String] = ["Agnes Behind the Curtain", "Mrs. Pruitt, Block Watch", "Miss Bernice, Third Window", "Gladys Writes It Down", "Mrs. Mohair, Apartment One",
		"Ethel, Anonymous and Concerned", "Muriel Has Your Plate Number", "Wilma From the Board", "Mrs. Fitch, Crime Desk",
		"Beatrice, Ear to the Wall", "Mildred Saw You Park", "Opal, Notebook Twelve"]
const NAMES_PROFESOR: Array[String] = ["Professor Emeritus", "Dr. Footnote", "Professor Whitmore, Ph.D.", "See You In September", "Mr. Bartholomew, Read Everything",
		"The Man With Four Thousand Books", "Professor Actually", "Lecture Hall B", "Professor Aldous, Retired (Twice)", "It's In The Syllabus",
		"Emeritus With A Watch", "Chalk In The Pocket"]
const NAMES_LISTONOSZ: Array[String] = ["Two Rings Ted", "Mr. Gus, Route Nine", "Postman Percy", "Slip-in-the-Door Stan", "Registered Ronald", "Wally Wrong Address", "Return-to-Sender Ray",
		"Bitten Nine Times", "Uncle Envelope", "Chester No Signature", "Rain-or-Shine Roy", "Sorry We Missed You"]
const NAMES_GLINIARZ: Array[String] = ["Officer Johnson", "Officer Williams", "Sergeant Jackson", "Officer Washington", "Sergeant Brooks", "Officer Robinson", "Officer Banks",
		"Officer Coleman", "Sergeant Harris", "Officer Price", "Officer Jefferson", "Lieutenant Greene", "Officer Walker", "Sergeant Bryant"]

## Charaktery klientów:
##   name, short (opis na karcie), plus / minus (zaleta i wada na karcie), anger (jak szybko się
##   wkurza - mnożnik złych wydarzeń), calm (jak szybko mu przechodzi - nastrój na sekundę
##   w stronę MOOD_REST), share (jak często się trafia).
const TRAITS: Dictionary = {
	"nerwus": {"name": "Short Fuse", "short": "Follows you around, rushes you and gets underfoot.",
			"plus": "pays extra for a fast job (+15%)", "minus": "loses it in a flash",
			"anger": 1.8, "calm": 0.03, "share": 1.0, "color": Color(0.93, 0.36, 0.3)},
	"wyluz": {"name": "Laid-Back", "short": "Stands aside and stays out of the way. Not much bothers him.",
			"plus": "+20% time for the job", "minus": "a symbolic tip at best",
			"anger": 0.5, "calm": 0.12, "share": 1.0, "color": Color(0.35, 0.75, 0.45)},
	"pedant": {"name": "Neat Freak", "short": "Watches your hands and makes sure everything stands straight.",
			"plus": "+15% if everything's in the right place", "minus": "every scratch hurts twice as much",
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
			NAMES_JANUSZ, NAMES_INFLU, NAMES_MAFIOZO, NAMES_DZIADEK, NAMES_DILER, NAMES_ZUL, NAMES_ROBOTNIK, NAMES_BRYGADZISTA,
			NAMES_KAMERDYNER, NAMES_PIMP, NAMES_MOHEROWA, NAMES_PROFESOR, NAMES_LISTONOSZ, NAMES_GLINIARZ][clampi(variant, 0, 23)]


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
	var look: int = rng.randi_range(1, 999999)
	if variant in Pedestrian.GRANNIES:
		variant = Pedestrian.granny(look)
	var pool: Array[String] = names_for(variant)
	while variant == ClientLines.DZIADEK and trait_for(look) == "sknera":  # on nie skąpi, on naprawia
		look = rng.randi_range(1, 999999)
	return {"variant": variant, "name": pool[rng.randi_range(0, pool.size() - 1)],
			"look": look, "trait": trait_for(look)}


## Dom z pasującym klientem (JobHouse.mission_client). Z imieniem: zawsze ta sama osoba w swoich kolorach. Bez imienia: jedna z podanych postaci
## (wpisana kilka razy trafia się częściej) z losową ksywką. Losuje z ziarna wyglądu, więc reszta zlecenia się od tego nie zmienia, a charakter zostaje wylosowany.
static func cast(client: Dictionary, kinds: String, who: String) -> Dictionary:
	var pool: Array[int] = []
	for i in Pedestrian.VARIANTS.size():
		for k in kinds.split(",", false).count(Pedestrian.VARIANTS[i]["name"]):
			pool.append(i)
	if pool.is_empty():
		return client
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([client["look"], "klient"])
	var v: int = pool[rng.randi_range(0, pool.size() - 1)]
	if v in Pedestrian.GRANNIES and who == "":
		v = Pedestrian.granny(int(client["look"]))
	client["variant"] = v
	if v == ClientLines.KAMERDYNER:      # kamerdyner nie pogania i nie liczy drobnych: albo pomaga nosić, albo pilnuje, żeby stało równo
		client["trait"] = "pomocny" if rng.randf() < 0.65 else "pedant"
	if who != "":
		client["look"] = PedLook.plain_look(v)
		client["name"] = who
		return client
	client["name"] = names_for(v)[rng.randi_range(0, names_for(v).size() - 1)]
	if v == ClientLines.DZIADEK and client["trait"] == "sknera":
		client["trait"] = "pomocny"      # on nie skąpi, on naprawia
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
