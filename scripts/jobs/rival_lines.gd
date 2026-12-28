class_name RivalLines
extends RefCounted
## Co gada ekipa konkurencji (RivalCrew). {firma} - ich firma, {rzecz} - to, co niosą albo co im zabrano.
## Kwestie wspólne są bez końcówek rodzaju (mówi je i kark, i pani Tonya); swoje ma część postaci (BY_VARIANT).

const LINES: Dictionary = {
	"arrive": [
		"Dzień dobry, {firma}! My też po te graty!",
		"Szybko, szybko! Zanim się te patałachy skapną!",
		"To ten adres! Bierzemy, co się rusza!",
		"Klient zmienił zdanie! Tylko jeszcze o tym nie wie!",
		"Spokojnie, my tylko pomagamy! Do NASZEGO busa!",
		"{firma}, transport ekspresowy! Wasze meble, nasz bus!",
	],
	"take": [
		"{rzecz}? Biorę! Kto pierwszy, ten lepszy!",
		"O, {rzecz}! Ładnie się to sprzeda!",
		"Nikt nie pilnuje, znaczy niczyje!",
		"Cicho, udawaj, że to nasze!",
		"{rzecz} jedzie z nami! Bez faktury!",
		"Klient się nie obrazi. Klient nie patrzy.",
	],
	"duo": [
		"Łap za drugi koniec! Na trzy! Trzy!",
		"Od siebie! Od SIEBIE, kurwa! Od drugiego siebie!",
		"Tyłem idę, to mów, jak coś będzie! Nie teraz, wcześniej!",
		"Ciężkie jak cholera! Znaczy drogie!",
		"Uważaj na futrynę! A dobra, chuj z futryną, nie nasza!",
	],
	"loaded": [
		"Jest! Następny!",
		"{rzecz} już w busie. Zlecenie robi się samo!",
		"Miejsca jeszcze od groma, dawaj dalej!",
		"I to się nazywa logistyka!",
	],
	"grabbed": [
		"Ej! Oddawaj, to już nasze!",
		"Zostaw to! My to pierwsi ukradliśmy!",
		"Łapy przy sobie, złodzieju! Ty kradniesz nasze kradzione!",
		"Halo! {rzecz} to już nasz towar!",
	],
	"shove": [
		"Spierdalaj od naszego busa!",
		"Masz! {firma} pozdrawia!",
		"Kurwa, przeprowadzka to sport kontaktowy!",
		"A to za podkupienie klienta!",
	],
	"knocked": [
		"Ała! To jest wypadek przy pracy! Ja mam BHP!",
		"Kurwa, moje plecy! Ja z tego żyję!",
		"Tego nie było w umowie! W ogóle nie ma żadnej umowy!",
		"Jeszcze raz mnie tkniesz, to pożałujesz!",
	],
	"partner": [
		"Ej! Co robisz mojemu człowiekowi?!",
		"Kurwa, a kto teraz weźmie drugi koniec?!",
		"Wstawaj, wstawaj! Płacą nam od sztuki!",
		"Bijesz tragarza? Tragarza?! Bez serca jesteś!",
	],
	"beaten": [
		"Dobra, dobra! Spadamy! Szef mi tyle nie płaci!",
		"Pierdolę, wracam na magazyn!",
		"Bez kasku i dodatku szkodliwego dalej nie robię!",
		"Oni są pojebani! Do busa!",
	],
	"inside": [
		"Wypierdalaj z naszej paki!",
		"Ej, to nie taksówka! Wysiadka!",
		"Pasażerów nie bierzemy!",
	],
	"leave": [
		"Starczy! Zawijamy się!",
		"Do busa! Zanim zadzwonią po policję!",
		"Koniec szychty! Dzięki za współpracę, frajerzy!",
	],
	"give_up": [
		"Bierzcie te graty i się udławcie!",
		"Macie! I tak to był szmelc!",
		"Dobra, oddajemy! Tylko już nie bijcie!",
	],
	"escape": [
		"Do zobaczenia na giełdzie, leszcze!",
		"Dzięki za załadunek! Polecamy się!",
		"{firma} pozdrawia! Pa!",
	],
	"rammed": [
		"Ej! To jest bus w leasingu!",
		"Pojebało was?! Z tyłu są meble!",
		"Klapa się otworzyła! Kurwa, KLAPA!",
	],
	"empty": [
		"Nic tu nie ma, wszystko już wynieśli!",
		"Spóźniliśmy się, kurwa. Zawracaj!",
	],
	"talk": [
		"My tu normalnie pracujemy. Papiery? Jakie papiery?",
		"Nie gadam z konkurencją. Szef zabronił.",
		"To jest ten... no... serwis mebli. Zabieramy do mycia.",
		"Ty nosisz, ja noszę, wszyscy nosimy. Po co te nerwy?",
	],
}

