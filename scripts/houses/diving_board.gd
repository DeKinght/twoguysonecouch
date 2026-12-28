class_name DivingBoard
extends Node3D
## Trampolina nad basenem (willa): deska ugina się pod nogami, wybicie z końca niesie wysoko, a trzy flamingi oceniają skok.
## Punkty: czas lotu, obroty w powietrzu i - ku rozpaczy lekarza - upadek na brzuch ("Padnij" w locie).
## Skok liczy u siebie ten, kto skacze (jak SlipZone), wynik rozsyła do wszystkich. Oś deski = +X, wierzch na wysokości `top`.

const LENGTH: float = 2.45
const WIDTH: float = 0.34
const KICK_UP: float = 2.5                ## dodatek do wyskoku na samym końcu deski [m/s]
const KICK_OUT: float = 1.4
const FLOP: float = 3.0                   ## premia za brzuch

@export var top: float = 0.16
@export var pool: NodePath = ^"../Basen"
@export var judges: PackedVector3Array    ## tabliczki jury w układzie domu
@export var judges_yaw: float = 0.0

var diving: bool = false

var _board: Node3D
var _bend: float = 0.0
var _speed: float = 0.0
var _was_on: bool = false
var _at: float = 0.0
var _time: float = 0.0
var _spin: float = 0.0
var _yaw: float = 0.0
var _flop: bool = false
var _boards: Array[Label3D] = []
var _show: float = 0.0


func _ready() -> void:
	_board = (load("res://assets/models/zlecenia/zab_deska.glb") as PackedScene).instantiate()
	add_child(_board)
	WalkinShell.dress(_board)
	_board.position.y = top - 0.026
	for p: Vector3 in judges:
		var l := Label3D.new()
		l.font = load("res://assets/ui/fonts/terminal.ttf")
		l.font_size = 64
		l.pixel_size = 0.0019
		l.outline_size = 0
		l.shaded = false
		l.modulate = Color(1.0, 0.35, 0.3)
		l.text = "-.-"
		l.visibility_range_end = 30.0
		get_parent().add_child.call_deferred(l)
		l.position = p
		l.rotation.y = judges_yaw
		_boards.append(l)


func _exit_tree() -> void:
	for l: Label3D in _boards:
		if is_instance_valid(l):
			l.queue_free()


func _physics_process(delta: float) -> void:
	if _show > 0.0:
		_show -= delta
		if _show <= 0.0:
			for l: Label3D in _boards:
				l.text = "-.-"
	var load_: float = 0.0
	for n: Node in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p == null:
			continue
		var q: Vector3 = to_local(p.global_position)
		var on: bool = q.x > 0.05 and q.x < LENGTH + 0.1 and absf(q.z) < WIDTH and q.y > top - 0.12 and q.y < top + 0.25
		if on:
			load_ = maxf(load_, q.x / LENGTH)
		if p.is_local:
			_mine(p, q, on, delta)
	# deska jak sprężyna: ciągnie do ugięcia od ciężaru, po skoku drga
	_speed += ((load_ * 0.10 - _bend) * 420.0 - _speed * 7.0) * delta
	_bend = clampf(_bend + _speed * delta, -0.16, 0.22)
	_board.rotation.z = -_bend


func _mine(p: Player, q: Vector3, on: bool, delta: float) -> void:
	if diving:
		_time += delta
		_spin += absf(wrapf(p.rotation.y - _yaw, -PI, PI))
		_yaw = p.rotation.y
		_flop = _flop or p.is_down()
		p._knock_immune = maxf(p._knock_immune, 0.4)       # woda ratuje: nogi całe
		var water := get_node_or_null(pool) as Pool
		if water != null:
			var w: Vector3 = water.to_local(p.global_position)
			if w.y < 0.05 and absf(w.x) < water.size.x * 0.5 + 0.1 and absf(w.z) < water.size.z * 0.5 + 0.1:
				diving = false
				_land()
				return
		if (p.is_on_floor() and _time > 0.3) or _time > 6.0:
			diving = false
			if not on:                                     # z powrotem na desce = po prostu się buja
				get_tree().call_group("hud", "show_alert", "The pool was over there. The judges looked away.", "CartoonPanel")
		return
	var grounded: bool = p.is_on_floor()
	if on and grounded:
		_was_on = true
		_at = clampf(q.x / LENGTH, 0.0, 1.0)
	elif _was_on:
		_was_on = false
		if grounded or p.is_down():
			return
		var k: float = smoothstep(0.35, 0.95, _at)
		if p.velocity.y > 1.0:                             # wyskok, nie zejście
			p.velocity.y += KICK_UP * k
			p.velocity += global_basis.x.normalized() * KICK_OUT * k
			_speed = -3.2
		if _at > 0.45:
			diving = true
			_time = 0.0
			_spin = 0.0
			_flop = false
			_yaw = p.rotation.y


func _land() -> void:
	var base: float = clampf(_time * 3.4, 0.0, 6.0) + _spin / TAU * 1.6 + (FLOP if _flop else 0.0)
	var marks: Array = [_mark(base + randf_range(-0.8, 1.2)), _mark(base - 2.5 + randf_range(-0.5, 0.5)), _mark(maxf(base, 9.0) + 1.0)]
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_marks(marks, _flop)
	else:
		_rpc_marks.rpc(marks, _flop)
	get_tree().call_group("hud", "show_alert", _verdict((marks[0] + marks[1] + marks[2]) / 3.0), "CartoonPanel")


static func _mark(x: float) -> float:
	return clampf(roundf(x * 2.0) / 2.0, 0.0, 10.0)


func _verdict(avg: float) -> String:
	if _flop:
		return ["Belly flop! The judges stood up. One flamingo fainted.", "SPLAT of the year. The red mark's free.", "Classic plank. But not the one you jumped off."][randi() % 3]
	if avg >= 8.0:
		return "Average, %.1f. The Olympics called, but the line was busy." % avg
	if avg >= 5.0:
		return "Average, %.1f. The third flamingo is your mom." % avg
	return "Average, %.1f. A sack of potatoes had better form." % avg


@rpc("any_peer", "call_local", "reliable")
func _rpc_marks(marks: Array, flop: bool) -> void:
	for i in mini(marks.size(), _boards.size()):
		_boards[i].text = "%.1f" % clampf(float(marks[i]), 0.0, 10.0) if float(marks[i]) < 10.0 else "10"
	_show = 9.0
	get_tree().call_group("live", "react", "dive")
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/emotes/clap.wav" if not flop else "res://assets/audio/emotes/aah.wav")
	a.max_distance = 30.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
