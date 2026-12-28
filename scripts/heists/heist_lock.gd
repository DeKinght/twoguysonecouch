class_name HeistLock
extends Node3D
## Zamek w drzwiach na dwór (dziecko Door, pole door.lock). Klucz: od razu i cicho. Wytrych: trzy zapadki na refleks.
## Łom: dwie sekundy i huk na pół osiedla.

var session: HeistSession
var door: Door
var locked: bool = true
## Kłódka na łańcuchu zamiast zamka: klucz i wytrych nic nie dadzą, za to nożyce przegryzą ją po cichu.
var padlock: bool = false


func interact_text() -> String:
	if padlock:
		var who := Net.get_player(multiplayer.get_unique_id())
		if who != null and who.gear.has("bolt_cutter"):
			return "Cut the padlock (hold)"
		return "Pry it open with the crowbar (hold, loud!)" if who != null and who.gear.has("crowbar") else "Padlock on a chain"
	if session.has_key:
		return "Open with the key"
	var me := Net.get_player(multiplayer.get_unique_id())
	if me == null:
		return "Locked"
	if me.gear.active_id() == "crowbar" or (me.gear.has("crowbar") and not me.gear.has("lockpick")):
		return "Pry it open with the crowbar (hold, loud!)"
	if me.gear.has("lockpick"):
		return "Pick the lock"
	return "Locked"


func interact() -> void:
	var me := Net.get_player(multiplayer.get_unique_id())
	if me == null:
		return
	if padlock:
		if me.gear.has("bolt_cutter"):
			session.work.start("snip", self)
		elif me.gear.has("crowbar"):
			session.work.start("pry", self)
		else:
			get_tree().call_group("hud", "show_alert", "A padlock. Bolt cutters or a crowbar, or better yet, another door.", "CartoonYellow")
		return
	if session.has_key:
		session.request("unlock", get_path(), ["klucz"])
	elif me.gear.active_id() == "crowbar" or (me.gear.has("crowbar") and not me.gear.has("lockpick")):
		session.work.start("pry", self)
	elif me.gear.has("lockpick"):
		session.work.start("pick", self)
	else:
		get_tree().call_group("hud", "show_alert", "Locked. A lockpick, a crowbar... or did somebody leave a key under the doormat?", "CartoonYellow")


func server_open(how: String) -> void:
	if not locked:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_open(how)
	else:
		_rpc_open.rpc(how)
	HeistSession.noise(global_position, {"lom": 0.55, "klucz": 0.02, "wytrych": 0.03, "nozyce": 0.10, "policja": 0.0}.get(how, 0.05), "a forced door" if how == "lom" else "zamek")
	var alarm: HeistSpot = session.spot_of("alarm")
	if alarm != null and how != "policja":
		alarm.server_arm()
	door._server_toggle()


@rpc("authority", "call_local", "reliable")
func _rpc_open(how: String) -> void:
	locked = false
	door.locked_reason = ""
	GearFx.sound(get_tree(), "res://assets/audio/wlamanie/%s.wav" % ("lom" if how == "lom" else ("nozyce" if how == "nozyce" else "zamek")), global_position, 2.0 if how == "lom" else -8.0)
	if how == "lom":
		GearFx.word(get_tree(), "CRACK!", global_position + Vector3.UP * 0.4, Color(1.0, 0.5, 0.2))
