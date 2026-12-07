class_name ReviewWriter
extends RefCounted
## Opinia klienta po zleceniu (liczy host): gwiazdki i tekst nawiązujący do tego, co się działo.
##
## Gwiazdki: z wypłaty względem idealnej (w niej są już szkody, braki, rzeczy nie na miejscu
## i spóźnienie), do tego kradzież (−1) i szybka robota (+½).
## Tekst: powitanie (w stylu klienta - ziomek / kark, ClientPersona) + 1-3 zdania o wydarzeniach
## (najważniejsze pierwsze: kradzież, zniszczenia, braki...) + pożegnanie zależne od gwiazdek.
##
## ctx (JobComputer, host): job, result (JobCatalog.compute_result), time_left, damage (zł, bez
## kradzieży), worst (najbardziej obita rzecz), destroyed / stolen (nazwy), events (JobSession),
## stats (zsumowane statystyki ekipy z AwardTracker).

## Wypłata / idealna wypłata, od której jest 1 i 5 gwiazdek.
const PAY_SHARE_MIN: float = 0.2
const PAY_SHARE_MAX: float = 0.95
## Szybka robota: wszystko dowiezione i zostało tyle czasu (część limitu).
const FAST_SHARE: float = 0.35

const OPEN: Dictionary = {
	0: {  # ziomek
		5: ["Yo, sztos ekipa, szacun ziomki.", "Mordeczki odjebały robotę jak trzeba.", "Bracie, czyste złoto, nie ściemniam."],
		4: ["Ogólnie git, ziomki dowieźli.", "Spoko ekipa, nie pierdolę.", "Było fresh, prawie bez wtopy."],
		3: ["No tak średnio na jeża, ziomki.", "Ani sztos, ani dramat. Takie se.", "Bywało lepiej, bywało gorzej, yo."],
		2: ["Ziom, co to kurwa miało być?", "Słabo, mordo, słabiutko.", "Kurwa, ziomki, ogarnijcie się."],
		1: ["Ja pierdolę, najgorsza ekipa w tym mieście.", "Zero szacunku, zero skilla, zero wszystkiego.", "Yo, to był jakiś pranking? Bo nie wierzę."],
	},
	1: {  # kark
		5: ["Kierowniku, pełen szacun, chłopaki jak z wojska.", "Byku, robota czysta jak łza.", "Szacunek na dzielni, chłopaki znają fach."],
		4: ["Dobra robota chłopaki, piątka na rejonie.", "Może być, nie ma się co spinać.", "Konkretnie, po męsku, bez pierdolenia."],
		3: ["Takie se. Na dzielni widziałem lepszych.", "Ani ziębi, ani grzeje, kierowniku.", "No dobra, mogło być gorzej. Ale też lepiej."],
		2: ["Chłopaki, wy tak na serio?", "Słabizna, kierowniku. Słabizna.", "Ja się pytam, kto was tego uczył?"],
		1: ["Frajerzy, nie fachowcy.", "Jak was jeszcze raz zobaczę na rejonie, to pogadamy inaczej.", "Kurwa mać, takiej amatorki dawno nie widziałem."],
	},
}

const CLOSE: Dictionary = {
	0: {
		5: ["Polecam na sto pro, peace.", "Wbijajcie częściej, ziomki.", "Pięć gwiazdek i żółwik."],
		4: ["Następnym razem będzie full wypas.", "Daję cztery, bo piąta za pizzę, której nie było."],
		3: ["Zobaczymy następnym razem, yo.", "Trzy gwiazdki i ani jednej więcej."],
		2: ["Nie polecam, chyba że ktoś lubi cierpieć.", "Dwie gwiazdki z litości."],
		1: ["Omijać szerokim łukiem, ziomy.", "Oddawajcie hajs, serio.", "Jedna gwiazdka, bo zera się nie da."],
	},
	1: {
		5: ["Polecam. Jak coś, mówcie że od {name}.", "Jak ktoś wam podskoczy, to dzwońcie.", "Tak się robi robotę, byku."],
		4: ["Następnym razem bez tych numerów i będzie piątka.", "Dobra, piwo się należy."],
		3: ["Trzy gwiazdki. Nie dyskutuję.", "Może być. Ale tylko może."],
		2: ["Nie polecam, kierowniku.", "Dwie gwiazdki i tak za dużo."],
		1: ["Omijać. A jak się nie da, to biec.", "Szef firmy niech do mnie zadzwoni. Pogadamy.", "Jedna gwiazdka i wpierdol w gratisie."],
	},
}

