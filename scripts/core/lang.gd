class_name Lang
extends Translation
## Język gry. W kodzie i scenach teksty są po angielsku, a ten słownik tłumaczy je dopiero w chwili wyświetlania: silnik pyta go
## o każdy napis z Label, Button itd. (nie Label3D: szyldy w świecie zostają po angielsku), a rysowane ręcznie (draw_string) przechodzą przez Lang.t(). Dzięki temu po sieci
## i w zapisie lecą teksty angielskie, a każdy gracz w ekipie widzi je w swoim języku.
##
## Polski słownik: assets/lang/pl.json - buduje go tools/lang/lang.py pl. Teksty złożone w kodzie ("In the van: 3 of 5 items")
## rozpoznaje po wzorach, a opinie i listy tłumaczy po kawałku. Czego nie ma w słowniku, zostaje po angielsku (LANG_MISS=plik zapisuje braki).

const LANGS: Array[String] = ["en", "pl"]
const NAMES: Array[String] = ["English", "Polski"]
const FILE: String = "res://assets/lang/%s.json"

## Niewidoczne znaki na początku kwestii: mówi kobieta / mówione do kobiety / mówi pijany. Tłumacz je zdejmuje.
const HER: String = "\u2060"
const TO_HER: String = "\u2061"
const SLUR: String = "\u2062"
const MARKS: Array[String] = [HER, TO_HER, SLUR]

const HOLE: int = 0xe100                ## liczby na czas szukania zamieniają się w znaki prywatne: U+E100, U+E101...
const HOLES_MAX: int = 200
const CACHE_MAX: int = 6000
## Odmiana po liczbie: [1, 2-4, 5+].
const COUNTED: Array = [["zlecenie", "zlecenia", "zleceń"], ["opinia", "opinie", "opinii"], ["lotka", "lotki", "lotek"], ["petarda", "petardy", "petard"],
		["gwiazdka", "gwiazdki", "gwiazdek"], ["punkt", "punkty", "punktów"], ["noc", "noce", "nocy"], ["dzień", "dni", "dni"], ["mebel", "meble", "mebli"],
		["użycie", "użycia", "użyć"], ["auto", "auta", "aut"], ["sztuka", "sztuki", "sztuk"], ["rzecz", "rzeczy", "rzeczy"], ["minutę", "minuty", "minut"]]
## Wspólne kwestie są pisane po męsku; końcówki "łem" -> "łam", a tu reszta.
const FEM_WORDS: Dictionary = {"przeniósł": "przeniosła", "skończył": "skończyła", "zdrzemnął": "zdrzemnęła",
		"Sam ": "Sama ", " sam ": " sama ", " sam,": " sama,", " sam.": " sama.",
		"szedłam": "szłam", "ąłam": "ęłam", "wziął.": "wzięła.", "będę płakał": "będę płakała", "powinienem": "powinnam",
		"Mnie samego": "Mnie samą", "MNIE. Klienta.": "MNIE. Klientkę.",
		"stem gotowy": "stem gotowa", "stem zdenerwowany": "stem zdenerwowana", "STEM ZDENERWOWANY": "STEM ZDENERWOWANA",
		"byłam młody": "byłam młoda", " Sam. ": " Sama. ",
		"się sama nie": "się sam nie", "Sama jesteś": "Sam jesteś", "szwagier kiedyś sama": "szwagier kiedyś sam"}
const TO_HER_WORDS: Array = [["łeś ", "łaś "], ["łeś,", "łaś,"], ["łeś.", "łaś."], ["Kierowniku", "Kierowniczko"],
		["Taki sąsiad", "Taka sąsiadka"], ["pajacu", "wariatko"]]

static var _now: Lang                   ## słownik w użyciu

