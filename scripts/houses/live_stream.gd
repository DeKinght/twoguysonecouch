class_name LiveStream
extends Node3D
## Transmisja na żywo z przeprowadzki (willa): wielki telefon na ścianie, licznik widzów i czat. Widzów przybywa, gdy coś się dzieje -
## a najbardziej, gdy coś się psuje. Zniszczenia każdy odczytuje u siebie z wartości rzeczy, więc nie trzeba nic rozsyłać.
## Środek dołu ekranu w (0, 0, 0), przód = +Z.

const LINES: int = 6
const FAR: float = 30.0
const GOALS: Array = [1000, 5000, 10000, 50000, 100000]
const PEOPLE: Array = ["kyle_99", "momof4", "SofaKing", "crypto_dan", "nana_ruth", "BigTruck", "legday_no", "ex_husband", "bot_4471", "bot_4472", "couchlord", "hr_dept", "yogaMike", "raccoon", "taxguy"]
const IDLE: Array = ["first", "hi from Ohio", "who are the movers", "mustache guy is HOT", "is this staged?", "show the couch", "scam?", "drop the lamp", "lift with your legs", "unsubscribed", "resubscribed", "my dog loves this", "where is she??", "that bush moved", "is that real marble (no)", "do a flip", "ad again??", "sir this is a stream"]
const SMASH: Array = ["OMG THE LAMP", "CONTENT!!!", "that was $9000", "clip it CLIP IT", "insurance found dead", "RIP", "do it again", "my therapist needs this", "best episode yet", "it was fake anyway"]
const TOY: Array = ["LOL", "why did he touch that", "+1 like", "dont press things", "iconic", "slay??", "he pressed it"]
const STAR: Array = ["QUEEN", "slay", "is that her real voice", "blink twice", "filter fell off at 0:42", "the husband looks tired", "say hi to Ohio!!", "she touched a box omg", "discount code??", "mother.", "who is Kamil", "she's literally me"]
const DIVE: Array = ["10/10 no notes", "the flamingos were robbed", "SPLASH ZONE", "call a doctor", "olympics when", "he lives???"]

@export var size: Vector2 = Vector2(0.80, 1.52)

var viewers: float = 214.0
var _shown: float = 214.0
var _head: Label3D
var _chat: Label3D
var _rows: Array[String] = []
var _wait: float = 1.0
var _poll: float = 0.0
var _worth: Dictionary = {}               ## Grabbable -> ostatnia wartość
var _goal: int = 0
var _hot: float = 0.0


func _ready() -> void:
	add_to_group("live")
	_head = _label(40, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_head.position = Vector3(size.x * 0.46, size.y * 0.9375, 0.004)
	_chat = _label(34, Color(1, 0.97, 0.93), HORIZONTAL_ALIGNMENT_LEFT)
	_chat.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_chat.position = Vector3(-size.x * 0.45, size.y * 0.025, 0.004)
	_chat.line_spacing = 2.0
	for i in LINES:
		_say(IDLE)
	_write()


func _label(points: int, color: Color, align: HorizontalAlignment) -> Label3D:
	var l := Label3D.new()
	l.font = load("res://assets/ui/fonts/hud.ttf")
	l.font_size = points * 2
	l.pixel_size = 0.0010
	l.outline_size = 10
	l.outline_modulate = Color(0.1, 0.03, 0.1, 0.8)
	l.modulate = color
	l.shaded = false
	l.horizontal_alignment = align
	l.visibility_range_end = 16.0
	add_child(l)
	return l


## Coś się stało: "toy" (ktoś się bawi), "smash" (coś straciło na wartości), "dive" (skok do basenu).
func react(what: String, power: float = 1.0) -> void:
	match what:
		"smash":
			viewers = viewers * (1.25 + 0.5 * clampf(power, 0.0, 1.0)) + 400.0
			_say(SMASH)
			_say(SMASH)
		"dive":
			viewers = viewers * 1.35 + 600.0
			_say(DIVE)
		"star":                                 # gospodyni coś powiedziała
			viewers = viewers * 1.02 + 25.0
			_say(STAR)
		_:
			viewers = viewers * 1.06 + 60.0
			_say(TOY)
	viewers = minf(viewers, 9_900_000.0)
	_hot = 1.2
	_write()


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.35
		_look()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > FAR:
		return
	_hot = maxf(_hot - delta, 0.0)
	viewers += randf_range(-1.0, 1.3) * delta * 9.0
	_shown = lerpf(_shown, viewers, clampf(delta * 3.0, 0.0, 1.0))
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(1.6, 3.6)
		_say(IDLE)
	_write()
	if _goal < GOALS.size() and _shown >= float(GOALS[_goal]):
		_cheer(GOALS[_goal])
		_goal += 1


## Sprawdza, czy coś w domu straciło na wartości.
func _look() -> void:
	for n: Node in get_tree().get_nodes_in_group("grabbables"):
		var item := n as Grabbable
		if item == null:
			continue
		var now: float = item.value
		if _worth.has(item) and now < float(_worth[item]) - 0.5:
			react("smash", (float(_worth[item]) - now) / maxf(float(_worth[item]), 1.0) * 3.0)
		_worth[item] = now


func _cheer(goal: int) -> void:
	GearFx.confetti(get_tree(), global_position + Vector3.UP * size.y * 0.8 + global_basis.z * 0.3, (global_basis.z + Vector3.UP).normalized())
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null and me.global_position.distance_to(global_position) < 14.0:
		get_tree().call_group("hud", "show_alert", "%s widzów na żywo! Sponsor: maść na odciski." % _short(goal), "CartoonPanel")


func _say(pool: Array) -> void:
	_rows.append("%s: %s" % [PEOPLE[randi() % PEOPLE.size()], pool[randi() % pool.size()]])
	while _rows.size() > LINES:
		_rows.pop_front()


static func _short(n: float) -> String:
	if n >= 1_000_000.0:
		return "%.1fM" % (n / 1_000_000.0)
	return "%.1fK" % (n / 1000.0) if n >= 1000.0 else str(int(n))


func _write() -> void:
	_head.text = _short(_shown) + " watching"
	_head.modulate = Color(1, 0.85, 0.3) if _hot > 0.0 else Color.WHITE
	_chat.text = "\n".join(_rows)
