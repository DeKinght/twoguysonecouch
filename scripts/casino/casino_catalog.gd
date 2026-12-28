class_name CasinoCatalog
extends RefCounted
## Gry kasyna „Złota Kanapa” (PLAN_KASYNA.md): co ile płaci, jak losuje się wynik i jakie są stawki. Same dane i obliczenia -
## pulę żetonów trzyma CasinoBank, a przebieg gry skrypty w scripts/casino/games.
##
## Mnożnik liczy się razem ze stawką: x2 = stawka wraca i drugie tyle na górę, x0,5 = połowa stawki przepadła.
## Zwroty (back) sprawdza tools/preview/casino_check.gd: każda gra losowa 100 tys. razy.

## Gry w kolejności z planu. floor: 0 parter, 1 piwnica, 2 salon kart; seats = ile osób naraz; back = zwrot ze 100 zł (0 = zręczność).
const GAMES: Dictionary = {
	"bandyta": {"name": "Slot Machine", "floor": 0, "seats": 1, "back": 96.3},
	"kolo": {"name": "Wheel of Fortune", "floor": 0, "seats": 3, "back": 96.0},
	"ruletka": {"name": "Roulette", "floor": 0, "seats": 3, "back": 97.3},
	"gonitwa": {"name": "Furniture Derby", "floor": 0, "seats": 3, "back": 96.0},
	"zsyp": {"name": "The Chute", "floor": 0, "seats": 3, "back": 96.6},
	"winda": {"name": "Lenny's Elevator", "floor": 0, "seats": 3, "back": 97.0},
	"kosci": {"name": "Dice Against the Wall", "floor": 1, "seats": 3, "back": 98.6},
	"kubki": {"name": "Three Cups", "floor": 1, "seats": 3, "back": 0.0},
	"kartony": {"name": "Boxes", "floor": 1, "seats": 1, "back": 97.0},
	"czwarte": {"name": "Fourth Floor, No Elevator", "floor": 1, "seats": 1, "back": 97.0},
	"ulica": {"name": "Cross the Street", "floor": 1, "seats": 1, "back": 0.0},
	"lotto": {"name": "Cement Mixer Lotto", "floor": 1, "seats": 3, "back": 95.5},
	"oczko": {"name": "Blackjack", "floor": 2, "seats": 3, "back": 98.9},
	"poker": {"name": "Couch Poker", "floor": 2, "seats": 1, "back": 98.0},
	"bakarat": {"name": "Baccarat", "floor": 2, "seats": 3, "back": 98.8},
	"ciezsze": {"name": "Heavier or Lighter", "floor": 2, "seats": 1, "back": 97.0},
	"moneta": {"name": "Double or Nothing", "floor": 2, "seats": 3, "back": 100.0},
}
## Piętra: nazwa i ranga firmy, od której wpuszczają.
const FLOORS: Array = [["Main Floor", 2], ["Basement", 4], ["Card Lounge", 6]]

# --- Stawki -------------------------------------------------------------------------------------------------------

## Dzienny limit żetonów liczy Company.casino_limit(). Stawki idą od tego, ile ekipa dziś kupiła, więc mały zakup też starcza na trochę gry.
const BASE_LEAST: float = 0.10         ## ale nie od mniej niż takiej części limitu
const ITEM_MOST: float = 0.2           ## mebel na wadze może być wart najwyżej tyle limitu
const VAULT: int = 5                   ## sejf kasyna = tyle limitów
const STAKES: Array[float] = [0.02, 0.05, 0.10]   ## stawki jako część kupionych żetonów
const ALL_IN: int = 3                  ## poziom stawki „WSZYSTKO”: cała pula, raz dziennie
const ITEM: int = 4                    ## poziom stawki „MEBEL”: rzecz klienta, którą ekipa postawiła na wagę
const EVENING_BONUS: float = 1.10      ## gra wieczoru płaci wygrane o tyle wyżej...
const EVENING_WINS: int = 20           ## ...ale tylko tyle pierwszych wygranych dziennie, wspólnie dla ekipy (z premią średnio oddaje więcej, niż bierze)
const EDGE: float = 0.97               ## zwrot gier, w których mnożnik liczy się z szansy


static func stake(limit: int, level: int) -> int:
	return maxi(roundi(limit * STAKES[clampi(level, 0, 2)] / 5.0) * 5, 5)


# --- 1. Bandyta ---------------------------------------------------------------------------------------------------

const SYMBOLS: Array[String] = ["kanapa", "kaczka", "karton", "pączek", "kask"]
## Co jest na bębnie, po kolei (20 pól: 2 kanapy, 3 kaczki, 4 kartony, 5 pączków, 6 kasków). Tak samo rysuje go tools/textures/kasyno.py.
const REEL: Array[int] = [0, 4, 3, 2, 4, 1, 3, 4, 2, 3, 0, 4, 1, 2, 3, 4, 1, 4, 3, 2]
const SLOT_THREE: Array[float] = [100.0, 30.0, 12.0, 6.0, 4.0]
const SLOT_TWO: Array[float] = [5.0, 2.0, 1.5, 0.5, 0.0]