var _exact: Dictionary = {}
var _low: Dictionary = {}               ## krótkie teksty bez wielkich liter -> klucz: nazwy rzeczy w środku zdania i napisy WERSALIKAMI
var _vocative: Dictionary = {}
var _drunk: Dictionary = {}             ## uproszczony tekst (_sober) -> klucz
var _drunk_low: Dictionary = {}         ## uproszczona nazwa rzeczy -> nazwa
var _drunk_tm: Array = []               ## wzory z nazwą rzeczy: [początek, koniec] uproszczone i w oryginale
var _templates: Array = []              ## [wyrażenie, polski, stały kawałek, ile stałych liter] od najdłuższych
var _rx: Array = []
var _cache: Dictionary = {}             ## tekst -> tłumaczenie
var _shapes: Dictionary = {}            ## tekst z dziurami zamiast liczb -> tłumaczenie z dziurami
var _numbers: PackedStringArray = []
var _exact_number: bool = false         ## wynik zależy od konkretnych liczb, więc nie wolno go zapamiętać dla innych
var _lock := Mutex.new()
var _miss: FileAccess

static var _r: Dictionary = {}


static func _re(pattern: String) -> RegEx:
	if not _r.has(pattern):
		_r[pattern] = RegEx.create_from_string(pattern)
	return _r[pattern]


## Tekst w języku gracza - do napisów rysowanych i mierzonych w kodzie (kontrolki tłumaczą się same).
static func t(text: String) -> String:
	return String(TranslationServer.translate(text)) if text != "" else ""


## Domyślny język: jak w systemie, a gdy go nie mamy - angielski.
static func system() -> String:
	var code: String = OS.get_locale_language()
	return code if code in LANGS else LANGS[0]


static func current() -> String:
	return _now.locale if _now != null else LANGS[0]


## Zmienia język całej gry; otwarte ekrany tłumaczą się od razu.
static func use(code: String) -> void:
	if _now != null:
		if _now.locale == code:
			return
		TranslationServer.remove_translation(_now)
	_now = Lang.new()
	_now.locale = code
	if code != LANGS[0]:
		_now._load(FILE % code)
	TranslationServer.add_translation(_now)
	TranslationServer.set_locale(code)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		_redraw(tree.root)


## Przy wyjściu z gry: słownik jest skryptem, a serwer tłumaczeń znika później niż skrypty - zostawiony wywala silnik.
static func close() -> void:
	if _now != null:
		TranslationServer.remove_translation(_now)
		_now = null
	_r.clear()


static func _redraw(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).queue_redraw()
	for c: Node in node.get_children():
		_redraw(c)


func _load(path: String) -> void:
	var data: Dictionary = (load(path) as JSON).data
	_exact = data["exact"]
	_vocative = data["vocative"]
	_templates = data["templates"]
	_rx.resize(_templates.size())
	for key: String in _exact:
		if key.length() <= 60 and not _low.has(key.to_lower()):
			_low[key.to_lower()] = key
	var log_path: String = OS.get_environment("LANG_MISS")
	if log_path != "":
		_miss = FileAccess.open(log_path, FileAccess.WRITE)


func _get_message(src: StringName, _context: StringName) -> StringName:
	var text: String = src
	if _exact.is_empty():                               # angielski: tylko bez znaków dla tłumacza
		return StringName(_unmark(text)) if _marked(text) else &""
	_lock.lock()                                        # sceny wczytują się też w wątkach
	var out: String
	if _cache.has(text):
		out = _cache[text]
	else:
		if _cache.size() > CACHE_MAX:
			_cache.clear()
		out = _translate(text)
		_cache[text] = out
	_lock.unlock()
	return StringName(out)


static func _marked(text: String) -> bool:
	return MARKS.any(func(m: String) -> bool: return text.contains(m))


static func _unmark(text: String) -> String:
	for m: String in MARKS:
		text = text.replace(m, "")
	return text


func _translate(src: String) -> String:
	if _exact.has(src):
		return _exact[src]
	if _re("\\p{L}").search(src) == null:
		return _numbers_only(src)
	var text: String = src.replace("\u00a0", " ")       # BossNote.glue skleja krótkie słowa
	_numbers.clear()
	_exact_number = false
	var shape: String = _dig(text)
	var out: String
	if _shapes.has(shape):
		out = _shapes[shape]
	else:
		var found: Variant = _any(shape)
		out = found if found != null else shape
		if found == null and _miss != null:
			_miss.store_line(src.c_escape())
			_miss.flush()
		if not _exact_number:
			if _shapes.size() > CACHE_MAX:
				_shapes.clear()
			_shapes[shape] = out
	out = _counted(_fill(out))
	return BossNote.glue(out) if src.contains("\u00a0") else out


