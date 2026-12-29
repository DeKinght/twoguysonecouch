class_name GearHands
extends Node
## Dwie kieszenie na sprzęt jednego gracza (klawisze 1 i 2) i rzecz wyjęta do ręki. Stan zmienia tylko host
## (server_*), a _rpc_state rozsyła go wszystkim - host potrzebuje go do siły chwytu, reszta do wyglądu.
##
## Sterowanie (u właściciela postaci): 1 / 2 wyjmuje albo chowa, LPM używa, R rzuca, PPM = drugie działanie.
## Duże rzeczy nosi się zwykłym chwytem i rozkłada klawiszem E.

const DRINK_TIME: float = 45.0
const TIRED_TIME: float = 20.0
const DRINK_FORCE: float = 1.25
const BELT_FORCE: float = 1.4
const BELT_SOLO: float = 1.15
const BELT_LENGTH: float = 2.5
const BELT_BREAK: float = 7.0
const GLOVE_STRETCH: float = 1.5
const GLOVE_TURN: float = 1.3
const GLOVE_KNOCK: float = 0.5
const GLOVE_SMALL: float = 3.0       ## lżejsze [kg] w grubych rękawicach łapie się wolniej...
const GLOVE_DELAY: float = 0.35      ## ...o tyle [s]
const AIM: float = 3.2
const HOP_GAP: float = 0.75

var player: Player
var slots: Array = [{}, {}]
var active: int = -1
var body: Array = []                  ## założone rzeczy z darkwebu (nie zajmują kieszeni)
var _worn: Dictionary = {}            ## id -> model na postaci
var buddy: int = 0                    ## z kim spięty pasem (peer), 0 = z nikim
var couch: GearItem = null            ## przebranie, w którym siedzi
var _hidden: bool = false             ## schowany w przebraniu (`couch` może już nie istnieć: u gości znika od razu po zniszczeniu)
## Postęp trzymanej czynności 0..1 (celownik), -1 = nic.
var progress: float = -1.0
var _drink_until: float = -100.0
var _hat_until: float = -100.0
var _view: Node3D
var _view_id: String = ""
var _kick: float = 0.0
var _hold: float = 0.0
var _hold_key: String = ""
var _aimed: Dictionary = {}
var _hat: Node3D
var _strap: MeshInstance3D
var _music: Array = [null, null]
var _burps: int = 0
var _burp_in: float = 0.0
var _cranking: GearProp = null
var _crank_way: float = 0.0
var _reel: float = 0.0
var _blowing: bool = false
var _hop_cd: float = 0.0
var _was_down: bool = false
var _spent: bool = false              ## czynność wykonana, czeka na puszczenie klawisza
var _loose_t: float = 0.0
var cam: HelmetCam


func world() -> GearWorld:
	return GearWorld.of(get_tree())


func _peer() -> int:
	return player.get_multiplayer_authority()


func active_id() -> String:
	return String(slots[active].get("id", "")) if active >= 0 else ""


## Rzecz wyjęta do ręki - chwytanie mebli jest wtedy wyłączone.
func in_hand() -> bool:
	return active >= 0 or couch != null


## Ma przy sobie: w ręku, w kieszeni albo na sobie.
func has(id: String) -> bool:
	return id in body or slots.any(func(d: Dictionary) -> bool: return String(d.get("id", "")) == id)


## Host: zabiera jedną sztukę.
func server_remove_id(id: String) -> bool:
	for i in 2:
		if String(slots[i].get("id", "")) == id:
			server_clear(i)
			return true
	return false


## Host: zakłada to, co ma w ręku, i zwalnia kieszeń.
func server_dress() -> void:
	var id: String = active_id()
	if id == "" or id in body:
		return
	body = body + [id]
	slots[active] = {}
	active = -1
	_share()


## Host: zdejmuje wszystko (koniec nocy); zwraca id.
func server_undress() -> Array:
	var out: Array = body
	body = []
	if not out.is_empty():
		_share()
	return out


func wears(id: String) -> bool:
	if id in body:
		return true
	for d: Dictionary in slots:
		if String(d.get("id", "")) == id and bool(d.get("on", false)):
			return true
	return false


# --- Co daje sprzęt ----------------------------------------------------------------------------------------

func drunk() -> bool:
	return GearState.now() < _drink_until


