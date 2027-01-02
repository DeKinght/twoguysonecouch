class_name HeistWork
extends Node
## Robota rękami podczas włamania (własna postać): wytrych, sejf na słuch, kod alarmu (zapadki na refleks) oraz łom, nożyce i kajdanki
## (przytrzymaj). HUD rysuje kółko z pola progress / zone / pins; wynik idzie do hosta przez HeistSession.request.
##
## Zapadki: wskazówka krąży, E w zielonym polu zaczepia jedną zapadkę. Pudło: zgrzyt i jedna zapadka wraca.

const HOLD: Dictionary = {"pry": 1.8, "snip": 2.6, "cut": 2.6, "free": 3.0}
## rodzaj -> [ile zapadek, obrót wskazówki [s], szerokość pola]
const PINS: Dictionary = {"pick": [3, 1.7, 0.17], "safe": [5, 1.55, 0.13], "code": [4, 1.35, 0.17], "car": [3, 1.6, 0.17]}
const TITLES: Dictionary = {"pick": "Lockpick", "safe": "Safe by Ear", "code": "Alarm panel", "pry": "Crowbar", "snip": "Bolt Cutters", "cut": "Bolt Cutters", "free": "Handcuffs", "car": "Car Lockpick"}

var session: HeistSession
var seat: int = 0                     ## który gracz przy tym ekranie (0: węzeł siedzi w postaci, więc wiadomo)
var kind: String = ""
var target: Node3D
var peer: int = 0                     ## kogo uwalniamy
var progress: float = -1.0
var zone: Vector2 = Vector2.ZERO
var pins: int = 0
var need: int = 0
var shake: float = 0.0
var _from: Vector3
var _fresh: bool = false              ## to samo wciśnięcie E, które zaczęło robotę


func active() -> bool:
	return kind != ""


func start(what: String, node: Node3D, who: int = 0) -> void:
	var me := Net.me()
	if me == null or active() or me.cuffed or me.grabber.is_holding():
		if me != null and me.grabber.is_holding():
			get_tree().call_group("hud", "tell", "Put down what you're carrying first", "CartoonYellow")
		return
	kind = what
	target = node
	peer = who
	pins = 0
	progress = 0.0
	need = int(PINS[what][0]) if PINS.has(what) else 0
	_from = me.global_position
	_fresh = true
	_roll()


func _roll() -> void:
	if need == 0:
		zone = Vector2.ZERO
		return
	var w: float = float(PINS[kind][2])
	var a: float = randf_range(0.25, 0.95 - w)
	zone = Vector2(a, a + w)


func title() -> String:
	return "%s  %s" % [TITLES[kind], "●".repeat(pins) + "○".repeat(need - pins)] if need > 0 else String(TITLES[kind])


func hint() -> String:
	return "[%s] in the green   [move] cancel" % Settings.event_text("interact") if need > 0 else "hold [%s]" % Settings.event_text("interact")


func _physics_process(delta: float) -> void:
	if seat > 0:
		Couch.as_peer(seat, _work.bind(delta))
	else:
		_work(delta)


func _work(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 4.0)
	if not active():
		return
	var me := Net.me()
	if me == null or not is_instance_valid(target) or me.is_down() or me.cuffed or Settings.input_blocked() or me.global_position.distance_to(_from) > 0.6 \
			or me.grabber.is_holding():
		cancel()
		return
	if need == 0:
		if not Keys.is_action_pressed("interact"):
			cancel()
			return
		progress += delta / float(HOLD[kind])
		if progress >= 1.0:
			_done()
		return
	progress = fmod(progress + delta / float(PINS[kind][1]) * (1.0 + 0.10 * pins), 1.0)
	if _fresh:
		_fresh = Keys.is_action_pressed("interact")
		return
	if Keys.is_action_just_pressed("interact"):
		tap()


## Wciśnięte E: trafienie albo pudło.
func tap() -> void:
	if progress >= zone.x and progress <= zone.y:
		pins += 1
		GearFx.sound(get_tree(), "res://assets/audio/wlamanie/zapadka.wav", target.global_position, -6.0, 0.9 + 0.08 * pins)
		if pins >= need:
			_done()
		else:
			_roll()
	else:
		pins = maxi(0, pins - 1)
		shake = 1.0
		GearFx.sound(get_tree(), "res://assets/audio/wlamanie/pudlo.wav", target.global_position, -4.0)
		_missed()


func _missed() -> void:
	session.request("fumble", target.get_path())


## To, co własny gracz właśnie dłubie (włamanie albo auto), albo null - do HUD-u i blokady klawisza E.
static func busy(player: Player) -> HeistWork:
	if HeistSession.live != null:
		for one: HeistWork in HeistSession.live._works:
			if one.active() and (not Couch.split() or player != null and player.get_multiplayer_authority() == one.seat):
				return one
	return player.car_pick if player != null and player.car_pick != null and player.car_pick.active() else null


func cancel() -> void:
	kind = ""
	target = null
	progress = -1.0


func _done() -> void:
	var what: String = kind
	var node: Node3D = target
	var who: int = peer
	cancel()
	match what:
		"pick":
			session.request("unlock", node.get_path(), ["wytrych"])
		"pry":
			session.request("unlock", node.get_path(), ["lom"])
		"snip":
			session.request("unlock", node.get_path(), ["nozyce"])
		"safe":
			session.request("safe", node.get_path(), ["ear"])
		"cut", "code":
			session.request("spot", node.get_path(), [what])
		"free":
			session.request("free", node.get_path(), [who])