# --- Liczby ------------------------------------------------------------------------------------------

const NUMBER: String = "\\$?(?<![\\d.])\\d{1,3}(?:,\\d{3})+(?!,?\\d)|\\$?\\d+(?:\\.\\d+)?"

func _dig(text: String) -> String:
	var out: String = ""
	var at: int = 0
	for m: RegExMatch in _re(NUMBER).search_all(text):
		if _numbers.size() >= HOLES_MAX:
			break
		out += text.substr(at, m.get_start() - at) + char(HOLE + _numbers.size())
		_numbers.append(m.get_string())
		at = m.get_end()
	return out + text.substr(at)


## Z powrotem liczby, tak jak były.
func _undig(text: String) -> String:
	for i in _numbers.size():
		text = text.replace(char(HOLE + i), _numbers[i])
	return text


func _has_hole(text: String) -> bool:
	for i in text.length():
		var c: int = text.unicode_at(i)
		if c >= HOLE and c < HOLE + HOLES_MAX:
			return true
	return false


## Liczby po polsku: "$1,234" -> "1 234 zł", "4.5" -> "4,5"; "<m:12>" to stopy przeliczane na metry.
func _fill(text: String) -> String:
	for i in _numbers.size():
		var hole: String = char(HOLE + i)
		var feet: String = "<m:%s>" % hole
		if text.contains(feet):
			text = text.replace(feet, str(roundi(_numbers[i].to_float() / 3.281)))
		if text.contains(hole):
			text = text.replace(hole, _number(_numbers[i], text, hole))
	return text


static func _number(n: String, text: String, hole: String) -> String:
	var at: int = text.find(hole)
	var dotted: bool = text.substr(at + 1, 1) == "." and text.substr(at + 2, 1).unicode_at(0) >= HOLE if at + 2 < text.length() else false
	if dotted or at > 0 and text[at - 1] == ".":        # adres IP albo wersja
		return n
	var money: bool = n.begins_with("$")
	return n.trim_prefix("$").replace(",", "\u00a0").replace(".", ",") + ("\u00a0zł" if money else "")


func _numbers_only(text: String) -> String:
	if not (text.contains("$") or text.contains(".") or text.contains(",")):
		return text
	_numbers.clear()
	return _fill(_dig(text))


static func _counted(text: String) -> String:
	for w: Array in COUNTED:
		if not text.contains(String(w[0]).left(3)):
			continue
		var rx: RegEx = _re("(?<!\\bz )(?<!wam )(?<![\\d,.])(\\d+) (%s)(?!\\p{L})" % "|".join(w))
		for m: RegExMatch in rx.search_all(text):
			var n: int = m.get_string(1).to_int()
			var form: String = w[0] if n == 1 else (w[1] if n % 10 in [2, 3, 4] and not n % 100 in [12, 13, 14] else w[2])
			text = text.replace(m.get_string(), "%d %s" % [n, form])
	return text


# --- Szukanie: cały tekst, wzór, a potem po kawałku ----------------------------------------------------

## Do LANG_MISS: kawałek, którego nie ma w słowniku.
func _note(part: String) -> void:
	if _miss != null:
		_miss.store_line("~ " + _undig(part).c_escape())


func _any(s: String) -> Variant:
	if s.begins_with(HER):
		var inner: Variant = _any(s.substr(1))
		return _feminine(inner) if inner != null else s.substr(1)
	if s.begins_with(TO_HER):
		var inner: Variant = _whole(s.substr(1).replace("lady.", "pal.").replace("ma'am.", "my friend."))
		if inner == null:
			return _unmark(s)
		for pair: Array in TO_HER_WORDS:
			inner = String(inner).replace(pair[0], pair[1])
		return inner
	if s.begins_with(SLUR):
		return _slurred(_unmark(s))
	var out: Variant = _whole(s)
	return out if out != null else _pieces(s)