func winded() -> bool:
	return not drunk() and GearState.now() < _drink_until + TIRED_TIME


func buff_left() -> float:
	return maxf(_drink_until - GearState.now(), 0.0)


func hatless() -> bool:
	return GearState.now() < _hat_until or couch != null


func force_mult() -> float:
	var k: float = DRINK_FORCE if drunk() else 1.0
	if buddy != 0:
		return k * BELT_FORCE
	return k * (BELT_SOLO if wears("pasy") else 1.0)


func stretch_mult() -> float:
	return GLOVE_STRETCH if wears("rekawice") else 1.0


func turn_mult() -> float:
	return GLOVE_TURN if wears("rekawice") else 1.0


func knock_mult() -> float:
	return GLOVE_KNOCK if wears("rekawice") and player.grabber.is_holding() else 1.0


func drink() -> void:
	_drink_until = GearState.now() + DRINK_TIME
	_burps = 3
	_burp_in = DRINK_TIME + 1.5
	if player.is_local:
		player.stamina = 1.0
		player.exhausted = false


# --- Host: kieszenie ------------------------------------------------------------------------------------------

func server_put(data: Dictionary, slot: int = -1) -> bool:
	var d: Dictionary = {"id": data["id"], "uses": int(data.get("uses", 0))}
	for key: String in ["tape", "play"]:
		if data.has(key):
			d[key] = data[key]
	if slot < 0 or slot > 1 or not slots[slot].is_empty():
		slot = 0 if slots[0].is_empty() else 1
	if not slots[slot].is_empty():
		return false
	slots[slot] = d
	_share()
	return true


func server_clear(slot: int) -> void:
	_server_off(slot)
	slots[slot] = {}
	if active == slot:
		active = -1
	_share()


func server_hand(slot: int) -> void:
	if slot < 0 or slot > 1 or slots[slot].is_empty():
		return
	if active == slot:
		active = -1
	else:
		_server_off(slot)
		active = slot
	_share()


## Zdejmuje rzecz założoną na siebie.
func _server_off(slot: int) -> void:
	if not bool(slots[slot].get("on", false)):
		return
	slots[slot]["on"] = false
	match String(slots[slot]["id"]):
		"pasy":
			if buddy != 0:
				world().server_unbelt(_peer())
		"kanapa":
			world().server_uncouch(player)


func server_wear(on: bool) -> void:
	if active < 0:
		return
	slots[active]["on"] = on
	active = -1
	_share()


func server_spend() -> void:
	if active < 0:
		return
	var left: int = int(slots[active].get("uses", 0)) - 1
	if int(GearCatalog.info(active_id()).get("uses", 0)) == 0:
		return
	if left <= 0:
		slots[active] = {}
		active = -1
	else:
		slots[active]["uses"] = left
	_share()


func server_take_active() -> Dictionary:
	if active < 0:
		return {}
	var d: Dictionary = slots[active]
	d.erase("on")
	slots[active] = {}
	active = -1
	_share()
	return d


func server_toggle_play() -> void:
	slots[active]["play"] = not bool(slots[active].get("play", false))
	_share()


func server_next_tape() -> void:
	slots[active]["tape"] = (int(slots[active].get("tape", 0)) + 1) % GearCatalog.TAPES.size()
	slots[active]["play"] = true
	_share()


func _share() -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_refresh()
	else:
		_rpc_state.rpc(slots, active, body)


@rpc("any_peer", "call_local", "reliable")
func _rpc_state(new_slots: Array, new_active: int, new_body: Array = []) -> void:
	if not multiplayer.get_remote_sender_id() in [0, 1] and multiplayer.get_unique_id() != 1:
		return
	if multiplayer.get_unique_id() != 1:
		slots = new_slots.duplicate(true)
		active = new_active
		body = new_body.duplicate()
	_refresh()


