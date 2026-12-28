class_name HoopContest
extends StaticBody3D
## Konkurs przy koszu w garażu: E na czerwonym guziku i cała ekipa ma 60 sekund na rzuty piłką (trafienia liczy
## GarageRoom). Punkty idą do wspólnego worka, rekord zapisuje się na tego, kto trafił najwięcej. Czas i wynik liczy host.

const TIME: float = 60.0

var left: float = -1.0             ## ile zostało [s], < 0 = nie trwa
var points: int = 0
var screen: Label3D                ## tablica wyników na koszu
var _by: Dictionary = {}           ## host: peer -> punkty
var _tick: int = 0
var _plate: Label3D


func _init() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 0.42, 0.12)
	cs.shape = box
	cs.position = Vector3(0, 0, 0.04)
	add_child(cs)
	add_child((load("res://assets/models/minigry/guzik_kosz.glb") as PackedScene).instantiate())
	_plate = Label3D.new()
	_plate.font = UITheme.hud_font(800)
	_plate.font_size = 46
	_plate.pixel_size = 0.0017
	_plate.outline_size = 12
	_plate.outline_modulate = UITheme.INK
	_plate.position = Vector3(0, 0.31, 0.02)
	add_child(_plate)
	Company.changed.connect(_write)
	_write()
	set_process(false)


func _write() -> void:
	var r: Dictionary = Company.records.get("kosz", {})
	_plate.text = "60 SEC CHALLENGE" + ("" if r.is_empty() else "\nBEST: %s %d" % [String(r["name"]).left(12), int(r["score"])])


func interact_text() -> String:
	return "" if left >= 0.0 else "Free throw contest: 60 seconds"


func interact() -> void:
	if multiplayer.is_server():
		_server_start()
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_server_start()


func _tell(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


func _server_start() -> void:
	if left >= 0.0:
		return
	_by.clear()
	_tell(&"_rpc_start", [])


@rpc("authority", "call_local", "reliable")
func _rpc_start() -> void:
	left = TIME
	points = 0
	_tick = ceili(TIME)
	_sound("syrena", -8.0)
	set_process(true)
	_say("60 seconds! Grab a ball and shoot!", "CartoonYellow")


## Host: ktoś trafił (GarageRoom).
func server_basket(peer: int, n: int) -> void:
	if left >= 0.0:
		_by[peer] = int(_by.get(peer, 0)) + n


## U wszystkich, razem z trafieniem.
func add(n: int) -> void:
	if left >= 0.0:
		points += n


func _process(delta: float) -> void:
	left -= delta
	var now: int = ceili(maxf(left, 0.0))
	if now != _tick:
		_tick = now
		if now <= 10 and now > 0:
			_sound("tyk_wysoki" if now <= 3 else "tyk", -8.0)
	screen.text = "%d:%02d\n%d" % [now / 60, now % 60, points]
	if left > 0.0:
		return
	if multiplayer.is_server():
		var total: int = 0
		var best: int = 0
		for peer: int in _by:
			total += _by[peer]
			if best == 0 or _by[peer] > _by[best]:
				best = peer
		var name: String = Net.get_player_name(best) if best != 0 else ""
		_tell(&"_rpc_end", [total, name, total > 0 and Company.server_record("kosz", name, total)])
	elif left < -3.0:   # host zniknął albo się spóźnia
		_rpc_end(points, "", false)


@rpc("authority", "call_local", "reliable")
func _rpc_end(total: int, best: String, record: bool) -> void:
	left = -1.0
	points = total
	set_process(false)
	screen.text = str(total)
	_sound("syrena", -4.0)
	if total == 0:
		_say("Time's up! Zero points. The hoop's offended.", "CartoonRed")
		return
	_sound("brawa", -4.0)
	if record:
		GearFx.confetti(get_tree(), global_position + Vector3(0, 1.4, 0) + global_basis.z * 0.5, Vector3.UP)
	_say("Time's up! %d pts%s. Top scorer: %s" % [total, ", NEW RECORD" if record else "", best], "CartoonGreen")


func _sound(id: String, db: float) -> void:
	GearFx.sound(get_tree(), MiniGame.SOUNDS % id, global_position, db, 1.0, 30.0)


## Tylko tym, którzy są w pobliżu.
func _say(text: String, style: String) -> void:
	var p: Player = Net.get_player(multiplayer.get_unique_id())
	if p != null and p.global_position.distance_to(global_position) < 14.0:
		get_tree().call_group("hud", "show_alert", text, style)