func _plain(s: String) -> Variant:
	if _exact.has(s):
		return _exact[s]
	if _has_hole(s):
		var full: String = _undig(s)
		if _exact.has(full):
			_exact_number = true
			return _exact[full]
	if s.length() <= 60 and _low.has(s.to_lower()):
		var key: String = _low[s.to_lower()]
		var pl: String = _exact[key]
		if s == s.to_upper():
			return pl.to_upper()
		if s.left(1) == key.left(1):                    # różni się tylko dalszą wielką literą
			return pl
		return ClientLines.lower_name(pl) if s.left(1) == s.left(1).to_lower() else pl.left(1).to_upper() + pl.substr(1)
	return null


func _whole(s: String) -> Variant:
	if s in Net.names.values():
		return s
	var out: Variant = _plain(s)
	if out == null:
		out = _called(s)
	if out == null:
		out = _template(s)
	return out


## "Nice work, buddy!" - zwrot do gracza doklejony w ClientLines.voice.
func _called(s: String) -> Variant:
	var m: RegExMatch = _re("(?s)^(.*?), (hey, boss|[^,.!?]+)([.!?]+)$").search(s)
	if m == null or not _vocative.has(m.get_string(2)):
		return null
	for end: String in [m.get_string(3), ".", "!", "?", ""]:
		var core: Variant = _plain(m.get_string(1) + end)
		if core == null:
			core = _template(m.get_string(1) + end)
		if core != null:
			return String(core).rstrip(".!?") + ", " + String(_vocative[m.get_string(2)]) + m.get_string(3)
	return null


func _template(s: String) -> Variant:
	var out: Variant = _fit(s)
	if out == null and _has_hole(s):                     # wzór z liczbą na stałe ("per $100", "[1]-[4]: bet")
		out = _fit(_undig(s))
		if out != null:
			_exact_number = true
			out = _localize(out)
	return out


## Tak jak _fill, ale dla liczb, które zostały w tekście.
func _localize(text: String) -> String:
	var kept: PackedStringArray = _numbers.duplicate()
	_numbers.clear()
	var out: String = _fill(_dig(text))
	_numbers = kept
	return out


## Litery inne niż "x" przy mnożniku ("x2.5").
static func _wordy(s: String) -> bool:
	return _re("\\p{L}").search(_re("(?<!\\p{L})x(?=[\ue100-\ue1ff\\d])").sub(s, "", true)) != null


func _fit(s: String) -> Variant:
	for i in _templates.size():
		var tm: Array = _templates[i]
		if not s.contains(tm[2]):
			continue
		if _rx[i] == null:
			_rx[i] = RegEx.create_from_string("(?s)" + String(tm[0]))
		var m: RegExMatch = (_rx[i] as RegEx).search(s)
		if m == null:
			continue
		var out: String = tm[1]
		var sure: bool = true
		for k in range(m.get_group_count(), 0, -1):
			var arg: String = m.get_string(k)
			var weak: bool = int(tm[3]) <= 6            # krótki wzór ("%s of %s") pasuje do wszystkiego
			var pl: Variant = (_whole(arg) if weak else _any(arg)) if _wordy(arg) else arg
			if pl == null:
				sure = sure and not (weak and arg.strip_edges().contains(" "))      # zdanie w środku musi być znane w całości
				pl = arg
			var word: String = pl
			out = out.replace("{C%d}" % (k - 1), word.left(1).to_upper() + word.substr(1))
			out = out.replace("{m%d}" % (k - 1), "<m:%s>" % word).replace("{%d}" % (k - 1), word)
		if sure:
			if m.get_string(0) != "" and out.left(1) != out.left(1).to_upper() and s.left(1) != s.left(1).to_lower() and String(tm[1]).begins_with("{"):
				out = out.left(1).to_upper() + out.substr(1)
			return out
	return null