func _refresh() -> void:
	_hold = 0.0
	progress = -1.0
	_spent = true
	if _view_id != active_id():
		_view_id = active_id()
		if _view != null:
			_view.queue_free()
			_view = null
		if _view_id != "":
			_view = GearCatalog.scene(_hand_model(_view_id)).instantiate()
			add_child(_view)
			_view.top_level = true
			for mi: MeshInstance3D in _view.find_children("*", "MeshInstance3D", true, false):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_refresh_worn()
	var helmet: bool = wears("kask")
	if helmet and _hat == null:
		_hat = GearCatalog.scene("kask_z_kamerka").instantiate()
		add_child(_hat)
		_hat.top_level = true
		if player.is_local:
			for mi: MeshInstance3D in _hat.find_children("*", "MeshInstance3D", true, false):
				mi.layers = Player.OWN_BODY_LAYER
		LampGate.split(_hat, LampGate.LAYER)
	elif not helmet and _hat != null:
		_hat.queue_free()
		_hat = null
	_show_helmet()
	if player.is_local:
		if helmet and cam == null:
			cam = HelmetCam.new()
			cam.player = player
			add_child(cam)
		elif not helmet and cam != null:
			cam.queue_free()
			cam = null


func _refresh_worn() -> void:
	for id: String in _worn.keys():
		if not id in body:
			(_worn[id] as Node3D).queue_free()
			_worn.erase(id)
	for id: String in body:
		if _worn.has(id) and id == "headlamp" and bool((_worn[id] as Node3D).get_meta("mask")) != ("balaclava" in body):
			(_worn[id] as Node3D).queue_free()      # taśma czołówki ma inną długość na kasku, inną na kominiarce
			_worn.erase(id)
		if _worn.has(id) or id == "gloves":      # rękawiczki to kolor dłoni (CharacterModel.set_gloves)
			continue
		var n: Node3D = GearCatalog.scene({"headlamp": "czolowka_na_maske" if "balaclava" in body else "czolowka_na_kask", "balaclava": "kominiarka_na_glowe", "loot_bag": "torba_na_plecy"}[id]).instantiate()
		n.set_meta("mask", "balaclava" in body)
		add_child(n)
		n.top_level = true
		if player.is_local:
			for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				mi.layers = Player.OWN_BODY_LAYER
		LampGate.split(n, LampGate.LAYER)
		_worn[id] = n


func _place_worn() -> void:
	var m: CharacterModel = player.get_model()
	for id: String in _worn:
		var n: Node3D = _worn[id]
		n.visible = player.visible and m != null and player.vehicle == null and couch == null
		if not n.visible:
			continue
		match id:
			"loot_bag":
				n.global_transform = m.chest_frame().orthonormalized()
			_:
				n.global_transform = m.head_frame().orthonormalized()


static func _hand_model(id: String) -> String:
	return {"golf": "minigolf_kij"}.get(id, GearCatalog.info(id)["model"])


func _show_helmet() -> void:
	if player.get_model() == null:
		return
	player.get_model().set_gloves("gloves" in body)
	if _worn.has("balaclava"):
		player.get_model().set_masked(_worn["balaclava"])
	else:
		player.get_model().set_helmet(_hat == null and not hatless())


func lose_hat(dir: Vector3) -> void:
	_hat_until = GearState.now() + GearWorld.HAT_TIME
	_show_helmet()
	GearFx.sound(get_tree(), "bonk", player.global_position + Vector3.UP * 1.4, 2.0)
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.14
	cs.shape = ball
	body.add_child(cs)
	var hat: Node3D = GearCatalog.scene("kask_z_kamerka").instantiate() if _hat != null else player.get_model().helmet_copy()
	if _hat != null:
		_hat.visible = false
		hat.scale = Vector3.ONE * 1.42
		hat.position.y = -0.14
	if hat != null:
		body.add_child(hat)
	get_tree().current_scene.add_child(body)
	body.global_position = player.global_position + Vector3.UP * 1.5
	body.linear_velocity = dir.limit_length(1.0) * 2.2 + Vector3.UP * 3.6
	body.angular_velocity = Vector3(randf_range(-8, 8), 4, randf_range(-8, 8))
	var ref: WeakRef = weakref(body)       # wyjście z gry zabiera czapkę wcześniej
	get_tree().create_timer(GearWorld.HAT_TIME).timeout.connect(func() -> void:
		if ref.get_ref() != null:
			(ref.get_ref() as Node).queue_free()
		if is_inside_tree():
			if _hat != null:
				_hat.visible = true
			_show_helmet())


# --- Wygląd (u wszystkich) ----------------------------------------------------------------------------------------

func kick() -> void:
	_kick = 1.0


