class_name SlipZone
extends Area3D
## Śliskie miejsce: rozlane piwo w klubie, lód w chłodni. Gracz ma tu gorszą przyczepność,
## a kto przez nie biegnie (albo ostro skręca w pędzie), może wywinąć orła.
##
## Działa u właściciela postaci (każdy liczy swojego gracza), więc nie wymaga synchronizacji:
## upadek rozsyła sam Player.knock_down.

## Rozmiar kałuży (X, Z) [m]. Wysokość strefy jest stała - liczy się to, co przy podłodze.
@export var size: Vector2 = Vector2(1.4, 1.0)
## Przyczepność: 1 = zwykła podłoga, 0 = lód.
@export_range(0.05, 1.0, 0.05) var grip: float = 0.18
## Od jakiej prędkości [m/s] można się przewrócić i jaka jest szansa na sekundę biegu.
@export var fall_speed: float = 4.7
@export_range(0.0, 10.0, 0.1) var fall_chance: float = 2.2
@export var fall_time: float = 1.6

const HEIGHT := 0.5
const COOLDOWN := 2.5   ## po upadku chwila spokoju

var _inside: Player
var _calm: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = Player.PLAYERS_LAYER
	monitorable = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, HEIGHT, size.y)
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = HEIGHT * 0.5
	add_child(node)
	body_entered.connect(_on_entered)
	body_exited.connect(_on_exited)


func _on_entered(body: Node3D) -> void:
	if body is Player and (body as Player).is_local:
		_inside = body
		_inside.slip_zones[self] = grip


func _on_exited(body: Node3D) -> void:
	if body == _inside:
		_inside.slip_zones.erase(self)
		_inside = null


func _exit_tree() -> void:
	if is_instance_valid(_inside):
		_inside.slip_zones.erase(self)
	_inside = null


func _physics_process(delta: float) -> void:
	_calm = maxf(0.0, _calm - delta)
	if not is_instance_valid(_inside) or _calm > 0.0 or _inside.is_down() or not _inside.is_on_floor():
		return
	var v := Vector3(_inside.velocity.x, 0.0, _inside.velocity.z)
	if v.length() >= fall_speed and randf() < fall_chance * delta:
		_calm = COOLDOWN
		_inside.knock_down(v * 0.35 + Vector3.UP * 1.6, fall_time, 0.2)   # nogi uciekają spod ciała
