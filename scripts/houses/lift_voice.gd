class_name LiftVoice
extends Node3D
## Głos windy: zapowiada piętra, marudzi, gdy jest przeciążona, i puszcza w drodze melodyjkę. Słyszy go tylko ten, kto jedzie. Węzeł leży obok windy.

const FLOORS: Array = [
	["The elevator says, \"Ground floor. Mail, flyers, fresh air.\"", "The elevator says, \"Ground floor. It doesn't go any lower, I've tried.\""],
	["The elevator says, \"First floor. Really? The stairs were right there.\"", "The elevator says, \"One. Casseroles and arguments.\""],
	["The elevator says, \"Second floor. Shoes, underwear, despair.\"", "The elevator says, \"Two. The dog in number six says hello.\""],
	["The elevator says, \"Third floor. I'm starting to sweat.\"", "The elevator says, \"Three. Home of the guy with the drill.\""],
	["The elevator says, \"Fourth floor. A view, dust, a grand piano.\"", "The elevator says, \"Four. Above this it's just pigeons and the machine room.\""]]
const HEAVY: Array = ["The elevator says, \"Which one of you had lunch?\"", "The elevator says, \"I'm not moving. On principle. And weight.\"", "The elevator says, \"Somebody get out, please. Ideally the piano.\""]

@export var lift: NodePath = ^"../Winda"

var _lift: Lift
var _phase: int = 0
var _roll: int = 0


func _ready() -> void:
	_lift = get_node(lift) as Lift


func _inside(p: Player) -> bool:
	var at: Vector3 = _lift.car.to_local(p.global_position)
	return at.x > -0.1 and at.x < _lift.car_size.x + 0.1 and absf(at.z) < _lift.car_size.z * 0.5 + 0.1 and at.y > -0.3 and at.y < 1.5


func _process(_delta: float) -> void:
	var now: int = _lift.phase
	if now == _phase or _lift.car == null:
		return
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var riding: bool = me != null and _inside(me)
	_roll += 1
	if riding and now == Lift.Phase.OPENING and _phase == Lift.Phase.RIDE:
		GearFx.sound(get_tree(), "res://assets/audio/domy/dzwonek.wav", _lift.car.global_position + Vector3.UP * 2.0, -4.0, 1.3, 10.0)
		var lines: Array = FLOORS[mini(_lift.at, FLOORS.size() - 1)]
		get_tree().call_group("hud", "show_alert", lines[_roll % lines.size()], "CartoonPanel")
	elif riding and now == Lift.Phase.STUCK:
		get_tree().call_group("hud", "show_alert", HEAVY[_roll % HEAVY.size()], "CartoonPanel")
	elif riding and now == Lift.Phase.RIDE:
		GearFx.sound(get_tree(), "res://assets/audio/domy/lody.wav", _lift.car.global_position + Vector3.UP * 2.0, -12.0, 0.72, 8.0)
	_phase = now