## Skąd leci lina, piłeczka i konfetti.
func muzzle() -> Vector3:
	var b: Basis = player.camera.global_basis
	return player.camera.global_position - b.z * 0.55 + b.x * 0.22 - b.y * 0.2


func _process(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	if _view != null:
		if _view_id == "megafon":
			_kick = maxf(_kick, Voice.level_of(_peer()) * 0.4)      # drży od głosu
		_place_view()
	if not _worn.is_empty():
		_place_worn()
	if _hat != null and player.get_model() != null:
		_hat.global_transform = player.get_model().head_frame().orthonormalized() * Transform3D(Basis.from_scale(Vector3.ONE * 1.42), Vector3(0, -0.125, 0))
		_hat.visible = player.visible and not hatless()
	_show_strap()
	for i in 2:
		var d: Dictionary = slots[i]
		_music[i] = GearItem.tape_player(player, _music[i], d if String(d.get("id", "")) == "magnetofon" else {})


func _place_view() -> void:
	var box: AABB = GearCatalog.bounds(_hand_model(_view_id))
	var turn := Basis(Vector3.UP, PI)
	if player.is_local:
		_view.visible = player.vehicle == null and not player.is_down()
		var c: Transform3D = player.camera.global_transform
		var k: float = minf(0.32 / maxf(box.size.x, maxf(box.size.y, box.size.z)), 1.0)
		var at := Vector3(0.30, -0.26, -0.62)
		var tilt := Basis(Vector3.RIGHT, _kick * 0.35)
		if _view_id == "golf":
			k = 1.0
			at = Vector3(0.34, -0.16, -0.55)
			tilt = Basis(Vector3.RIGHT, 0.95 - 0.9 * maxf(progress, 0.0) + 0.7 * _kick) * Basis(Vector3.BACK, -0.3)
		if progress > 0.0 and _view_id != "golf":
			at += Vector3(-0.12, 0.05 * sin(progress * 40.0), 0.0)
		var center: Vector3 = box.get_center()
		if _view_id == "golf":
			center = Vector3(0, box.size.y * 0.92, 0)
		_view.global_transform = c * Transform3D(tilt * turn * Basis.from_scale(Vector3.ONE * k), at) * Transform3D(Basis(), -center)
		return
	var m: CharacterModel = player.get_model()
	_view.visible = player.visible and m != null
	if m == null:
		return
	var hand: Transform3D = m.global_transform * m.bone_transform(m.bone_name("Hand.R"))
	var face: Basis = player.global_basis.orthonormalized() * turn
	_view.global_transform = Transform3D(face, hand.origin - face * (box.get_center() * Vector3(1, 1, 0.6)))


func _show_strap() -> void:
	var b: Player = Net.get_player(buddy)
	var mine: bool = b != null and _peer() < buddy  # jeden pas na parę
	if not mine:
		if _strap != null:
			_strap.queue_free()
			_strap = null
		return
	if _strap == null:
		_strap = GearFx.strap(Color("e07a1f"), 0.06)
		add_child(_strap)
	GearFx.stretch(_strap, player.global_position + Vector3.UP * 0.75, b.global_position + Vector3.UP * 0.75)


# --- Kanapa -----------------------------------------------------------------------------------------------------------

func become_couch(it: GearItem) -> void:
	couch = it
	_hidden = true
	player.grabber.release()
	player.collision.disabled = true
	player.visible = false
	_show_helmet()


func leave_couch() -> void:
	if not _hidden:
		return
	if is_instance_valid(couch) and player.is_local:
		player.global_position = couch.global_position + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
	couch = null
	_hidden = false
	player.collision.disabled = false
	player.visible = true
	_show_helmet()


## Właściciel postaci: wypada z przebrania (przewrócony, odklejony, wsadzony do auta), zanim host schowa kanapę.
func shed_couch() -> void:
	if not _hidden:
		return
	if is_instance_valid(couch):
		player.add_collision_exception_with(couch)
	_ask_off()       # u hosta działa od razu, u gościa kanapa znika chwilę po nim
	leave_couch()


## Kanapa, w której siedział, została zniszczona.
func couch_lost() -> bool:
	return _hidden and (not is_instance_valid(couch) or couch._destroyed)


## Właściciel postaci: siedzi w kanapie, więc jest tam, gdzie ona (woła Player).
func couch_process(delta: float) -> void:
	if couch_lost():
		couch = null
		_hidden = false
		player.collision.disabled = false
		player.visible = true
		_show_helmet()
		if not multiplayer.is_server():
			_ask_off()
		else:
			_drop_disguise()
		return
	player.velocity = Vector3.ZERO
	player.global_position = couch.global_position - Vector3.UP * (couch.size.y * 0.5 - 0.25)
	_hop_cd -= delta
	if Settings.input_blocked() or _hop_cd > 0.0:
		return
	var move: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if Input.is_action_just_pressed("jump") or move != Vector2.ZERO:
		_hop_cd = HOP_GAP
		world().request("hop", [player.global_basis * Vector3(move.x, 0.0, move.y)])


func _ask_off() -> void:
	for i in 2:
		if String(slots[i].get("id", "")) == "kanapa":
			world().request("hand", [i])


func _drop_disguise() -> void:
	for i in 2:
		if String(slots[i].get("id", "")) == "kanapa" and bool(slots[i].get("on", false)):
			slots[i]["on"] = false
			_share()


# --- Pas -----------------------------------------------------------------------------------------------------------------

## Właściciel postaci, przed ruchem: napięty pas ciągnie w stronę kumpla.
func tether(delta: float) -> void:
	if buddy == 0:
		return
	var b: Player = Net.get_player(buddy)
	if b == null:
		return
	var to: Vector3 = b.global_position - player.global_position
	var d: float = to.length()
	if d <= BELT_LENGTH or d > BELT_BREAK:
		return
	var dir: Vector3 = to / d
	var away: float = -player.velocity.dot(dir)
	if away > 0.0:
		player.velocity += dir * away
	player.velocity += dir * minf((d - BELT_LENGTH) * 9.0, 5.0) * minf(delta * 12.0, 1.0)


func _belt_host() -> void:
	if buddy == 0 or not multiplayer.is_server():
		return
	var b: Player = Net.get_player(buddy)
	if b == null or player.global_position.distance_to(b.global_position) > BELT_BREAK or player.vehicle != null:
		if wears("pasy") or b == null:
			world().server_unbelt(_peer())


func _belt_fall() -> void:
	var down: bool = player.is_down()
	if down and not _was_down and buddy != 0 and multiplayer.is_server():
		var b: Player = Net.get_player(buddy)
		if b != null and not b.is_down():
			var pull: Vector3 = player.global_position - b.global_position
			if pull.length() > BELT_LENGTH * 0.6 or pull.y < -0.4:
				b.request_knockdown(pull.normalized() * 2.4 + Vector3.UP * 0.4, b.down_duration)
			else:
				b.request_stumble(pull)
	_was_down = down


# --- Sterowanie --------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_belt_host()
	_belt_fall()
	if multiplayer.is_server() and _burps > 0 and not drunk():
		_burp_in = minf(_burp_in, 1.5) - delta
		if _burp_in <= 0.0:
			_burps -= 1
			_burp_in = TIRED_TIME / 3.0 - 0.5
			world().server_burp(player)
	if not player.is_local:
		return
	progress = -1.0
	_aimed = {}
	var idle: bool = Settings.input_blocked() or player.is_down() or player.vehicle != null or player.minigame != null or world() == null
	if idle:
		_stop_held()
		return
	for i in 2:
		if Input.is_action_just_pressed("pocket_%d" % (i + 1)):
			_key(i)
	if couch != null or (player.builder != null and player.builder.active()):   # LPM stawia mebel (Builder)
		_stop_held()
		return
	if Input.is_action_just_pressed("drop_gear") and _drop():
		return
	if active >= 0:
		_aimed = _aim()
		_tool(delta)
		_stop_big()
		return
	_stop_reel()
	_big(delta)
	_crank()


## Wyrzuca pod nogi to, co jest w ręku, a z pustymi rękami - ostatnią zajętą kieszeń.
func _drop() -> bool:
	var slot: int = active
	if slot < 0:
		slot = 1 if not slots[1].is_empty() else 0
	if slots[slot].is_empty():
		return false
	if active_id() == "hak" and world().is_hooked(_peer()):
		world().request("unhook")
	if slot != active:
		world().request("hand", [slot])
	var dir: Vector3 = -player.global_basis.z
	world().request("toss", [player.camera.global_position + dir * 0.5 + Vector3.DOWN * 0.35, dir * 1.4 + player.velocity * 0.5])
	return true


func _stop_held() -> void:
	_hold = 0.0
	_stop_big()
	_stop_reel()
	_set_crank(null, 0.0)


func _stop_big() -> void:
	if _blowing:
		_blowing = false
		world().request("blow", [false])


func _stop_reel() -> void:
	if _reel != 0.0:
		_reel = 0.0
		if world() != null:
			world().request("reel", [0.0])


func _key(i: int) -> void:
	if slots[i].is_empty():
		var it := _looked_gear()
		if it != null:
			take(it, i)
		return
	if player.grabber.is_holding():
		get_tree().call_group("hud", "show_alert", "Your hands are full", "CartoonYellow")
		return
	world().request("hand", [i])


func _looked_gear() -> GearItem:
	var it: Node = player.interactor.looked_at if player.interactor != null else null
	return it as GearItem if is_instance_valid(it) and it is GearItem else null


func take(it: GearItem, slot: int = -1) -> void:
	world().request("take", [it.get_path(), slot])


## Na co celuje rzecz w ręku.
func _aim() -> Dictionary:
	var c: Camera3D = player.camera
	var from: Vector3 = c.global_position
	var dir: Vector3 = -c.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * AIM, 1 | 4 | Player.PLAYERS_LAYER | Pedestrian.LAYER | Pedestrian.CLIENT_LAYER)
	q.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	var out: Dictionary = {"item": null, "ped": null, "player": null, "van": null, "ground": false, "pos": from + dir * AIM, "from": from, "dir": dir}
	if hit.is_empty():
		# Patrząc przed siebie i tak można coś postawić: podłoga pod końcem wzroku.
		q = PhysicsRayQueryParameters3D.create(from + dir * 1.8, from + dir * 1.8 + Vector3.DOWN * 2.4, 1)
		hit = player.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return out
	out["pos"] = hit["position"]
	var body: Object = hit["collider"]
	if body is Grabbable:
		out["item"] = body
	elif body is Pedestrian:
		out["ped"] = body
	elif body is Player:
		out["player"] = body
	else:
		var n: Node = body as Node
		while n != null and not n is Van:
			n = n.get_parent()
		out["van"] = n
		out["ground"] = n == null and (hit["normal"] as Vector3).y > 0.85 and not body is RigidBody3D
	return out