## Pola, na których staną trzy bębny.
static func slot_spin(rng: RandomNumberGenerator) -> Array[int]:
	return [rng.randi() % 20, rng.randi() % 20, rng.randi() % 20]


static func slot_pay(stops: Array[int]) -> float:
	var s: Array = stops.map(func(i: int) -> int: return REEL[i])
	if s[0] == s[1] and s[1] == s[2]:
		return SLOT_THREE[s[0]]
	for k in 3:
		if s[k] == s[(k + 1) % 3]:
			return SLOT_TWO[s[k]]
	return 0.0


# --- 2. Koło fortuny ----------------------------------------------------------------------------------------------

## Pola koła po kolei (50): mnożnik, 0 = Teściowa. Parzyste to x2, więc obok siebie nigdy nie ma dwóch takich samych.
const WHEEL: Array[int] = [2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 2, 24, 2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 0, 48, 2, 3, 2, 8,
	2, 3, 2, 3, 2, 24, 2, 3, 2, 8, 2, 3, 2, 3, 2, 8]
const WHEEL_BETS: Array[int] = [2, 3, 8, 24, 48]


# --- 3. Ruletka ---------------------------------------------------------------------------------------------------

const ROULETTE: Array[int] = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18,
	29, 7, 28, 12, 35, 3, 26]
const REDS: Array[int] = [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]


## Zakład: "n17" = numer, "t0".."t2" = tuzin, "k0".."k2" = kolumna, "red", "black", "even", "odd", "low", "high".
static func roulette_pay(bet: String, n: int) -> float:
	if bet.begins_with("n"):
		return 36.0 if int(bet.substr(1)) == n else 0.0
	if n == 0:
		return 0.0
	match bet:
		"red":
			return 2.0 if n in REDS else 0.0
		"black":
			return 0.0 if n in REDS else 2.0
		"even":
			return 2.0 if n % 2 == 0 else 0.0
		"odd":
			return 2.0 if n % 2 == 1 else 0.0
		"low":
			return 2.0 if n <= 18 else 0.0
		"high":
			return 2.0 if n > 18 else 0.0
	if bet.begins_with("t"):
		return 3.0 if (n - 1) / 12 == int(bet.substr(1)) else 0.0
	return 3.0 if (n - 1) % 3 == int(bet.substr(1)) else 0.0


# --- 4. Gonitwa mebli ---------------------------------------------------------------------------------------------

## Kto biegnie: [imię, szansa, wypłata, model].
const RACE: Array = [["Couch", 0.40, 2.4, "sofa_pastelowa"], ["Armchair", 0.24, 4.0, "fotel_uszak"], ["Refrigerator", 0.16, 6.0, "lodowka_retro"],
	["Piano", 0.12, 8.0, "pianino"], ["Wardrobe", 0.08, 12.0, "szafa_dwudrzwiowa"]]


static func race_winner(rng: RandomNumberGenerator) -> int:
	var x: float = rng.randf()
	for i in RACE.size():
		x -= float(RACE[i][1])
		if x < 0.0:
			return i
	return 0


# --- 5. Zsyp ------------------------------------------------------------------------------------------------------

const CHUTE_ROWS: int = 12
const CHUTE: Array[float] = [24.0, 8.0, 3.0, 1.5, 1.1, 0.7, 0.5, 0.7, 1.1, 1.5, 3.0, 8.0, 24.0]


## Droga przez kołki: bit k = w rzędzie k odbiła w prawo.
static func chute_path(rng: RandomNumberGenerator) -> int:
	return rng.randi() & ((1 << CHUTE_ROWS) - 1)


static func chute_bin(path: int) -> int:
	var n: int = 0
	for k in CHUTE_ROWS:
		n += path >> k & 1
	return n


# --- 6. Winda Zenona ----------------------------------------------------------------------------------------------

const LIFT_SPEED: float = 0.15         ## mnożnik po t sekundach = e^(t * LIFT_SPEED): x2 po 4,6 s, x10 po 15 s
const LIFT_MOST: float = 100.0


## Przy jakim mnożniku pęknie lina. Do x2 dojeżdża co drugi raz, do x10 co dziesiąty, a co trzydziesta trzecia nie rusza wcale.
static func lift_crash(rng: RandomNumberGenerator) -> float:
	return clampf(EDGE / maxf(rng.randf(), 0.0001), 1.0, LIFT_MOST)


static func lift_at(t: float) -> float:
	return exp(maxf(t, 0.0) * LIFT_SPEED)


# --- 9. Kartony ---------------------------------------------------------------------------------------------------