## Swoje kwestie: rodzaj postaci (Pedestrian.VARIANTS) -> klucz -> linijki.
const BY_VARIANT: Dictionary = {
	"ziomek": {
		"take": ["Yo, {rzecz} idzie ze mną, nie ma lipy!"],
		"knocked": ["Bracie, tak się nie robi, no!"],
		"beaten": ["Dobra ziomek, peace, zawijam się!"],
	},
	"kark": {
		"take": ["Ja to jedną ręką ogarniam. Patrz, kurwa."],
		"grabbed": ["Oddawaj, bo ci te wąsy wyrwę! Nie masz? To urosną i wyrwę!"],
		"beaten": ["Mam kontuzję barku! Od siłowni, nie od ciebie!"],
	},
	"grubas": {
		"take": ["Biorę {rzecz}. I przerwę też zaraz biorę."],
		"knocked": ["Moja kanapka! Leżałem na niej!"],
		"beaten": ["Koniec! Ja się dziś nabiegałem za cały rok!"],
	},
	"nerd": {
		"take": ["Według arkusza {rzecz} nie ma właściciela. Sam robiłem arkusz."],
		"knocked": ["Moje okulary! To jest atak na sprzęt medyczny!"],
		"beaten": ["Prawdopodobieństwo sukcesu spadło do zera. Uciekam!"],
	},
	"tonya": {
		"take": ["Uh-huh, {rzecz} jedzie z Tonyą, nie patrz tak!"],
		"knocked": ["Oh HELL no! Ty wiesz, ile ja mam do fryzjera?!"],
		"beaten": ["Whatever! Ja tu tylko na zastępstwie jestem!"],
	},
	"boss": {
		"take": ["Spokojnie. Szef to zabiera. Bez pośpiechu."],
		"knocked": ["Yo... pobrudziłeś garnitur roboczy. To był błąd."],
		"beaten": ["Dobra. Szef wie, kiedy zejść ze sceny."],
	},
	"taryfiarz": {
		"take": ["Amigo, {rzecz} ma już zamówiony kurs!"],
		"knocked": ["Ay, caramba! Licznik bije, a ty mnie bijesz?!"],
		"beaten": ["Basta! Ten kurs się nie opłaca! Vámonos!"],
	},
	"wazniak": {
		"take": ["{rzecz} przechodzi pod mój nadzór. Na mocy pisma. Pismo dojdzie."],
		"knocked": ["Uderzył pan członka zarządu! Zarząd to ja!"],
		"beaten": ["Wycofuję się strategicznie! Proszę to zaprotokołować!"],
	},
	"mafiozo": {
		"take": ["{rzecz} jedzie ze mną. To nie kradzież, to propozycja."],
		"grabbed": ["Puść. Powoli. Szelki mam nowe, a cierpliwość starą."],
		"knocked": ["Mój kapelusz! Teraz to jest, kurwa, sprawa osobista!"],
		"beaten": ["Wycofuję się. Nikt mnie tu nie widział, kapujesz?"],
	},
}


static func pick(rng: RandomNumberGenerator, key: String, variant: int, firm: String, item: String, last: String) -> String:
	var pool: Array = LINES.get(key, [])
	var own: Array = (BY_VARIANT.get(Pedestrian.VARIANTS[variant]["name"], {}) as Dictionary).get(key, [])
	if not own.is_empty() and rng.randf() < 0.5:
		pool = own
	if pool.is_empty():
		return ""
	var line: String = pool[rng.randi_range(0, pool.size() - 1)]
	if line == last and pool.size() > 1:
		line = pool[(pool.find(line) + 1) % pool.size()]
	line = line.replace("{firma}", firm)
	if item == "":
		for art: String in ["the", "that", "a", "our"]:                 # bez nazwy rzeczy: "the {rzecz}" -> "that"
			line = line.replace(art + " {rzecz}", "that").replace(art.capitalize() + " {rzecz}", "That")
	line = ClientLines.fill(line.replace("{rzecz}", "{item}"), item if item != "" else "that")
	return line.left(1).to_upper() + line.substr(1)