## Czemu tej rzeczy nie da się teraz użyć ("" = da się). To samo pokazuje podpowiedź.
func blocker() -> String:
	var it: Grabbable = _aimed.get("item") as Grabbable if is_instance_valid(_aimed.get("item")) else null
	var ground: bool = bool(_aimed.get("ground", false))
	match active_id():
		"folia":
			return "look at something to wrap" if it == null else ("already wrapped" if it.gear != null and it.gear.foil > 0 else "")
		"tasma":
			return "look at something standing next to another thing" if it == null else ("already taped" if it.gear != null and (it.gear.partner != null or it.gear.shut) else "")
		"klej":
			if it == null or not it.has_value():
				return "look at something damaged"
			if it.gear != null and it.gear.was_glued:
				return "that's been glued once already"
			return "there's nothing wrong with that one" if it._max_value - it.value < 2.0 else ""
		"rakieta":
			return "look at the thing that's going to fly" if it == null else ""
		"smar", "materac":
			return "" if ground else "look at the floor"
		"paczki":
			return "" if _aimed.get("ped") != null and (_aimed["ped"] as Pedestrian).is_client() else "take them to the client"
		"poduszka":
			return "" if ground or it != null or _aimed.get("van") != null else "look at the floor, furniture or the van"
		"aparat":
			return "" if it != null else "look at something from the job"
		"megafon":
			return Voice.megaphone_hint()          # działa sam, gdy się mówi, więc nie ma czego klikać
	return ""