const BOXES: int = 25
const FIRECRACKERS: Array[int] = [3, 5, 10]


## Szansa, że `opened` kartonów z rzędu będzie bez petardy.
static func box_chance(bombs: int, opened: int) -> float:
	var p: float = 1.0
	for i in opened:
		p *= float(BOXES - bombs - i) / float(BOXES - i)
	return p


static func box_pay(bombs: int, opened: int) -> float:
	return EDGE / box_chance(bombs, opened) if opened > 0 else 1.0


# --- 10. Czwarte bez windy ----------------------------------------------------------------------------------------

## Trudność: ile drzwi na piętrze (za jednymi stoi Teściowa) i ile pięter.
const TOWER: Array = [{"name": "Brownstone", "doors": 4, "floors": 8}, {"name": "Apartment Block", "doors": 3, "floors": 8}, {"name": "High-Rise", "doors": 2, "floors": 6}]


static func tower_pay(hard: int, floors: int) -> float:
	var n: float = TOWER[hard]["doors"]
	return EDGE * pow(n / (n - 1.0), floors) if floors > 0 else 1.0


# --- 11. Przejdź przez ulicę -----------------------------------------------------------------------------------------

const LANES: int = 10
const LANE_CHANCE: float = 0.85        ## z taką szansą na pas policzone są wypłaty; tempo aut dobiera się tak, żeby przeciętny gracz tyle miał


static func road_pay(lanes: int) -> float:
	return EDGE / pow(LANE_CHANCE, lanes) if lanes > 0 else 1.0


# --- 12. Lotto ----------------------------------------------------------------------------------------------------

const LOTTO_BALLS: int = 20
const LOTTO_DRAW: int = 5
## Ile typów -> {ile trafionych: wypłata}.
const LOTTO: Dictionary = {1: {1: 3.8}, 2: {2: 14.0, 1: 0.6}, 3: {3: 40.0, 2: 4.6}, 4: {4: 150.0, 3: 10.0, 2: 2.25}, 5: {5: 600.0, 4: 40.0, 3: 5.0, 2: 1.3}}


static func lotto_draw(rng: RandomNumberGenerator) -> Array[int]:
	var all: Array[int] = []
	for i in LOTTO_BALLS:
		all.append(i + 1)
	var out: Array[int] = []
	for i in LOTTO_DRAW:
		out.append(all.pop_at(rng.randi() % all.size()))
	return out


static func lotto_pay(picks: Array, drawn: Array) -> float:
	var hits: int = picks.filter(func(n: int) -> bool: return n in drawn).size()
	return float((LOTTO.get(picks.size(), {}) as Dictionary).get(hits, 0.0))


# --- Karty (13-16) ------------------------------------------------------------------------------------------------

## Karta 0-51: figura = c / 4 (0 = dwójka ... 8 = dziesiątka, 9 walet, 10 dama, 11 król, 12 as), kolor = c % 4 (0 pik, 1 kier, 2 trefl, 3 karo).
const RANKS: Array[String] = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]


