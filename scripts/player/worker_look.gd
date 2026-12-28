class_name WorkerLook
extends RefCounted
## Wygląd wybrany przez gracza w garderobie: kolory i wzory z gotowych palet. Zapisuje go Settings (na komputerze
## gracza), a rozsyła Net (look_of, set_look). Na strój modelu zamienia go outfit().

const SKIN: Array[String] = ["ffdcc4", "feb590", "f0a878", "d98e5f", "b56f45", "8a5333", "5f3822", "40291d",
	"ff7a62", "a6d46a", "7fb8f0", "c79ae8"]
const HAIR: Array[String] = ["3e221e", "17120f", "6b3f22", "a8622c", "c7421c", "e8c25a", "9a9a98", "f3efe6",
	"e0427f", "3b7fe0", "3fae5a", "8a4fd0"]
const CLOTH: Array[String] = ["f6f3ec", "9aa0a6", "3a3c44", "18181c", "db4240", "7d2230", "f27a1a", "fbcc34", "f0dcae", "c2a56b", "7a5430",
	"c6f01e", "3f9a4a", "5d6638", "149aa0", "7cc4ee", "2b6fd0", "275684", "1f2f5c", "7a45c0", "f070ac", "ffccc7"]

const P := WorkerOutfit.Pattern
const PATTERNS: Array = [[P.PLAIN, "Plain"], [P.PLAID, "Plaid"], [P.STRIPES, "Stripes"], [P.HAWAII, "Hawaiian"],
	[P.CAMO, "Camo"], [P.LEOPARD, "Leopard"], [P.PAINT, "Paint-Splattered"], [P.HIVIS, "Hi-Vis"]]

## Kolor: zapis hex z palety. Wzór: numer z WorkerOutfit.Pattern.
const DEFAULT: Dictionary = {
	"skin": "feb590", "hair": "3e221e", "hat": "fbcc34",
	"shirt": P.PLAID, "shirt_a": "db4240", "shirt_b": "ffccc7",
	"pants": P.PLAIN, "pants_a": "275684", "pants_b": "f6f3ec", "boots": "7a5430",
}


static func palette(key: String) -> Array[String]:
	return {"skin": SKIN, "hair": HAIR}.get(key, CLOTH)


## Pełny i poprawny wygląd z czegokolwiek (plik ustawień, sieć): śmieci i braki = domyślne.
static func clean(raw: Variant) -> Dictionary:
	var out: Dictionary = DEFAULT.duplicate()
	if raw is Dictionary:
		for key: String in DEFAULT:
			var v: Variant = raw.get(key)
			if DEFAULT[key] is String:
				if v is String and v in palette(key):
					out[key] = v
			elif v is int and v >= 0 and v < PATTERNS.size():
				out[key] = v
	return out


static func random() -> Dictionary:
	var out: Dictionary = {}
	for key: String in DEFAULT:
		out[key] = palette(key).pick_random() if DEFAULT[key] is String else PATTERNS.pick_random()[0]
	for part: String in ["shirt", "pants"]:
		while out[part + "_b"] == out[part + "_a"]:  # wzór w jednym kolorze byłby niewidoczny
			out[part + "_b"] = CLOTH.pick_random()
	return out


## Trzy kolory wzoru z dwóch wybranych przez gracza.
static func fabric(kind: int, a: Color, second: Color) -> Array[Color]:
	match kind:
		P.PLAID:
			return [a, a.lerp(second, 0.6), second]
		P.HAWAII:
			return [a, second, Color(1.0, 0.97, 0.9)]
		P.CAMO:
			return [a, a.darkened(0.45), second]
		P.LEOPARD:
			return [a, a.darkened(0.3), second]
		P.PAINT:
			return [a, second, Color.from_hsv(fmod(second.h + 0.45, 1.0), maxf(second.s, 0.6), maxf(second.v, 0.75))]
		P.HIVIS:
			return [a, second, Color(0.85, 0.87, 0.9)]
	return [a, second, second]


## Strój dla CharacterModel.set_outfit.
static func outfit(raw: Dictionary) -> Dictionary:
	var look: Dictionary = clean(raw)
	var out: Dictionary = {"skin_color": Color(look["skin"]), "hair_color": Color(look["hair"]),
		"hat_color": Color(look["hat"]), "boots_color": Color(look["boots"])}
	for part: String in ["shirt", "pants"]:
		var colors: Array[Color] = fabric(look[part], Color(look[part + "_a"]), Color(look[part + "_b"]))
		out[part + "_pattern"] = look[part]
		for i in 3:
			out[part + "_" + "abc"[i]] = colors[i]
	return out