func _tool(delta: float) -> void:
	var id: String = active_id()
	var info: Dictionary = GearCatalog.info(id)
	if Input.is_action_just_pressed("throw"):
		if id == "hak" and world().is_hooked(_peer()):
			world().request("unhook")
		else:
			var dir: Vector3 = _aimed["dir"]
			var gentle: bool = Input.is_action_pressed("crouch")
			world().request("toss", [_aimed["from"] + dir * 0.55 + Vector3.DOWN * 0.15, dir * (1.0 if gentle else 5.5) + Vector3.UP * (0.0 if gentle else 1.6) + player.velocity * 0.6])
		return
	if Input.is_action_just_pressed("rotate") and (info.has("alt")):
		world().request("alt", [_packed(1.0)])
		return
	if id == "hak" and world().is_hooked(_peer()):
		var way: float = 1.0 if Input.is_action_pressed("grab") and not _spent else (-1.0 if Input.is_action_pressed("rotate") else 0.0)
		if not Input.is_action_pressed("grab"):
			_spent = false
		if way != _reel:
			_reel = way
			world().request("reel", [way])
		return
	if _spent:  # po wyjęciu i po użyciu trzeba puścić klawisz
		if not Input.is_action_pressed("grab"):
			_spent = false
		return
	var need: float = float(info.get("hold", 0.0))
	if id == "golf":
		if Input.is_action_pressed("grab"):
			_hold = minf(_hold + delta, need)
			progress = _hold / need
		elif _hold > 0.0:
			world().request("use", [_packed(_hold / need)])
			_hold = 0.0
		return
	if not Input.is_action_pressed("grab"):
		_hold = 0.0
		return
	if blocker() != "":
		_hold = 0.0
		if Input.is_action_just_pressed("grab"):
			get_tree().call_group("hud", "show_alert", _upper(blocker()), "CartoonYellow")
		return
	var target: Object = _aimed.get("item")
	var key: String = "%s/%d" % [id, target.get_instance_id() if target != null and need > 0.0 else 0]
	if key != _hold_key:
		_hold_key = key
		_hold = 0.0
	if need > 0.0:
		var before: float = _hold
		var helped: bool = id == "folia" and target != null and (target as Grabbable).holder_count > 0
		_hold += delta * (2.0 if helped else 1.0)  # kumpel trzyma, ty owijasz
		progress = clampf(_hold / need, 0.0, 1.0)
		if id == "folia" and floorf(before) != floorf(_hold) or before == 0.0 and id == "folia":
			player.request_gear_sound("folia_owijanie")
		if _hold < need:
			return
	_hold = 0.0
	_spent = true
	progress = -1.0
	world().request("use", [_packed(1.0)])