## Wydarzenia: [klucz, waga (kolejność), teksty]. {ekipa} {item} {items} {worst} {n} {zl} {min} {name}
const EVENTS: Dictionary = {
	"stolen": ["Jakiś typ zawinął mi sprzed nosa – {items} – a {ekipa} stali jak słupy soli.",
			"Zniknęło mi z chodnika: {items}. Złodziej spierdolił, a ja zostałem z niczym.",
			"Kurwa, w biały dzień poszło z ulicy: {items}. Kto zostawia rzeczy na chodniku?!"],
	"thief_scared": ["Plus za to, że pogoniliście złodzieja. Spierdalał, aż się kurzyło.",
			"Widziałem akcję ze złodziejem, {ekipa} spłoszyli go jak gołębia."],
	"destroyed": ["{Items} – w drzazgi. To była pamiątka po babci, kurwa!",
			"Zamawiałem przeprowadzkę, a nie rozbiórkę. RIP: {items}.",
			"Rozpierdolone w drobny mak: {items}. Brawo, kurwa, brawo."],
	"damage_heavy": ["Połowa rzeczy wygląda, jakby przeszła przez wojnę. Szkody na {zl} zł.",
			"Najbardziej poobijane: {worst}. Kto tym, kurwa, rzucał o ścianę?",
			"{zl} zł strat. Za tyle to ja bym sam przeniósł, na plecach."],
	"damage_some": ["Parę rys tu i tam, najbardziej poobijane: {worst}. Przeżyję.",
			"{Worst} ma nowe wgniecenia. Dzięki, kurwa.", "Drobne obicia na {zl} zł. Przeżyję."],
	"no_damage": ["Ani jednej ryski, jak w muzeum.", "Wszystko całe, nawet szklanki. Szok.",
			"Nic nie stłukli. Pierwszy raz w życiu coś takiego widzę."],
	"missing": ["W starym mieszkaniu dalej czeka rzeczy: {n}. Mam je sobie sam przenieść?",
			"Zapomnieli {n} rzeczy. Chyba na pamiątkę zostawili.",
			"Brakuje mi {n} rzeczy. Gdzie one są, w lombardzie?"],
	"nothing": ["Nic nie dowieźli. NIC. Przyjechali, pokręcili się i pojechali.",
			"Mieszkanie dalej puste. Wpuściłem ich chyba tylko na kawę."],
	"unplaced": ["Wszystko rzucone byle gdzie, szafa na środku salonu.",
			"Meble stoją jak po trzęsieniu ziemi, nic na swoim miejscu."],
	"all_placed": ["Każdy mebel na swoim miejscu, jakby od linijki.",
			"Poustawiali wszystko jak w katalogu z Ikei."],
	"late": ["Spóźnieni jak PKP w zimie.", "Umawiałem się na dziś, nie na przyszły tydzień.",
			"Czekałem tyle, że zdążyłem się zestarzeć."],
	"fast": ["Uwinęli się w {min} min, szacun.", "Szybciej niż kurier z pizzą.",
			"Ledwo herbatę zaparzyłem, a tu już po robocie."],
	"peds_hit": ["Przechodniów potrąconych po drodze: {n}. Nie moja sprawa, ale sąsiadka już dzwoni na policję.",
			"Busem wjechali w ludzi jak w kręgle. Strike'ów: {n}.",
			"Widziałem, jak przechodnie fruwali spod tego waszego busa. Liczyłem: {n}."],
	"van_crashes": ["Busem jeździli jak po wódzie. Dzwonów naliczyłem: {n}.",
			"Ten wasz bus ma więcej wgnieceń niż moja stara Corsa."],
	"run_over": ["Jeden drugiego przejechał busem. Własnego kumpla, kurwa.",
			"Widziałem, jak jeden leżał pod busem. Normalna firma."],
	"beer": ["Piwko w trakcie roboty? A mnie nie poczęstowali, chuje.",
			"Widziałem, jak żłopią browara na moim podwórku."],
	"smoke": ["Jarali fajki na mojej klatce, cała klatka śmierdzi.",
			"Co chwilę przerwa na szluga. Rak płuc się sam nie zrobi."],
	"pee": ["Jeden odlał się w moim ogródku. Widziałem, kurwa, wszystko widziałem.",
			"Kto sika na tuje sąsiada? Wasz pracownik, o tak."],
	"fart": ["W nowym mieszkaniu śmierdzi, jakby coś tam zdechło. Dzięki, chłopaki."],
	"nap": ["Jeden uciął sobie drzemkę na środku roboty. Na mój koszt."],
	"knockdowns": ["Co chwilę któryś leżał na glebie. Pijani czy jak?",
			"Wywalali się częściej niż piłkarze w polu karnym."],
	"throw": ["Rzucali moimi rzeczami na {n} metrów. To nie olimpiada, kurwa.",
			"Moje meble latały jak w kreskówce. {n} metrów, mierzyłem."],
	"partner_drops": ["Jeden puścił, drugi nie utrzymał – i mebel na ziemi. Klasyka."],
	"drift": ["Drifty busem pod moim blokiem? Szanuję, ale kurwa."],
	"shoves": ["Popychali ludzi na chodniku jak w tramwaju w godzinach szczytu."],
}

