class_name TurtleRace
extends Area3D
## SPEEDY 500: dwa żółwie ścigają się od marca. Doping przyspiesza je z „prawie wcale” do „widać gołym okiem”; na mecie konfetti,
## fotokomórka i od nowa. Środek toru w (0, 0, 0), start po stronie -X, meta +X. Pozycje liczy host, reszta dostaje je co sekundę.

const CHEER: float = 6.0
const SAY: Array = ["Żółw przyspieszył. Sędzia prosi o powtórkę w normalnym tempie.", "Dopingujecie szczerze. On to doceni we wtorek.", "Prędkość: 0,09 km/h. Mandat w drodze.", "Numer 1 zatrzymał się na przemyślenia.", "Kurs u bukmachera: 1 do „kiedyś”."]
const WIN: Array = ["META! Czas: dwa miesiące i cztery dni. Rekord toru!", "FOTOFINISZ! Zdjęcie jeszcze się naświetla.", "Zwycięzca nie wie, że wygrał. Zwycięzca śpi."]

@export var models: Array[PackedScene]
@export var length: float = 1.56
@export var gap: float = 0.19

var run: PackedFloat32Array = [0.0, 0.0]
var cheer: float = 0.0
var races: int = 0
var _t: float = 0.0
var _racers: Array[Node3D] = []
var _send: float = 0.0
var _mood := Vector2.ONE


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length + 0.2, 0.40, 0.56)
	cs.shape = box
	cs.position.y = 0.20
	add_child(cs)
	for i in 2:
		var r: Node3D = models[i % models.size()].instantiate()
		add_child(r)
		WalkinShell.dress(r)
		r.scale = Vector3.ONE * 0.62
		r.rotation.y = PI * 0.5
		for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 20.0
		_racers.append(r)
	run = PackedFloat32Array([0.35, 0.42])


func interact_text() -> String:
	return "" if cheer > 0.0 else "Dopinguj żółwie"


func interact() -> void:
	if cheer > 0.0:
		return
	if multiplayer.is_server():
		_server_cheer()
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server() and cheer <= 0.0:
		_server_cheer()


func _server_cheer() -> void:
	_mood = Vector2(randf_range(0.5, 1.5), randf_range(0.5, 1.5))
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_cheer(randi() & 0xFFFF)
	else:
		_rpc_cheer.rpc(randi() & 0xFFFF)


@rpc("authority", "call_local", "reliable")
func _rpc_cheer(roll: int) -> void:
	cheer = CHEER
	_sound("emotes/whistle_hey", -2.0)
	get_tree().call_group("live", "react", "toy")
	_tell(SAY[roll % SAY.size()])


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_at(a: float, b: float) -> void:
	run[0] = a
	run[1] = b


@rpc("authority", "call_local", "reliable")
func _rpc_win(who: int, roll: int) -> void:
	races += 1
	GearFx.confetti(get_tree(), to_global(Vector3(length * 0.5, 0.45, 0)), Vector3.UP)
	_sound("sprzet/konfetti", 0.0)
	_tell("Numer %d! %s" % [who + 1, WIN[roll % WIN.size()]])
	run[0] = 0.0
	run[1] = 0.0


func _process(delta: float) -> void:
	_t += delta
	cheer = maxf(cheer - delta, 0.0)
	for i in 2:
		var pace: float = (0.0022 if cheer <= 0.0 else 0.045 * _mood[i]) * (0.6 + 0.4 * sin(_t * 1.3 + i * 2.0))
		run[i] = minf(run[i] + pace * delta, 1.0)
		var step: float = run[i] * 60.0
		_racers[i].position = Vector3((run[i] - 0.5) * length, 0.042, (i - 0.5) * gap)
		_racers[i].rotation = Vector3(0.0, PI * 0.5 + 0.06 * sin(step), 0.05 * sin(step * 2.0) + (0.03 * sin(_t * 18.0) if cheer > 0.0 else 0.0))
	if not multiplayer.is_server():
		return
	for i in 2:
		if run[i] >= 1.0:
			if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
				_rpc_win(i, randi() & 0xFFFF)
			else:
				_rpc_win.rpc(i, randi() & 0xFFFF)
			return
	_send -= delta
	if _send <= 0.0 and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_send = 1.0
		_rpc_at.rpc(run[0], run[1])


func _tell(line: String) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 8.0:
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


func _sound(file: String, db: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/%s.wav" % file)
	a.volume_db = db
	a.max_distance = 20.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