static func _upper(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


func _packed(power: float) -> Dictionary:
	var it: Grabbable = _aimed.get("item") as Grabbable if is_instance_valid(_aimed.get("item")) else null
	var van: Van = _aimed.get("van") as Van
	var who: Player = _aimed.get("player") as Player
	return {"item": it.get_path() if it != null else NodePath(), "van": van.get_path() if van != null else NodePath(),
			"ped": _aimed.get("ped") != null and (_aimed["ped"] as Pedestrian).is_client(), "player": who.get_multiplayer_authority() if who != null else 0,
			"ground": _aimed["ground"], "pos": _aimed["pos"], "from": _aimed["from"], "dir": _aimed["dir"], "power": power}


## Duża rzecz w rękach: E rozkłada (z paskiem postępu), podkłada pod mebel albo dmucha.
func _big(delta: float) -> void:
	var it: GearItem = player.grabber.held as GearItem if is_instance_valid(player.grabber.held) else null
	if it == null or not GearCatalog.is_big(it.id()):
		_stop_big()
		_loose_t = 0.0
		return
	var down: bool = Input.is_action_pressed("interact")
	if it.id() == "dmuchawa":
		if down != _blowing:
			_blowing = down
			world().request("blow", [down])
		return
	if not down:
		_loose_t = 0.0
		_spent = false
		return
	if _spent:
		return
	var spot: Dictionary = deploy_spot(it)
	if spot["why"] != "":
		_loose_t = 0.0
		if Input.is_action_just_pressed("interact"):
			get_tree().call_group("hud", "show_alert", _upper(spot["why"]), "CartoonYellow")
		return
	_loose_t += delta
	var need: float = float(GearCatalog.info(it.id()).get("time", 0.25))
	progress = clampf(_loose_t / need, 0.0, 1.0)
	if _loose_t < need:
		return
	_loose_t = 0.0
	_spent = true
	var target: Grabbable = spot["target"]
	world().request("deploy", [it.get_path(), spot["at"], target == null, target.get_path() if target != null else NodePath()])


## Gdzie stanie duża rzecz (albo pod co się ją podłoży): {at, target, why}.
func deploy_spot(it: GearItem) -> Dictionary:
	var c: Camera3D = player.camera
	var from: Vector3 = c.global_position
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if it.id() in ["wozek", "deska"]:
		var q := PhysicsRayQueryParameters3D.create(from, from - c.global_basis.z * 3.4, 1 | 4)
		q.exclude = [player.get_rid(), it.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		var target: Grabbable = hit.get("collider") as Grabbable
		var why: String = "look at the furniture it should go under" if target == null else world().wheels_blocker(it.id(), target)
		return {"at": hit.get("position", from), "target": target, "why": why}
	var ahead: float = {"rampa": 1.6, "trampolina": 1.5, "winda": 1.25}.get(it.id(), 1.4)
	var fwd: Vector3 = -player.global_basis.z
	var top: Vector3 = player.global_position + fwd * ahead + Vector3.UP * 0.9
	var down := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 2.2, 1)
	var floor_hit: Dictionary = space.intersect_ray(down)
	if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < 0.9:
		return {"at": top, "target": null, "why": "there's no level spot here"}
	return {"at": floor_hit["position"], "target": null, "why": ""}


## Winda okienna: trzymane E kręci w górę, PPM w dół.
func _crank() -> void:
	var p := player.interactor.looked_at as GearProp if player.interactor != null and is_instance_valid(player.interactor.looked_at) else null
	if p == null or p.kind != "winda":
		p = _cranking if is_instance_valid(_cranking) and _crank_way != 0.0 and _cranking.global_position.distance_to(player.global_position) < 5.0 else null
	if p == null:
		_set_crank(null, 0.0)
		return
	var way: float = 1.0 if Input.is_action_pressed("interact") else (-1.0 if Input.is_action_pressed("rotate") else 0.0)
	if way < 0.0 and p.height <= GearProp.HOIST_LOW + 0.001 and not Input.is_action_just_pressed("rotate"):
		way = 0.0  # zwijanie windy to osobne wciśnięcie
	_set_crank(p, way)


func _set_crank(p: GearProp, way: float) -> void:
	if p == _cranking and way == _crank_way:
		return
	if is_instance_valid(_cranking) and _crank_way != 0.0 and world() != null:
		world().request("crank", [String(_cranking.name), 0.0])
	_cranking = p
	_crank_way = way
	if p != null and way != 0.0:
		world().request("crank", [String(p.name), way])


# --- Podpowiedź do HUD-u ------------------------------------------------------------------------------------------------------------

## [klawisz, tytuł, reszta] albo pusta, gdy nic nie ma w ręku.
func prompt() -> Array:
	if couch != null:
		return ["", "You are a couch", "[%s] hop   [%s] get out" % [Settings.event_text("jump"), _slot_key("kanapa")]]
	if active < 0:
		return []
	var id: String = active_id()
	var info: Dictionary = GearCatalog.info(id)
	if id == "hak" and world().is_hooked(_peer()):
		return [Settings.event_text("grab"), "Hold: pull it in", "[%s] let out   [%s] unhook" % [Settings.event_text("rotate"), Settings.event_text("throw")]]
	var why: String = blocker()
	var use: String = GearCatalog.use_text(id)
	if id == "magnetofon":
		use = "%s  %s" % ["stop" if bool(slots[active].get("play", false)) else "play", GearCatalog.TAPES[int(slots[active].get("tape", 0))]]
	var extra: String = why if why != "" else ("hold: " if float(info.get("hold", 0.0)) > 0.0 else "") + use
	if info.has("alt"):
		extra += "   [%s] %s" % [Settings.event_text("rotate"), info["alt"]]
	extra += "   [%s] throw   [%s] drop" % [Settings.event_text("throw"), Settings.event_text("drop_gear")]
	return [Settings.event_text("grab"), info["name"], extra]


func _slot_key(id: String) -> String:
	for i in 2:
		if String(slots[i].get("id", "")) == id:
			return Settings.event_text("pocket_%d" % (i + 1))
	return "?"
