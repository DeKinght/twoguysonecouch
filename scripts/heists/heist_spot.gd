class_name HeistSpot
extends StaticBody3D
## Miejsce na E przy okradanym domu: pod czym mógł zostać klucz (wycieraczka, doniczka, krasnal), skrzynka telefoniczna
## (przecięty kabel = nikt nie zadzwoni po policję) i panel alarmu.

const MODELS: Dictionary = {"wycieraczka": "wycieraczka", "doniczka": "doniczka_klucz", "krasnal": "", "telefon": "skrzynka_tel", "alarm": "panel_alarmu"}
const EMPTY: Dictionary = {
	"wycieraczka": ["Under the doormat, sand and a pizza flyer.", "Under the doormat, a second, smaller doormat."],
	"doniczka": ["Under the flowerpot, a snail. It looks at you with reproach.", "Under the flowerpot, only dirt and disappointment."],
	"krasnal": ["The gnome's not talking. There's no key under it.", "The gnome's hollow inside. Like that promise."],
}
const ARM_TIME: float = 25.0          ## tyle ma się na rozbrojenie alarmu
const HOWL_TIME: float = 20.0

var session: HeistSession
var kind: String = ""
var lucky: bool = false
var used: bool = false
## Alarm: 0 czuwa, >0 odlicza, -1 rozbrojony, -2 wyje.
var left: float = 0.0
var _visual: Node3D
var _beep: float = 0.0
var _howl: float = 0.0
var _light: OmniLight3D


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = {"wycieraczka": Vector3(0.75, 0.12, 0.5), "telefon": Vector3(0.5, 0.6, 0.3), "alarm": Vector3(0.35, 0.4, 0.2)}.get(kind, Vector3(0.45, 0.6, 0.45))
	cs.shape = box
	cs.position.y = box.size.y * 0.5 if kind in ["wycieraczka", "doniczka", "krasnal"] else 0.0
	add_child(cs)
	var model: String = MODELS.get(kind, "")
	if model != "" and ResourceLoader.exists("res://assets/models/wlamanie/%s.glb" % model):
		_visual = (load("res://assets/models/wlamanie/%s.glb" % model) as PackedScene).instantiate()
		add_child(_visual)
	elif kind == "krasnal":
		_visual = (load("res://assets/models/meble/krasnal.glb") as PackedScene).instantiate()
		add_child(_visual)
	if kind == "alarm":
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.15, 0.1)
		_light.omni_range = 5.0
		_light.light_energy = 0.0
		_light.position.z = 0.25
		add_child(_light)


func interact_text() -> String:
	if used:
		return ""
	match kind:
		"telefon":
			var me := Net.get_player(multiplayer.get_unique_id())
			return "Cut the phone line (hold)" if me != null and me.gear.has("bolt_cutter") else "Phone box (you need bolt cutters)"
		"alarm":
			if left > 0.0:
				return "Disarm the alarm (%d s)" % ceili(left)
			return "Alarm panel" if left == 0.0 else ""
	return "Look under: %s" % kind


func interact() -> void:
	var me := Net.get_player(multiplayer.get_unique_id())
	if used or me == null:
		return
	match kind:
		"telefon":
			if me.gear.has("bolt_cutter"):
				session.work.start("cut", self)
			else:
				get_tree().call_group("hud", "show_alert", "That's a thick cable. Bolt cutters would help.", "CartoonYellow")
		"alarm":
			if left < 0.0:            # rozbrojony albo już wyje
				return
			if me.gear.has("alarm_jammer"):
				session.request("spot", get_path(), ["jammer"])
			else:
				session.work.start("code", self)
		_:
			session.request("spot", get_path(), ["look"])


func server_use(who: Player, how: String) -> void:
	match how:
		"look":
			_share("_rpc_look", [randi() % 2])
			if lucky:
				session.server_got_key(who)
			else:
				_whisper(who, EMPTY[kind][randi() % 2])
		"cut":
			_share("_rpc_used", [])
			session.server_phone_cut()
			session.alert_all("Line cut. Nobody's calling anybody from here.", "CartoonGreen")
		"code", "jammer":
			if left >= 0.0:
				_share("_rpc_alarm", [-1.0])
				session.alert_all("The alarm's asleep." if how == "jammer" else "Alarm disarmed. The code was 1234.", "CartoonGreen")


func _whisper(who: Player, text: String) -> void:
	var gear := GearWorld.of(get_tree())
	if gear != null:
		gear._alert(who, text)


## Ktoś otworzył drzwi: alarm zaczyna odliczać.
func server_arm() -> void:
	if left == 0.0:
		_share("_rpc_alarm", [ARM_TIME])


@rpc("authority", "call_local", "reliable")
func _rpc_look(_roll: int) -> void:
	used = true
	GearFx.sound(get_tree(), "res://assets/audio/items/szust.wav", global_position, -8.0)
	if _visual != null:
		var tw := create_tween()
		tw.tween_property(_visual, "position:y", 0.18, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_visual, "rotation:z", 0.35, 0.18)
		tw.tween_interval(0.35)
		tw.tween_property(_visual, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_visual, "rotation:z", 0.0, 0.2)


@rpc("authority", "call_local", "reliable")
func _rpc_used() -> void:
	used = true
	GearFx.sound(get_tree(), "res://assets/audio/wlamanie/nozyce.wav", global_position, -4.0)
	GearFx.word(get_tree(), "SNIP!", global_position + Vector3.UP * 0.4)


@rpc("authority", "call_local", "reliable")
func _rpc_alarm(value: float) -> void:
	var before: float = left
	left = value
	if value == -2.0:
		_howl = HOWL_TIME
		GearFx.sound(get_tree(), "res://assets/audio/domy/alarm.wav", global_position, 6.0, 1.0, 90.0)
	elif value > 0.0 and before == 0.0:
		get_tree().call_group("hud", "show_alert", "THE ALARM'S COUNTING DOWN! Find the panel by the door.", "CartoonRed")


func _process(delta: float) -> void:
	if kind != "alarm":
		return
	if left > 0.0:
		left = maxf(0.01, left - delta)
		_beep -= delta
		if _beep <= 0.0:
			_beep = 0.25 if left < 8.0 else 0.8
			GearFx.sound(get_tree(), "res://assets/audio/ui/komp_bip.wav", global_position, 2.0, 1.4)
		_light.light_energy = 1.2 if _beep > 0.4 or (left < 8.0 and _beep > 0.12) else 0.0
		if left <= 0.02 and multiplayer.is_server():
			_share("_rpc_alarm", [-2.0])
			session.alert_all("THE ALARM'S GOING OFF! Security's already calling the police.", "CartoonRed")
			HeistSession.noise(global_position, 2.5, "ALARM")
			session.police.server_call()
	elif left == -2.0 and _howl > 0.0:
		_howl -= delta
		_light.light_energy = 2.5 if fmod(_howl, 0.5) > 0.25 else 0.0
		if _howl <= 0.0:
			_light.light_energy = 0.0
	else:
		_light.light_energy = 0.0


func _share(method: String, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv("rpc", [method] + args)
