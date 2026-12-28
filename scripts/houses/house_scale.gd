class_name HouseScale
extends Area3D
## Waga najazdowa w podłodze (chłodnia): pokazuje, ile waży to, co na niej stoi - także razem z tym, kto to niesie.
## Każdy gracz liczy u siebie z tego, co i tak widzi, więc nic nie trzeba synchronizować.

const WORKER: float = 95.0
const COMMENTS: Array = [[1.0, "who's there?"], [90.0, "carrying alone?"], [130.0, "how's the diet?"], [220.0, "nice shoes"], [350.0, "careful..."], [600.0, "OJ"], [99999.0, "PLEASE FIRE ME"]]

@export var size: Vector2 = Vector2(1.5, 1.3)
@export var screen: Vector3               ## środek wyświetlacza w układzie domu
@export var screen_yaw: float = 0.0

var _label: Label3D
var _small: Label3D
var _shown: float = 0.0
var _t: float = 0.0
var _last: int = -1


func _ready() -> void:
	collision_layer = 0
	collision_mask = Player.PLAYERS_LAYER | 4 | Grabbable.CARRIED_LAYER
	monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 1.9, size.y)
	cs.shape = box
	cs.position.y = 0.95
	add_child(cs)
	_label = _text(56, 0.0022, 0.012)
	_small = _text(26, 0.0017, -0.062)


func _text(px: int, pixel: float, up: float) -> Label3D:
	var l := Label3D.new()
	l.font = load("res://assets/ui/fonts/terminal.ttf")
	l.font_size = px
	l.pixel_size = pixel
	l.modulate = Color(0.45, 1.0, 0.75)
	l.outline_size = 0
	l.shaded = false
	l.visibility_range_end = 22.0
	get_parent().add_child.call_deferred(l)
	l.position = screen + Basis(Vector3.UP, deg_to_rad(screen_yaw)) * Vector3(0, 0.045 + up, 0.0)
	l.rotation.y = deg_to_rad(screen_yaw)
	return l


## Ile teraz stoi na płycie [kg].
func load_kg() -> float:
	var kg: float = 0.0
	for body: Node3D in get_overlapping_bodies():
		if body is Player:
			kg += WORKER
		elif body is Grabbable:
			kg += (body as Grabbable).mass
	return kg


func _physics_process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	_shown = lerpf(_shown, load_kg(), 0.35)
	var kg: int = roundi(_shown)
	if kg == _last:
		return
	if (_last <= 0) != (kg <= 0) and is_inside_tree():
		GearFx.sound(get_tree(), "res://assets/audio/ui/komp_bip.wav", global_position, -8.0)
	_last = kg
	_label.text = "%d kg" % kg
	for c: Array in COMMENTS:
		if float(kg) < float(c[0]):
			_small.text = c[1]
			break