## Przetasowane talie (wierzch = koniec tablicy).
static func shoe(rng: RandomNumberGenerator, decks: int) -> Array[int]:
	var out: Array[int] = []
	for i in decks * 52:
		out.append(i % 52)
	for i in range(out.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var x: int = out[i]
		out[i] = out[j]
		out[j] = x
	return out


## Oczko: [suma, czy as liczy się za 11].
static func jack_value(cards: Array) -> Array:
	var sum: int = 0
	var aces: int = 0
	for c: int in cards:
		var r: int = c / 4
		sum += 1 if r == 12 else mini(r + 2, 10)
		aces += int(r == 12)
	return [sum + 10, true] if aces > 0 and sum + 10 <= 21 else [sum, false]


static func is_blackjack(cards: Array) -> bool:
	return cards.size() == 2 and jack_value(cards)[0] == 21


## Oczko: wypłata ręki przeciw krupierowi (stawka po podwojeniu liczy się osobno).
static func jack_pay(cards: Array, dealer: Array) -> float:
	var me: int = jack_value(cards)[0]
	var he: int = jack_value(dealer)[0]
	if me > 21:
		return 0.0
	if is_blackjack(cards):
		return 1.0 if is_blackjack(dealer) else 2.5
	if is_blackjack(dealer):
		return 0.0
	if he > 21 or me > he:
		return 2.0
	return 1.0 if me == he else 0.0


## Poker: układy od najsłabszego i ile płacą (para dopiero od waletów).
const HANDS: Array = [["Jacks or Better", 1.0], ["Two Pair", 2.0], ["Three of a Kind", 3.0], ["Straight", 4.0], ["Flush", 6.0], ["Full House", 9.0], ["Four of a Kind", 25.0],
	["Straight Flush", 50.0], ["Royal Flush", 250.0]]


## Numer układu w HANDS albo -1.
static func poker_hand(cards: Array) -> int:
	var r: Array = cards.map(func(c: int) -> int: return c / 4)
	r.sort()
	var flush: bool = cards.all(func(c: int) -> bool: return c % 4 == cards[0] % 4)
	var count: Dictionary = {}
	for x: int in r:
		count[x] = int(count.get(x, 0)) + 1
	var groups: Array = count.values()
	groups.sort()
	groups.reverse()
	var straight: bool = groups[0] == 1 and (r[4] - r[0] == 4 or r == [0, 1, 2, 3, 12])
	if straight and flush:
		return 8 if r[0] == 8 else 7
	if groups[0] == 4:
		return 6
	if groups[0] == 3:
		return 5 if groups[1] == 2 else 2
	if flush:
		return 4
	if straight:
		return 3
	if groups[0] == 2:
		if groups[1] == 2:
			return 1
		return 0 if count.keys().any(func(k: int) -> bool: return count[k] == 2 and k >= 9) else -1
	return -1


static func poker_pay(cards: Array) -> float:
	var h: int = poker_hand(cards)
	return float(HANDS[h][1]) if h >= 0 else 0.0


## Bakarat: as = 1, figury i dziesiątka = 0, liczy się ostatnia cyfra sumy.
static func bac_value(cards: Array) -> int:
	var sum: int = 0
	for c: int in cards:
		var r: int = c / 4
		sum += 1 if r == 12 else (r + 2 if r < 8 else 0)
	return sum % 10


## Całe rozdanie: [karty gracza, karty bankiera] według zwykłych zasad dobierania.
static func bac_deal(cards: Array[int]) -> Array:
	var p: Array[int] = [cards.pop_back(), cards.pop_back()]
	var b: Array[int] = [cards.pop_back(), cards.pop_back()]
	if bac_value(p) >= 8 or bac_value(b) >= 8:
		return [p, b]
	var third: int = -1
	if bac_value(p) <= 5:
		p.append(cards.pop_back())
		third = bac_value([p[2]])
	var v: int = bac_value(b)
	if v <= 2 or third < 0 and v <= 5 or v == 3 and third != 8 and third >= 0 or v == 4 and third in [2, 3, 4, 5, 6, 7] \
			or v == 5 and third in [4, 5, 6, 7] or v == 6 and third in [6, 7]:
		b.append(cards.pop_back())
	return [p, b]


const BAC_PAY: Dictionary = {"gracz": 2.0, "bankier": 1.95, "remis": 10.0}


static func bac_pay(bet: String, hands: Array) -> float:
	var p: int = bac_value(hands[0])
	var b: int = bac_value(hands[1])
	var won: String = "remis" if p == b else ("gracz" if p > b else "bankier")
	if won == "remis" and bet != "remis":
		return 1.0
	return float(BAC_PAY[bet]) if bet == won else 0.0


## Cięższe czy lżejsze: rzeczy od najlżejszej [nazwa, waga kg, model z assets/models]. Każda wypada tak samo często.
const WEIGHTS: Array = [["Donut", 0.1, "sprzet/paczki"], ["Duck", 0.4, "sprzet/kaczka_wabik"], ["Vase", 3.0, "meble/wazon"], ["Gnome", 6.0, "meble/krasnal"],
	["Suitcase", 12.0, "meble/walizka"], ["TV", 18.0, "meble/telewizor_plaski"], ["Armchair", 28.0, "meble/fotel_uszak"], ["Couch", 45.0, "meble/sofa_pastelowa"],
	["Washer", 65.0, "meble/pralka_ladowana"], ["Refrigerator", 80.0, "meble/lodowka_retro"], ["Wardrobe", 110.0, "meble/szafa_dwudrzwiowa"], ["Piano", 220.0, "meble/pianino"],
	["Safe", 400.0, "meble/sejf_prezesa"]]


## Szansa na „cięższe” / „lżejsze” po rzeczy nr v (remis = ważymy jeszcze raz, stawka czeka).
static func weigh_chance(v: int, heavier: bool) -> float:
	return float(WEIGHTS.size() - 1 - v if heavier else v) / float(WEIGHTS.size() - 1)


## Mnożnik serii po trafieniu z taką szansą; pierwszy raz kasyno bierze swoje 3%.
static func weigh_next(mult: float, chance: float, first: bool) -> float:
	return mult / chance * (EDGE if first else 1.0)


# --- Opisy --------------------------------------------------------------------------------------------------------

## "x2", "x1,96", "x24,9"
static func times(m: float) -> String:
	var s: String = "%.2f" % m if m < 10.0 else "%.1f" % m
	while s.contains(".") and (s.ends_with("0") or s.ends_with(".")):
		s = s.left(-1)
	return "x" + s


## 1250 -> "1 250"
static func money(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out
