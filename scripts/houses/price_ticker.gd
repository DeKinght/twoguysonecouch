class_name PriceTicker
extends Label3D
## Licznik ceny na aukcji w galerii: rośnie sam z siebie, a po podbiciu (HouseToy, fx "bid") skacze i miga.

const START: int = 1_200_000
const STEP: int = 500                     ## co sekundę, bez powodu
const TOP: int = 999_999_999

var price: float = START
var _shown: float = START
var _flash: float = 0.0


func _ready() -> void:
	add_to_group("price_ticker")
	font = load("res://assets/ui/fonts/terminal.ttf")
	font_size = 64
	pixel_size = 0.0021
	outline_size = 0
	shaded = false
	visibility_range_end = 22.0
	_write()


func bid(roll: int) -> void:
	price = minf(price * (1.08 + 0.04 * float(roll % 8)), TOP)
	_flash = 1.6


func _process(delta: float) -> void:
	price = minf(price + STEP * delta, TOP)
	_shown = lerpf(_shown, price, clampf(delta * 5.0, 0.0, 1.0))
	_flash = maxf(_flash - delta, 0.0)
	_write()


func _write() -> void:
	modulate = Color(1.0, 0.85, 0.3) if _flash > 0.0 and fmod(_flash, 0.3) > 0.15 else Color(1.0, 0.36, 0.32)
	var n: String = str(int(_shown))
	var out: String = ""
	for i in n.length():
		out += n[i] + ("," if (n.length() - 1 - i) % 3 == 0 and i < n.length() - 1 else "")
	text = "$" + out