## Podział na linie, części i zdania; to, czego nie znamy, zostaje po angielsku. null = nic się nie dało.
func _pieces(s: String) -> Variant:
	if s.contains("\n"):
		return _split(s, "\n", false)
	var times: RegExMatch = _re("^([\ue100-\ue1ff]x )(.+)$").search(s)          # "3x couch"
	if times != null:
		var what: Variant = _whole(times.get_string(2))
		return times.get_string(1) + String(what) if what != null else null
	if s.ends_with("_"):                                 # kursor w terminalu
		var typed: Variant = _any(s.trim_suffix("_"))
		return String(typed) + "_" if typed != null else null
	var roman: RegExMatch = _re("^(.+) ([IVXL]+)$").search(s)
	if roman != null:
		var name_: Variant = _whole(roman.get_string(1))
		return String(name_) + " " + roman.get_string(2) if name_ != null else null
	var quote: RegExMatch = _re("(?s)^([^\\p{L}\"“]*|[^\"“]*: )([\"“])(.+)([\"”])$").search(s)
	if quote != null:
		var said_in: Variant = _any(quote.get_string(3))
		if said_in != null:
			var who: Variant = _any(quote.get_string(1).trim_suffix(": ")) if quote.get_string(1).ends_with(": ") else null
			return (String(who) + ": " if who != null else quote.get_string(1)) + "„" + String(said_in) + "”"
	# ramka: spacje, kropki, nawiasy, liczby na brzegach
	var m: RegExMatch = _re("(?s)^([^\\p{L}{]*)(.*?)([^\\p{L}}]*)$").search(s)
	if m != null and (m.get_string(1) != "" or m.get_string(3) != ""):
		var core: String = m.get_string(2)
		for cut: Array in [[m.get_string(1), core + m.get_string(3), ""], ["", m.get_string(1) + core, m.get_string(3)], [m.get_string(1), core, m.get_string(3)]]:
			if cut[1] != s:
				var pl: Variant = _whole(cut[1])
				if pl != null:
					return cut[0] + String(pl) + cut[2]
	for sep: String in ["   •   ", "    •    ", "  •  ", "    ", "   ", "  ", " • ", " · ", " | ", " / "]:
		if s.strip_edges().contains(sep):
			return _split(s, sep, false)
	var said: Variant = _sentences(s)
	if said != null:
		return said
	for sep: String in [": ", ", ", " and ", " (", " - ", " + ", " "]:
		if s.contains(sep):
			var out: Variant = _split(s, sep, true)
			if out != null:
				return out
	return null


func _split(s: String, sep: String, all: bool) -> Variant:
	var out: PackedStringArray = []
	var hit: bool = false
	if sep == " " and s.count(" ") > 3:
		return null
	var parts: PackedStringArray = s.split(sep, true, 1 if sep == ": " else 0)
	var i: int = -1
	while i < parts.size() - 1:
		i += 1
		var part: String = parts[i]
		var pl: Variant = null
		if sep == ", " and i < parts.size() - 1:         # nazwa z przecinkiem w środku ("Elevator, As Is")
			pl = _plain((part + sep + parts[i + 1]).trim_suffix("."))
			if pl != null:
				i += 1
				hit = true
				out.append(String(pl) + ("." if parts[i].ends_with(".") else ""))
				continue
		if _wordy(part):
			pl = _any(part) if sep != " " else _plain(part)
			if pl == null and all and not (part in Net.names.values()):
				return null
			hit = hit or pl != null
			if pl == null:
				_note(part)
		out.append(pl if pl != null else part)
	return (" i " if sep == " and " else sep).join(out) if hit else null


