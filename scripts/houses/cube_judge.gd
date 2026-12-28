class_name CubeJudge
extends Node3D
## Szef złomu na tronie ocenia każdą kostkę: podnosi lizak z notą i kręci combo. Następna rzecz w zgniatarce przed upływem CHAIN sekund podbija mnożnik,
## a okrągłe combo cieszy klienta (nastrój = wypłata). Siedzisko w (0, 0, 0), przód = +Z; tablica w `board`.

const CHAIN: float = 16.0
const SHOW: float = 3.2
const STEP: int = 3
const MOOD: float = 0.7
const LOW: Array = ["\"It's crooked. Like my mother-in-law after a sale.\"", "\"That edge is off. But I'll take it.\"", "\"I make cubes like that with my fingers.\""]
const MID: Array = ["\"Well, well. Six sides. Respect.\"", "\"I'd put my coffee on it.\"", "\"There's a spring sticking out. Artistically.\""]
const TOP: Array = ["\"BEAUTIFUL! Get me a tissue, there's something in my eye. Rust.\"", "\"That one's going in my bedroom.\"", "\"Michelangelo would've cried. And paid.\""]
const TALK: Array = ["\"Scrap isn't trash. Scrap's just furniture that's been through a lot.\"", "\"The throne? It was on sale. Three tires and two divorces.\"", "\"Throw them in fast, one after another. I like a rhythm.\"", "\"The magnet takes everything. It took a wedding ring once.\"", "\"That dog's mean. Yesterday he growled at the mailman. In his sleep.\""]

@export var crusher: NodePath
@export var paddle: PackedScene
@export var paddle_at: Vector3 = Vector3(0.44, 0.10, 0.20)
@export var board: Vector3 = Vector3(0, 1.7, 0)            ## środek tarczy tablicy (układ domu)
@export var board_yaw: float = 0.0

var combo: int = 0
var best: int = 0
var last: int = 0                         ## ostatnia nota (testy)
var _left: float = 0.0
var _up: float = 0.0
var _say: float = 0.0
var _stick: Node3D
var _note: Label3D
var _sign: Label3D
var _bar: MeshInstance3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 41
	_stick = Node3D.new()
	add_child(_stick)
	_stick.position = paddle_at
	var look: Node3D = paddle.instantiate()
	_stick.add_child(look)
	WalkinShell.dress(look)
	_note = _label(_stick, Vector3(0, 0.30, 0.022), 0.0016, Color(0.12, 0.10, 0.10))
	_note.outline_size = 0
	var house: Node3D = get_parent()
	var b := Node3D.new()
	house.add_child.call_deferred(b)
	b.position = board
	b.rotation_degrees.y = board_yaw
	_sign = _label(b, Vector3(0, 0.07, 0.01), 0.0026, Color(1.0, 0.80, 0.25))
	_bar = MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(1.0, 0.05, 0.01)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.45, 0.95, 0.45)
	bar.material = glow
	_bar.mesh = bar
	_bar.position = Vector3(0, -0.21, 0.012)
	b.add_child(_bar)
	var talk := Talk.new()
	talk.judge = self
	add_child(talk)
	(get_node(crusher) as Crusher).pressed.connect(_on_pressed)
	_refresh()


func _label(to: Node3D, at: Vector3, px: float, tint: Color) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.hud_font(900)
	l.font_size = 110
	l.pixel_size = px
	l.outline_size = 14
	l.modulate = tint
	l.position = at
	to.add_child(l)
	return l


func _on_pressed() -> void:
	combo = combo + 1 if _left > 0.0 else 1
	best = maxi(best, combo)
	_left = CHAIN
	_up = SHOW
	last = clampi(_rng.randi_range(4, 7) + combo, 1, 11)
	_note.text = str(last)
	_note.modulate = Color(0.75, 0.10, 0.10) if last >= 10 else Color(0.12, 0.10, 0.10)
	_refresh()
	var lines: Array = LOW if last < 7 else (MID if last < 10 else TOP)
	_tell(lines[_rng.randi() % lines.size()])
	if combo > 1:
		GearFx.word(get_tree(), "COMBO x%d" % combo, to_global(Vector3(0, 1.6, 0.3)), Color(1.0, 0.80, 0.25))
	if combo % STEP != 0:
		return
	GearFx.confetti(get_tree(), to_global(Vector3(0, 1.2, 0.4)), Vector3.UP)
	GearFx.sound(get_tree(), "res://assets/audio/workshop/horn_melody.wav", global_position, 0.0, 1.0, 30.0)
	var s := get_tree().get_first_node_in_group("job") as JobSession
	if multiplayer.is_server() and s != null and s.client() != null:
		s.client().gear_mood(MOOD, "Combo x%d! Look at them crush it!" % combo)


func _refresh() -> void:
	_sign.text = "COMBO x%d" % combo if combo > 0 else "FEED ME"


func _tell(line: String) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 9.0:
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


func chat() -> void:
	if _say > 0.0:
		return
	_say = 2.4
	GearFx.sound(get_tree(), "res://assets/audio/ui/tel_gada_szwagier.wav", global_position, -2.0, 0.9, 14.0)
	_tell(TALK[randi() % TALK.size()])


func _process(delta: float) -> void:
	_say = maxf(_say - delta, 0.0)
	_up = maxf(_up - delta, 0.0)
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			combo = 0
			_refresh()
	_bar.scale.x = maxf(_left / CHAIN, 0.001)
	_bar.visible = _left > 0.0
	var k: float = smoothstep(0.0, 0.35, SHOW - _up) * smoothstep(0.0, 0.4, _up) if _up > 0.0 else 0.0
	_stick.position = paddle_at + Vector3(0, 0.42 * k, 0.05 * k)
	_stick.rotation = Vector3(-0.9 * (1.0 - k), 0.0, 0.10 * sin(_up * 7.0) * k)


class Talk extends Area3D:
	var judge: CubeJudge

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.70, 1.20, 0.60)
		cs.shape = box
		cs.position.y = 0.45
		add_child(cs)

	func interact_text() -> String:
		return "" if judge._say > 0.0 else "Talk to the scrapyard boss"

	func interact() -> void:
		judge.chat()
