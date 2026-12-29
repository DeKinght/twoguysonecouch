class_name Crusher
extends Node3D
## Zgniatarka na złomowisku: taśma wciąga graty do paszczy, szczęki je zgniatają, a z drugiej strony
## wypada kostka - ten sam mebel, tylko w formacie paczki.
##
## Taśma jedzie wzdłuż +X węzła, od `belt_start` do `belt_end`. Fizykę i zaliczanie rzeczy robi host,
## animację każdy u siebie (RPC). Gracza maszyna wypluwa z powrotem na taśmę.

signal pressed                             ## u każdego: szczęki właśnie ruszyły (CubeJudge liczy combo)

const JAW: PackedScene = preload("res://assets/models/zlecenia/zgniatarka_szczeka.glb")
const PRESS: AudioStream = preload("res://assets/audio/items/zgniatarka.wav")
const RUBBER: Material = preload("res://scenes/houses/materials/zlecenia/guma.tres")
const SLAT: Material = preload("res://scenes/houses/materials/zlecenia/stal.tres")

const BELT_SPEED := 1.15
const SLAT_GAP := 0.42
const CLOSE_TIME := 0.55
const HOLD_TIME := 0.45
const OPEN_TIME := 0.7
const CUBE := 0.52            ## bok kostki [m]
const MAX_CUBES := 24
const FEED := 0.9             ## tyle za taśmą rzecz jeszcze jedzie [m]

@export var belt_start: Vector3 = Vector3(-3.6, 0.30, 0.0)
@export var belt_end: Vector3 = Vector3(0.0, 1.12, 0.0)
@export var belt_width: float = 2.2
## Paszcza: środek podstawy (X, Y, Z) i wymiary.
@export var chamber: Vector3 = Vector3(1.05, 1.12, 0.0)
@export var chamber_size: Vector3 = Vector3(1.9, 1.9, 2.3)
## Pierwsza kostka i kierunek układania rzędu.
@export var pile: Vector3 = Vector3(2.75, 0.05, -1.2)

var _area: Area3D
var _jaws: Array[Node3D] = []
var _slats: Array[MeshInstance3D] = []
var _roll: float = 0.0
var _busy: float = 0.0
var _cubes: int = 0
var _player: AudioStreamPlayer3D


func _ready() -> void:
	var way: Vector3 = belt_end - belt_start
	var length: float = way.length()
	var tilt := Basis(Vector3.BACK, atan2(way.y, way.x))
	var body := StaticBody3D.new()
	body.name = "Tasma"
	body.transform = Transform3D(tilt, belt_start + way * 0.5 - tilt.y * 0.06)
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 0.12, belt_width)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	body.constant_linear_velocity = global_basis * way.normalized() * BELT_SPEED
	var band := BoxMesh.new()
	band.size = Vector3(length, 0.05, belt_width - 0.04)
	band.material = RUBBER
	var band_node := MeshInstance3D.new()
	band_node.mesh = band
	band_node.position.y = 0.025
	body.add_child(band_node)
	var bar := BoxMesh.new()
	bar.size = Vector3(0.07, 0.026, belt_width - 0.10)
	bar.material = SLAT
	for i in int(length / SLAT_GAP):
		var slat := MeshInstance3D.new()
		slat.mesh = bar
		body.add_child(slat)
		_slats.append(slat)

	# Podajnik od końca taśmy do szczęk: drobiazgi (wazon, karton) zjeżdżały z taśmy, stawały przed paszczą i nigdy do niej nie trafiały.
	var feed := StaticBody3D.new()
	feed.name = "Podajnik"
	var fcs := CollisionShape3D.new()
	var plate := BoxShape3D.new()
	plate.size = Vector3(FEED, 0.10, chamber_size.z)
	fcs.shape = plate
	feed.add_child(fcs)
	add_child(feed)
	feed.position = Vector3(belt_end.x + FEED * 0.5, chamber.y - 0.05 + 0.006, chamber.z)
	feed.constant_linear_velocity = global_basis * Vector3.RIGHT * BELT_SPEED

	_area = Area3D.new()
	_area.name = "Paszcza"
	_area.collision_layer = 0
	_area.collision_mask = 4 | Player.PLAYERS_LAYER
	_area.monitorable = false
	var box := BoxShape3D.new()
	box.size = Vector3(chamber_size.x * 0.75, chamber_size.y, chamber_size.z)
	var acs := CollisionShape3D.new()
	acs.shape = box
	_area.add_child(acs)
	add_child(_area)
	_area.position = chamber + Vector3(chamber_size.x * 0.10, chamber_size.y * 0.5, 0.0)
	_area.body_entered.connect(_on_body_entered)

	for side: float in [-1.0, 1.0]:
		var jaw: Node3D = JAW.instantiate()
		add_child(jaw)
		jaw.rotation.y = 0.0 if side < 0.0 else PI
		jaw.position = _jaw_at(side, 0.0)
		_jaws.append(jaw)
	_player = AudioStreamPlayer3D.new()
	_player.stream = PRESS
	_player.unit_size = 6.0
	_player.max_distance = 45.0
	_player.position = _area.position
	add_child(_player)


