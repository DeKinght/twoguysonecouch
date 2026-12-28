class_name GrannyChair
extends Area3D
## Babcia na bujanym fotelu robi szalik, który ma już trzydzieści metrów. Zagadana karmi: pierogi działają jak napój „Dźwig” (GearHands.drink)
## - przez chwilę więcej siły, potem beknięcie i zadyszka. Każdemu daje dokładkę po REST sekundach. Styk biegunów z podłogą w (0, 0, 0), przód = +Z.

const REST: float = 70.0
const FAR: float = 22.0
const SAY: Array = ["\"Eat, child. You're as skinny as that ladder.\" You feel the power of dumplings!", "\"Twelve? That's an appetizer.\" The dumplings went straight to your arms.", "\"The couch can wait. Dumplings can't.\" Power, +1 grandma.", "\"Cabbage for strength, cheese for brains. I'm giving you cabbage.\""]
const FULL: Array = ["\"Let it settle first. Then you get seconds.\"", "\"Don't carry that out. Not that either. And not that.\"", "\"That magazine rack's from 1974. I'm going to finish reading it.\"", "\"The scarf? It'll be done by winter. One of them.\"", "\"Cat number three? Under the bed or on the stove. Or that was number five.\""]

@export var chair: PackedScene

var fed: Dictionary = {}                  ## peer -> do kiedy najedzony [s gry]
var _rock: Node3D
var _granny: HouseGuest
var _t: float = 0.0
var _push: float = 0.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.80, 1.30, 0.90)
	cs.shape = box
	cs.position = Vector3(0, 0.75, 0.05)
	add_child(cs)
	_rock = Node3D.new()
	add_child(_rock)
	var body: Node3D = chair.instantiate()
	_rock.add_child(body)
	WalkinShell.dress(body)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 30.0
	var granny := HouseGuest.new()
	granny.name = "Babcia"
	granny.kinds = PackedInt32Array([2])
	granny.clips = PackedStringArray(["Idle_3", "Listening_Gesture"])
	granny.sit = true
	granny.key = 1
	granny.position = Vector3(0, 0.50, 0.02)
	granny.rotation.y = PI
	_rock.add_child(granny)
	_granny = granny


## Nocne włamanie: babcia śpi w łóżku, fotel jest pusty.
func night() -> void:
	collision_layer = 0


func interact_text() -> String:
	return "Let her feed you" if _now() >= float(fed.get(multiplayer.get_unique_id(), 0.0)) else "Chat with Grandma"


func interact() -> void:
	var me: int = multiplayer.get_unique_id()
	var hungry: bool = _now() >= float(fed.get(me, 0.0))
	if hungry:
		fed[me] = _now() + REST
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_feed(me, hungry, randi() & 0xFFFF)
	else:
		_rpc_feed.rpc(me, hungry, randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_feed(peer: int, hungry: bool, roll: int) -> void:
	_push = 1.0
	if is_instance_valid(_granny):
		_granny.face.say("happy", 4.0)
	var who: Player = Net.get_player(peer)
	if hungry and who != null:
		who.gear.drink()
		GearFx.sound(get_tree(), "res://assets/audio/emotes/gulp.wav", who.global_position + Vector3.UP * 1.3, 2.0)
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 7.0:
		var lines: Array = SAY if hungry else FULL
		get_tree().call_group("hud", "show_alert", lines[roll % lines.size()], "CartoonPanel")


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > FAR:
		return
	_t += delta
	_push = maxf(_push - delta * 0.4, 0.0)
	var a: float = sin(_t * 1.9) * (0.10 + 0.07 * _push)
	_rock.rotation.x = a
	_rock.position = Vector3(0, 0.012 * absf(a) * 8.0, -a * 0.85 * 0.5)      # toczy się po biegunach