## Kolejność ważności (pierwsze trafiają do opinii na pewno, dalsze - jak starczy miejsca).
const PRIORITY: Array[String] = ["nothing", "stolen", "destroyed", "damage_heavy", "peds_hit", "run_over",
		"missing", "late", "pee", "thief_scared", "beer", "van_crashes", "throw", "smoke", "fart", "nap",
		"drift", "knockdowns", "partner_drops", "shoves", "unplaced", "damage_some", "fast", "all_placed",
		"no_damage"]
## Ile zdań o wydarzeniach (najwyżej).
const MAX_EVENTS: int = 3


static func write(ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var job: Dictionary = ctx.get("job", {})
	var result: Dictionary = ctx.get("result", {})
	var client: Dictionary = ClientPersona.of(job)
	var stars: int = stars_for(ctx)
	var voice: int = clampi(int(client.get("variant", 0)), 0, 1)
	var vars: Dictionary = _vars(ctx, client, voice)
	var parts: PackedStringArray = []
	parts.append(_pick(rng, OPEN[voice][stars]))
	var picked: int = 0
	for key in _events(ctx):
		if picked >= MAX_EVENTS:
			break
		parts.append(_fill(_pick(rng, EVENTS[key]), vars))
		picked += 1
	parts.append(_fill(_pick(rng, CLOSE[voice][stars]), vars))
	return {
		"stars": stars,
		"text": " ".join(parts),
		"name": client.get("name", "Klient"),
		"variant": voice,
		"look": int(client.get("look", 1)),
		"title": result.get("title", job.get("title", "Przeprowadzka")),
		"pay": int(result.get("total_pay", 0)),
		"t": int(Time.get_unix_time_from_system()),
	}


static func stars_for(ctx: Dictionary) -> int:
	var job: Dictionary = ctx.get("job", {})
	var result: Dictionary = ctx.get("result", {})
	if int(result.get("delivered", 0)) == 0:
		return 1
	var perfect: float = maxf(float(JobCatalog.perfect_pay(job)), 1.0)
	var share: float = float(result.get("total_pay", 0)) / perfect
	var score: float = 1.0 + 4.0 * clampf((share - PAY_SHARE_MIN) / (PAY_SHARE_MAX - PAY_SHARE_MIN), 0.0, 1.0)
	if not (ctx.get("stolen", []) as Array).is_empty():
		score -= 1.0
	if _fast(ctx):
		score += 0.5
	return clampi(roundi(score), 1, 5)


static func _fast(ctx: Dictionary) -> bool:
	var result: Dictionary = ctx.get("result", {})
	var limit: float = JobCatalog.time_limit(ctx.get("job", {}))
	return not result.get("late", false) and int(result.get("delivered", 0)) >= int(result.get("total", 1)) \
			and float(ctx.get("time_left", 0.0)) >= limit * FAST_SHARE


## Wydarzenia, które pasują do tego zlecenia (w kolejności ważności).
static func _events(ctx: Dictionary) -> Array[String]:
	var result: Dictionary = ctx.get("result", {})
	var st: Dictionary = ctx.get("stats", {})
	var ev: Dictionary = ctx.get("events", {})
	var cargo: float = maxf(float(JobCatalog.cargo_value(ctx.get("job", {}))), 1.0)
	var damage: float = float(ctx.get("damage", 0))
	var delivered: int = int(result.get("delivered", 0))
	var total: int = int(result.get("total", 0))
	var placed: int = int(result.get("placed", 0))
	var on: Dictionary = {
		"nothing": delivered == 0,
		"stolen": not (ctx.get("stolen", []) as Array).is_empty(),
		"thief_scared": int(ev.get("thief_scared", 0)) > 0,
		"destroyed": not (ctx.get("destroyed", []) as Array).is_empty(),
		"damage_heavy": damage >= cargo * 0.2,
		"damage_some": damage > 0.0 and damage < cargo * 0.2 and String(ctx.get("worst", "")) != "",
		"no_damage": damage <= 0.0 and delivered > 0,
		"missing": delivered > 0 and delivered < total,
		"unplaced": delivered > 0 and placed < delivered * 0.5,
		"all_placed": total > 0 and placed >= total,
		"late": result.get("late", false),
		"fast": _fast(ctx),
		"peds_hit": int(ev.get("peds_hit", 0)) > 0,
		"van_crashes": float(st.get("van_crashes", 0.0)) >= 3.0,
		"run_over": float(st.get("run_over", 0.0)) >= 1.0,
		"beer": float(st.get("emote_beer", 0.0)) >= 1.0,
		"smoke": float(st.get("emote_smoke", 0.0)) >= 1.0,
		"pee": float(st.get("emote_pee", 0.0)) >= 1.0,
		"fart": float(st.get("emote_fart", 0.0)) >= 2.0,
		"nap": float(st.get("emote_nap", 0.0)) >= 1.0,
		"knockdowns": float(st.get("knockdowns", 0.0)) >= 4.0,
		"throw": float(st.get("throw_dist", 0.0)) >= 8.0,
		"partner_drops": float(st.get("partner_drops", 0.0)) >= 2.0,
		"drift": float(st.get("drift_time", 0.0)) >= 5.0,
		"shoves": float(st.get("shoves", 0.0)) >= 6.0,
	}
	var out: Array[String] = []
	for key: String in PRIORITY:
		if on.get(key, false):
			out.append(key)
	return out


static func _vars(ctx: Dictionary, client: Dictionary, voice: int) -> Dictionary:
	var result: Dictionary = ctx.get("result", {})
	var st: Dictionary = ctx.get("stats", {})
	var ev: Dictionary = ctx.get("events", {})
	var stolen: Array = ctx.get("stolen", [])
	var destroyed: Array = ctx.get("destroyed", [])
	var limit: float = JobCatalog.time_limit(ctx.get("job", {}))
	var used_min: int = maxi(1, roundi((limit - float(ctx.get("time_left", 0.0))) / 60.0))
	var n: int = int(result.get("total", 0)) - int(result.get("delivered", 0))
	return {
		"ekipa": "chłopaki" if voice == 1 else "ziomki",
		"name": client.get("name", ""),
		"items": _list(stolen if not stolen.is_empty() else destroyed),
		"worst": String(ctx.get("worst", "")).to_lower(),
		"zl": str(int(ctx.get("damage", 0))),
		"min": str(used_min),
		"n_missing": str(n),
		"n_peds": str(int(ev.get("peds_hit", 0))),
		"n_crash": str(int(st.get("van_crashes", 0.0))),
		"n_throw": str(roundi(float(st.get("throw_dist", 0.0)))),
	}


## Podstawia {zmienne}. {n} zależy od zdania (braki / przechodnie / dzwony / metry), {Items} / {Worst}
## - z wielkiej litery (na początku zdania).
static func _fill(text: String, vars: Dictionary) -> String:
	var n: String = vars["n_missing"]
	var low: String = text.to_lower()
	if "przechodni" in low or "strike" in low:
		n = vars["n_peds"]
	elif "dzwon" in low:
		n = vars["n_crash"]
	elif "metr" in low:
		n = vars["n_throw"]
	var out: String = text.replace("{n}", n)
	for key: String in ["items", "worst"]:
		var v: String = vars[key]
		out = out.replace("{%s}" % key.capitalize(), v.left(1).to_upper() + v.substr(1))
	for key: String in vars:
		out = out.replace("{%s}" % key, str(vars[key]))
	return out


## "lampka", "lampka i radio", "lampka, radio i laptop" (małymi literami).
static func _list(names: Array) -> String:
	var low: PackedStringArray = []
	for nm in names:
		var s: String = String(nm).to_lower()
		if not s in low:
			low.append(s)
	if low.size() <= 1:
		return low[0] if low.size() == 1 else ""
	return ", ".join(low.slice(0, low.size() - 1)) + " i " + low[-1]


static func _pick(rng: RandomNumberGenerator, options: Array) -> String:
	return options[rng.randi_range(0, options.size() - 1)]