## Szczęka: closed 0 = przy ścianie, 1 = na środku.
func _jaw_at(side: float, closed: float) -> Vector3:
	return chamber + Vector3(0.0, 0.0, side * lerpf(chamber_size.z * 0.5, CUBE * 0.5, closed))


func _physics_process(delta: float) -> void:
	_roll = fposmod(_roll + BELT_SPEED * delta, SLAT_GAP)
	var length: float = (belt_end - belt_start).length()
	for i in _slats.size():
		_slats[i].position = Vector3(-length * 0.5 + i * SLAT_GAP + _roll + 0.02, 0.058, 0.0)
	_busy = maxf(_busy - delta, 0.0)
	if _busy > 0.0 or not multiplayer.is_server():
		return
	for node: Node3D in _area.get_overlapping_bodies():
		var item := node as Grabbable
		if item == null or item._destroyed or item.holder_count > 0 or item.carrier != null or item.is_queued_for_deletion():
			continue
		_busy = CLOSE_TIME + HOLD_TIME + OPEN_TIME
		if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			_rpc_press(item.get_path())
		else:
			_rpc_press.rpc(item.get_path())
		get_tree().create_timer(CLOSE_TIME).timeout.connect(_swallow.bind(item))
		return


## Host: szczęki się zeszły - rzecz znika, a zlecenie ją zalicza.
func _swallow(entry: Variant) -> void:  # bez typu - rzecz mogła zniknąć, zanim szczęki się zeszły
	if not is_instance_valid(entry) or (entry as Grabbable)._destroyed or (entry as Grabbable).is_queued_for_deletion():
		return
	var item := entry as Grabbable
	var job := get_tree().get_first_node_in_group("job") as JobSession
	var counted: bool = job != null and job.server_crush(item)
	if not counted and item.has_value():
		item.server_write_off()  # nie to miało iść na złom
	item._server_destroy(false)


@rpc("authority", "call_local", "reliable")
func _rpc_press(path: NodePath) -> void:
	var item := get_node_or_null(path) as Grabbable
	if item != null:
		_make_cube(item.model, item.model_scale)
	_chomp()


## Wrak z żurawia (MagnetCrane): szczęki i kostka bez rzeczy ze zlecenia. Wołane u każdego.
func press_model(model: PackedScene) -> void:
	_busy = CLOSE_TIME + HOLD_TIME + OPEN_TIME
	_make_cube(model, 1.0)
	_chomp()


func _chomp() -> void:
	_player.pitch_scale = randf_range(0.94, 1.06)
	_player.play()
	pressed.emit()
	for i in _jaws.size():
		var side: float = -1.0 if i == 0 else 1.0
		var tw := create_tween()
		tw.tween_property(_jaws[i], "position", _jaw_at(side, 1.0), CLOSE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(HOLD_TIME)
		tw.tween_property(_jaws[i], "position", _jaw_at(side, 0.0), OPEN_TIME).set_trans(Tween.TRANS_SINE)


## Kostka z modelu rzeczy ściśniętego do CUBE - wyjeżdża bokiem i ląduje na stosie.
func _make_cube(model: PackedScene, model_scale: float) -> void:
	if model == null:
		return
	var holder := Node3D.new()
	var visual: Node3D = model.instantiate()
	holder.add_child(visual)
	add_child(holder)
	var box: AABB = ItemCatalog.mesh_bounds(visual, holder)
	if box.size.x < 0.001 or box.size.y < 0.001 or box.size.z < 0.001:
		holder.queue_free()
		return
	var squash := Vector3(CUBE, CUBE * randf_range(0.8, 1.0), CUBE) / box.size
	visual.transform = Transform3D(Basis.from_scale(squash), Vector3(0, 0, 0)) * visual.transform
	visual.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z) * squash
	for n in visual.find_children("*", "CollisionObject3D", true, false):
		n.queue_free()
	holder.visible = false
	var spot: int = _cubes % MAX_CUBES
	var old: Node = get_node_or_null("Kostka%d" % spot)
	if old != null:
		old.name = "Stara"
		old.queue_free()
	holder.name = "Kostka%d" % spot
	_cubes += 1
	@warning_ignore("integer_division")
	var target: Vector3 = pile + Vector3(0.0, (spot / 4) * (CUBE - 0.02), (spot % 4) * (CUBE + 0.09))
	target += Vector3(randf_range(-0.04, 0.04), 0.0, randf_range(-0.03, 0.03))
	holder.position = chamber + Vector3(0.2, 0.1, 0.0)
	holder.rotation.y = randf_range(-0.2, 0.2)
	var out := Vector3(pile.x, chamber.y + 0.25, clampf(target.z, -0.4, 0.4))
	var tw := create_tween()
	tw.tween_interval(CLOSE_TIME + HOLD_TIME * 0.6)
	tw.tween_callback(holder.show)
	tw.tween_property(holder, "position", out, 0.7)
	tw.tween_property(holder, "position", target, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Gracz w paszczy: maszyna go wypluwa.
func _on_body_entered(body: Node3D) -> void:
	var player := body as Player
	if player == null or not player.is_local:
		return
	var back: Vector3 = global_basis * Vector3(-5.5, 3.2, 0.0)
	player.knock_down(back, 1.8)