## Opinia klienta: zdania sklejone spacją. Bierze naraz jak najwięcej, bo jeden wpis w słowniku miewa kilka zdań.
func _sentences(s: String) -> Variant:
	var parts: PackedStringArray = []
	var at: int = 0
	for m: RegExMatch in _re("[.!?…][\"”')]* (?=[^\\p{Ll}])").search_all(s):
		parts.append(s.substr(at, m.get_end() - 1 - at))
		at = m.get_end()
	parts.append(s.substr(at))
	if parts.size() < 2:
		return null
	var out: PackedStringArray = []
	var hit: bool = false
	var i: int = 0
	while i < parts.size():
		var pl: Variant = null
		var n: int = mini(8, parts.size() - i)
		for by: Callable in [_plain, _template]:
			n = mini(8, parts.size() - i)
			while n > 0 and pl == null:
				var bit: String = " ".join(parts.slice(i, i + n))
				var her: bool = bit.begins_with(HER)
				if not (n == parts.size() and by == _template):
					pl = by.call(_unmark(bit))
				if pl != null and her:
					pl = _feminine(pl)
				if pl == null:
					n -= 1
			if pl != null:
				break
		if pl == null:
			pl = _any(parts[i])                          # jedno zdanie po kawałku
		if pl == null:
			_note(parts[i])
		hit = hit or pl != null
		out.append(pl if pl != null else _unmark(parts[i]))
		i += maxi(n, 1)
	return " ".join(out) if hit else null


# --- Odmiana -------------------------------------------------------------------------------------------

static func _feminine(line: String) -> String:
	line = _re("(?<=\\p{L})łem(?!\\p{L})").sub(line, "łam", true)
	line = _re("(?<=\\p{L})ŁEM(?!\\p{L})").sub(line, "ŁAM", true)
	for w: String in FEM_WORDS:
		line = line.replace(w, FEM_WORDS[w])
	return line


## Pijany (ClientLines.slur) ma poprzekręcane głoski: szukamy po uproszczonym tekście i plączemy polską wersję od nowa.
func _slurred(s: String) -> Variant:
	if _drunk.is_empty():
		for key: String in _exact:
			if key.contains(" "):
				_drunk[_sober(key)] = key
	var core: String = s
	var tail: String = ""
	var key: Variant = _drunk_key(s)
	if key == null:
		var m: RegExMatch = _re("(?s)^(.*?), (hey, boss|[^,.!?]+)([.!?]+)$").search(s.replace("... hic!", ""))
		if m != null:
			for w: String in _vocative:
				if _sober(w) == _sober(m.get_string(2)):
					core = m.get_string(1)
					tail = ", " + String(_vocative[w]) + m.get_string(3)
			for end: String in [m.get_string(3), ".", "!", "?"]:
				if tail != "" and key == null:
					key = _drunk_key(core + end)
	if key == null:
		return s
	_exact_number = true
	var pl: String = _exact[key] if _exact.has(key) else String(_template(key))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s)
	return _unmark(ClientLines.slur(pl.rstrip(".!?") + tail if tail != "" else pl, rng))


## Oryginał poplątanej kwestii albo null; kwestię z nazwą rzeczy ("There goes the {item}!") składa ze stałych kawałków wzoru.
func _drunk_key(s: String) -> Variant:
	var low: String = _sober(_undig(s))
	if _drunk.has(low):
		return _drunk[low]
	if _drunk_tm.is_empty():
		for name_: String in _low:
			_drunk_low.get_or_add(_sober(name_), name_)
		for tm: Array in _templates:
			var bits: PackedStringArray = String(tm[0]).trim_prefix("^").trim_suffix("$").split("([^.!?\\n]{0,90}?)")
			if bits.size() == 2 and int(tm[3]) > 6:
				var a: String = _re("\\\\(.)").sub(bits[0], "$1", true)
				var b: String = _re("\\\\(.)").sub(bits[1], "$1", true)
				_drunk_tm.append([_sober(a), _sober(b), a, b])
	for d: Array in _drunk_tm:
		if low.length() <= String(d[0]).length() + String(d[1]).length() or not low.begins_with(d[0]) or not low.ends_with(d[1]):
			continue
		var what: String = low.substr(String(d[0]).length(), low.length() - String(d[0]).length() - String(d[1]).length())
		if _drunk_low.has(what):
			var whole: String = d[2] + String(_drunk_low[what]) + d[3]
			if _template(whole) != null:
				return whole
	return null


static func _sober(s: String) -> String:
	s = s.to_lower().replace("... hic!", "")
	s = _re("\\b(\\p{L}{3})\\.\\.\\. (?=\\1)").sub(s, "", true)
	return _re("(\\p{L})\\1+").sub(s, "$1", true)
