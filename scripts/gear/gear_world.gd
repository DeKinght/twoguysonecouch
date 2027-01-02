class_name GearWorld
extends Node3D
## Cały sprzęt na poziomie: węzeł "Gear" pod korzeniem poziomu, ta sama ścieżka u wszystkich.
##
## Gracz prosi (request -> _do_<akcja> na hoście), host sprawdza, zmienia stan i ogłasza (tell -> _on_<zdarzenie>
## u wszystkich). Leżący sprzęt to GearItem ("g<numer>"), rozstawiony GearProp ("p<numer>"), stan w kieszeniach
## trzyma GearHands gracza, a stan przyczepiony do mebli - GearState.

const ICE_TIME: float = 180.0
const ICE_RANGE: float = 2.0
const DUCK_TIME: float = 15.0
const DUCK_RANGE: float = 16.0
const GLUE_MAX: int = 400
const PHOTO_COVER: float = 0.4          ## tyle szkód sfotografowanej rzeczy nie płacicie
const MEGAPHONE_RANGE: float = 15.0
const MEGAPHONE_MOOD: float = 3.0
const MEGAPHONE_GAP: float = 6.0        ## najwyżej tak często klient narzeka na gadanie przez megafon [s]
const BLOW_RANGE: float = 5.0
const BLOW_MASS: float = 12.0
const HAT_TIME: float = 20.0
const FAKE_FINE: int = 300
const FAKE_CHANCE: float = 0.25
const TAPE_GAP: float = 0.35
const REACH: float = 5.0                ## zapas na opóźnienie sieci
const MAX_SMALL: int = 12               ## tyle sztuk jednego rodzaju naraz na świecie
const MAX_BIG: int = 3
const FETCH_PART: float = 0.2          ## tyle ceny bierze kurier za odwiezienie z miasta rzeczy na stałe
const LAYERS_AIM: int = 1 | 4

## Najlepsze wyniki minigolfa (tablica w Siedzibie): [{who, strokes}]; do wyłączenia gry.
static var golf_scores: Array[Dictionary] = []

var _next: int = 1
var _hooks: Dictionary = {}             ## peer -> {item, player, point, length, reel}
var _ropes: Dictionary = {}             ## peer -> {strap, tip, item, player, point}
var _blowing: Dictionary = {}           ## peer -> GearItem
var _blow_fx: Dictionary = {}
var _balls: Array[Dictionary] = []      ## lecące piłeczki z pistoletu
var _photos: Array[Dictionary] = []
var _strokes: Dictionary = {}
var _hold_still: Dictionary = {}        ## Pedestrian -> do kiedy stoi i zbiera banknoty
var _confetti_done: bool = false
var _tape_liked: bool = false
var _tick: float = 0.0
var _alarm_cd: float = 0.0
var _mega_until: float = -100.0
var _nodding: Array[Node3D] = []
var _whoopee_vans: Dictionary = {}
var _down_before: Dictionary = {}
## Siedziba: gdzie układa się sprzęt bez swojego miejsca. Inne poziomy nie zapisują sprzętu (INF).
var home := Vector3.INF
var at_home: Callable
var _restored: bool = false
var _kit_t: float = 0.0


static func of(tree: SceneTree) -> GearWorld:
	return tree.get_first_node_in_group("gear_world") as GearWorld


func _enter_tree() -> void:
	add_to_group("gear_world")


# --- Sieć ----------------------------------------------------------------------------------------------

func request(what: String, args: Array = []) -> void:
	if multiplayer.is_server():
		_serve(multiplayer.get_unique_id(), what, args)
	else:
		_rpc_request.rpc_id(1, what, args)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request(what: String, args: Array) -> void:
	if multiplayer.is_server():
		_serve(multiplayer.get_remote_sender_id(), what, args)


func _serve(peer: int, what: String, args: Array) -> void:
	var method: String = "_do_" + what
	var who: Player = Net.get_player(peer)
	if who == null or not has_method(method):
		return
	for a: Variant in args:
		if (a is Vector3 and not (a as Vector3).is_finite()) or (a is float and not is_finite(a)):
			return
	callv(method, [who] + args)


func tell(what: String, args: Array = []) -> void:
	if not multiplayer.is_server():
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_hear(what, args)
	else:
		_hear.rpc(what, args)


@rpc("authority", "call_local", "reliable")
func _hear(what: String, args: Array) -> void:
	callv("_on_" + what, args)


func _alert(who: Player, text: String, style: String = "CartoonYellow") -> void:
	tell("alert", [who.get_multiplayer_authority() if who != null else 0, text, style])


func _on_alert(peer: int, text: String, style: String) -> void:
	if peer == 0 or Net.mine(peer):
		Couch.as_peer(peer, func() -> void: get_tree().call_group("hud", "tell", text, style))


func _on_word(text: String, at: Vector3, color: Color) -> void:
	GearFx.word(get_tree(), text, at, color)


func _on_sound(name_: String, at: Vector3, db: float) -> void:
	GearFx.sound(get_tree(), name_, at, db)


func _item(path: Variant) -> Grabbable:
	if not (path is NodePath) or (path as NodePath).is_empty():
		return null
	var it := get_node_or_null(path as NodePath) as Grabbable
	return it if it != null and not it._destroyed and not it.is_queued_for_deletion() else null


func _near(who: Player, at: Vector3, reach: float = REACH) -> bool:
	return who.global_position.distance_to(at) < reach


func _client() -> JobClient:
	var s := get_tree().get_first_node_in_group("job") as JobSession
	return s.client() if s != null else null


# --- Rzeczy na świecie --------------------------------------------------------------------------------------

func server_spawn(data: Dictionary, xf: Transform3D, vel: Vector3 = Vector3.ZERO, spin: Vector3 = Vector3.ZERO) -> GearItem:
	var id: String = data["id"]
	var same: Array[GearItem] = []
	for n: Node in get_children():
		if n is GearItem and (n as GearItem).id() == id and not (n as GearItem)._destroyed:
			same.append(n as GearItem)
	if same.size() >= (MAX_BIG if GearCatalog.is_big(id) else MAX_SMALL):
		for old: GearItem in same:
			if old.holders.is_empty() and old.rider == 0:
				server_remove(old)  # najstarsza, której nikt nie trzyma
				break
	var node_name: String = "g%d" % _next
	_next += 1
	tell("spawn", [node_name, data, xf])
	var it := get_node(node_name) as GearItem
	it.linear_velocity = vel
	it.angular_velocity = spin
	it.shoved(vel)
	for peer: int in Net.ready_peers:
		if peer != 1:
			it.net_sync.set_visibility_for(peer, true)
	return it


func _on_spawn(node_name: String, data: Dictionary, xf: Transform3D) -> void:
	var it := GearItem.new()
	it.name = node_name
	it.data = data.duplicate()
	it.rider = int(data.get("rider", 0))
	add_child(it)
	it.global_transform = xf
	it.net_position = xf.origin
	it.net_rotation = xf.basis.get_rotation_quaternion()
	if it.rider != 0:
		var p: Player = Net.get_player(it.rider)
		if p != null:
			p.gear.become_couch(it)


func server_remove(it: Grabbable) -> void:
	if it != null and is_instance_valid(it) and not it._destroyed:
		it._server_destroy(false)


## Host: rzecz na wózku albo desce właśnie znika (rozbita, zgnieciona, skradziona). Sprzęt pod nią kosztował, więc zostaje na ziemi.
func server_save_wheels(it: Grabbable) -> void:
	if it.gear == null or it.gear.wheels == "":
		return
	var kind: String = it.gear.wheels
	it.gear.wheels = ""
	server_spawn.call_deferred({"id": kind, "uses": 0}, Transform3D(Basis(Vector3.UP, it.global_rotation.y), it.global_position))


func server_prop(kind: String, data: Dictionary, xf: Transform3D) -> GearProp:
	var same: Array[GearProp] = []
	for n: Node in get_children():
		if n is GearProp and (n as GearProp).kind == kind and not n.is_queued_for_deletion():
			same.append(n as GearProp)
	if same.size() >= (MAX_SMALL if kind == "materac" else (6 if kind in ["smar", "poduszka"] else 4)):
		server_unprop(same[0], false)
	var node_name: String = "p%d" % _next
	_next += 1
	tell("prop", [node_name, kind, data, xf])
	return get_node(node_name) as GearProp


func _on_prop(node_name: String, kind: String, data: Dictionary, xf: Transform3D) -> void:
	var p := GearProp.new()
	p.name = node_name
	p.kind = kind
	p.data = data.duplicate()
	p.transform = global_transform.affine_inverse() * xf
	add_child(p)
	var noise: String = {"materac": "pompka", "smar": "smar", "poduszka": "pisk_gumy"}.get(kind, "rozkladanie")
	GearFx.sound(get_tree(), noise, xf.origin, -2.0)


func server_unprop(p: GearProp, back: bool, who: Player = null) -> void:
	if p == null or p.is_queued_for_deletion():
		return
	if back:
		var d: Dictionary = p.data.duplicate()
		d.erase("text")
		if who == null or not (p.kind == "materac" and who.gear.server_put(d)):
			var xf := Transform3D(Basis(Vector3.UP, p.global_rotation.y), p.global_position + Vector3.UP * 0.7)
			tell("unprop", [String(p.name)])
			var size: Vector3 = GearCatalog.bounds(GearCatalog.info(d["id"])["model"]).size
			if who != null and _in_wall(xf.origin, size, xf.basis):      # winda stała masztem przy murze i po złożeniu tkwiłaby w nim
				xf = _spot_by(who, size)
			server_spawn(d, xf)
			return
	tell("unprop", [String(p.name)])


func _on_unprop(node_name: String) -> void:
	var p := get_node_or_null(node_name) as GearProp
	if p != null:
		p.collision_layer = 0
		p.queue_free()


func _prop(node_name: String) -> GearProp:
	var p := get_node_or_null(node_name) as GearProp
	return p if p != null and not p.is_queued_for_deletion() else null


# --- Spis sprzętu ekipy (zapis firmy) ----------------------------------------------------------------------

## Wszystko, co ekipa ma: leży, rozstawione, podłożone pod mebel albo w kieszeniach.
func kit(keep: Callable) -> Array:
	var out: Array = []
	for n: Node in get_children():
		var d: Dictionary = {}
		if n is GearItem and not (n as GearItem)._destroyed and not n.is_queued_for_deletion() \
				and not (n as GearItem).active() and (n as GearItem).rider == 0:
			d = _bare((n as GearItem).data)
		elif n is GearProp and not n.is_queued_for_deletion() and (n as GearProp).kind != "poduszka":
			d = _bare((n as GearProp).data)
		if d.is_empty():
			continue
		if keep.call((n as Node3D).global_position):
			d["xf"] = (n as Node3D).global_transform.orthonormalized() if n is GearItem \
					else Transform3D(Basis(Vector3.UP, (n as Node3D).global_rotation.y), (n as Node3D).global_position + Vector3.UP * 0.7)
		out.append(d)
	for s: Node in get_tree().get_nodes_in_group("gear_state"):
		if (s as GearState).wheels != "":
			out.append({"id": (s as GearState).wheels, "uses": 0})
	for m: Node in get_tree().get_nodes_in_group("gear_mounts"):
		if not (m.call("mounted_gear") as Dictionary).is_empty():
			out.append(m.call("mounted_gear"))
	for peer: int in Net.players:
		var p := Net.players[peer] as Player
		if p == null or not is_instance_valid(p) or p.gear == null:
			continue
		for slot: Dictionary in p.gear.slots:
			var d: Dictionary = _bare(slot)
			if not d.is_empty():
				out.append(d)
		for id: String in p.gear.body:
			out.append({"id": id, "uses": 0})
	return out


## Sam spis: co to, ile użyć zostało, która kaseta. Pusty = to nie jest rzecz ze sklepu (piłeczka, tarcza, plama).
static func _bare(d: Dictionary) -> Dictionary:
	if not GearCatalog.ITEMS.has(d.get("id", "")) or d.get("id") == "smar" and not d.has("uses"):
		return {}
	var out: Dictionary = {"id": d["id"], "uses": int(d.get("uses", 0))}
	if d.has("tape"):
		out["tape"] = d["tape"]
	return out


## Host, start Siedziby: sprzęt z zapisu wraca na swoje miejsca, a ten z kieszeni i z miasta - obok regału.
func server_restore(list: Array) -> void:
	for d: Dictionary in list.duplicate():
		var xf: Transform3D = d["xf"] if d.get("xf") is Transform3D and _is_free(d["xf"].origin) else _home_spot(d["id"])
		server_spawn(_bare(d), xf)
	_restored = true


## Gracz wyszedł z gry: jego kieszenie i to, co miał na sobie, zostają na ziemi, a przebranie kanapy znika razem z nim.
func server_leave(who: Player) -> void:
	var left: Array = who.gear.slots.duplicate()
	left.append_array(who.gear.body.map(func(id: String) -> Dictionary: return {"id": id, "uses": 0}))
	for d: Dictionary in left:
		if not _bare(d).is_empty():
			server_spawn(_bare(d), Transform3D(Basis(), who.global_position + Vector3(randf_range(-0.3, 0.3), 0.8, randf_range(-0.3, 0.3))))
	if is_instance_valid(who.gear.couch):
		server_remove(who.gear.couch)
	server_unbelt(who.get_multiplayer_authority())
	_unhook(who.get_multiplayer_authority())


## Czy w tym miejscu nic nie stoi (w Siedzibie mogły się przestawić meble od ostatniego zapisu).
func _is_free(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.04
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Czy rzecz tej wielkości wchodziłaby tu w ścianę, sufit, mebel albo w stojącego gracza (fizyka wypchnęłaby ją poza pokój).
func _in_wall(at: Vector3, size: Vector3, turn := Basis.IDENTITY, mask: int = 1 | Player.PLAYERS_LAYER) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	q.shape = shape
	q.transform = Transform3D(turn, at)
	q.collision_mask = mask
	return get_world_3d().direct_space_state.intersect_shape(q, 8).any(func(h: Dictionary) -> bool:
		return h["collider"] is StaticBody3D or h["collider"] is Player or mask & 4 != 0)


## Stosy obok siebie [od `home`]: jeden wysoki rozsypywał się po całym magazynie.
const HOME_PILES: Array[Vector3] = [Vector3.ZERO, Vector3(1.3, 0, 0), Vector3(0, 0, -1.5), Vector3(1.3, 0, -1.5), Vector3(2.6, 0, -1.5), Vector3(1.3, 0, -3.0), Vector3(2.6, 0, 0),
		Vector3(2.6, 0, -3.0), Vector3(1.3, 0, -4.5)]


func _home_spot(id: String) -> Transform3D:
	var box: AABB = GearCatalog.bounds(GearCatalog.info(id)["model"])
	var at: Vector3 = home
	for k in HOME_PILES.size() * 12:  # cztery rogi kwadratu, potem warstwa wyżej, a gdy stos urósł - obok, aż coś nie zachodzi na to, co już tam leży
		at = home + HOME_PILES[k / 12] + Vector3(0.28 * float(k % 2 * 2 - 1), 0.62 * float(k / 4 % 3), 0.3 * float(k / 2 % 2 * 2 - 1))
		var mine := AABB(at - Vector3(box.size.x, 0.0, box.size.z) * 0.5, box.size)
		if not _in_wall(at + Vector3.UP * (box.size.y * 0.5 + 0.05), box.size) and not get_children().any(func(n: Node) -> bool:
				if not n is GearItem or (n as GearItem)._destroyed:
					return false
				var size: Vector3 = (n as GearItem).size  # nie z katalogu: piłeczki i przebrania kanapy w nim nie ma
				return mine.intersects(AABB((n as GearItem).global_position - size * 0.5, size))):
			break
	return Transform3D(Basis(), at + Vector3.UP * (box.size.y * 0.5 + 0.05))


## Koniec zlecenia: rzeczy na stałe odwozi z miasta kurier (za FETCH_PART ceny), reszta przepada. keep(p) = miejsce, z którego nic nie ginie.
func server_cleanup(keep: Callable) -> void:
	server_undress_all()
	_photos.clear()
	_confetti_done = false
	_tape_liked = false
	for peer: int in _hooks.keys():
		_unhook(peer)
	var lost: Array[Dictionary] = []
	for n: Node in get_children():
		if n is GearItem and not keep.call((n as Node3D).global_position) and (n as GearItem).rider == 0:
			lost.append(_bare((n as GearItem).data))
			server_remove(n as GearItem)
		elif n is GearProp and not keep.call((n as Node3D).global_position):
			lost.append(_bare((n as GearProp).data))
			server_unprop(n as GearProp, false)
	for s: Node in get_tree().get_nodes_in_group("gear_state"):
		if (s as GearState).wheels != "" and not keep.call((s as GearState).item.global_position):
			lost.append({"id": (s as GearState).wheels, "uses": 0})
	for m: Node in get_tree().get_nodes_in_group("gear_mounts"):
		if not (m.call("mounted_gear") as Dictionary).is_empty():
			lost.append(m.call("mounted_gear"))
	_fetch(lost)
	tell("job_over")


func _fetch(lost: Array[Dictionary]) -> void:
	if not home.is_finite():
		return
	var fee: int = 0
	var n: int = 0
	for d: Dictionary in lost:
		if d.is_empty() or int(GearCatalog.info(d["id"])["uses"]) != 0:
			continue
		fee += roundi(GearCatalog.price(d["id"]) * FETCH_PART)
		n += 1
		server_spawn(d, _home_spot(d["id"]))
	if n > 0:
		Company.server_add_money(-fee, "Courier returned gear from the city")
		tell("alert", [0, "Courier returned the gear you left in the city: -$%d" % fee, "CartoonYellow"])


func _on_job_over() -> void:
	_photos.clear()
	_confetti_done = false
	_tape_liked = false


# --- Kieszenie -----------------------------------------------------------------------------------------------

## Zakup z regału: płaci firma, rzecz idzie do kieszeni albo (duża) staje przed graczem.
func _do_buy(who: Player, id: String) -> void:
	var rack := get_tree().get_first_node_in_group("gear_rack") as GearRack
	if rack == null or not GearCatalog.ITEMS.has(id) or not _near(who, rack.spot(id), REACH + 1.0):
		return
	var why: String = buy_blocker(who, id)
	if why != "":
		_alert(who, why)
		return
	if Company.server_buy_gear(id):
		server_give(who, id)
		tell("bought", [rack.spot(id)])


func buy_blocker(who: Player, id: String) -> String:
	var why: String = Company.gear_blocker(id)
	if why != "":
		return why
	if not GearCatalog.is_big(id):
		return "" if who.gear.slots.any(func(d: Dictionary) -> bool: return d.is_empty()) else "Both pockets are full"
	return "" if _count_of(id) < MAX_BIG else "You've got %d already, no more will fit" % MAX_BIG


func _count_of(id: String) -> int:
	return kit(func(_p: Vector3) -> bool: return false).filter(func(d: Dictionary) -> bool: return d["id"] == id).size()


func _on_bought(at: Vector3) -> void:
	GearFx.sound(get_tree(), "res://assets/audio/workshop/buy.wav", at, -4.0)


## Host: nowa rzecz do kieszeni albo (duża) przed gracza.
func server_give(who: Player, id: String) -> void:
	var data: Dictionary = {"id": id, "uses": int(GearCatalog.info(id).get("uses", 0))}
	if GearCatalog.is_big(id):
		server_spawn(data, _spot_by(who, GearCatalog.bounds(GearCatalog.info(id)["model"]).size))
		return
	if not who.gear.server_put(data):
		_alert(who, "Both pockets are full")


## Wolne miejsce tuż obok gracza na rzecz tej wielkości: najpierw przed nim, potem coraz bardziej z boku i za plecami, a gdy nigdzie
## nie wchodzi - na sztorc. Przy regale stoi się nosem do ściany i kupiona trampolina lądowała po drugiej stronie muru.
func _spot_by(who: Player, size: Vector3) -> Transform3D:
	for mask: int in [1 | 4 | Player.PLAYERS_LAYER, 1 | Player.PLAYERS_LAYER]:      # gdy ciasno, może stanąć na czymś, co już tu leży
		for tilt: float in [0.0, PI / 2]:
			var tall: float = size.y if tilt == 0.0 else size.z
			var deep: float = size.z if tilt == 0.0 else size.y
			for far: float in [0.45, 0.75, 1.1, 1.5, 2.0, 2.5, 3.0]:
				for turn: float in [0.0, 0.8, -0.8, PI / 2, -PI / 2, 2.4, -2.4, PI]:
					for side: float in [0.0, PI / 2]:
						var dir: Vector3 = -who.global_basis.z.rotated(Vector3.UP, turn)
						var b: Basis = Basis(Vector3.UP, who.rotation.y + turn + side) * Basis(Vector3.RIGHT, tilt)
						var at: Vector3 = who.global_position + dir * (far + (deep if side == 0.0 else size.x) * 0.5) + Vector3.UP * (tall * 0.5 + 0.35)
						if not _in_wall(at, size, b, mask) and (_in_sight(who, 1.2, at) or _in_sight(who, 2.35, Vector3(at.x, who.global_position.y + 2.35, at.z))):
							return Transform3D(b, at)
	return Transform3D(Basis(Vector3.UP, who.rotation.y), who.global_position + Vector3.UP * (2.0 + size.y * 0.5))


## Między graczem a tym miejscem nie ma ściany (z wysokości 2,35 m patrzy się nad regałami).
func _in_sight(who: Player, high: float, at: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(who.global_position + Vector3.UP * high, at, 1)).is_empty()


func _do_take(who: Player, path: NodePath, slot: int) -> void:
	var it := _item(path) as GearItem
	if it == null or not _near(who, it.global_position) or it.active() or it.rider != 0 or GearCatalog.is_big(it.id()) \
			or not GearCatalog.ITEMS.has(it.id()):
		return
	if not it.holders.is_empty() and not it.holders.has(who.get_multiplayer_authority()):
		return
	if who.gear.server_put(it.data, slot):
		server_remove(it)
	else:
		_alert(who, "Both pockets are full")


func _do_hand(who: Player, slot: int) -> void:
	who.gear.server_hand(slot)


func _do_toss(who: Player, from: Vector3, vel: Vector3) -> void:
	var d: Dictionary = who.gear.server_take_active()
	if d.is_empty():
		return
	if not _near(who, from):       # opóźnienie sieci: rzecz leci od gracza tam, gdzie widzi go host, zamiast przepaść
		from = who.global_position + Vector3.UP * 1.2
	server_spawn(d, Transform3D(Basis(Vector3.UP, who.rotation.y), from), vel.limit_length(9.0), Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))


## Host: zabiera jedną sztukę z kieszeni któregokolwiek gracza (pączki dla policji).
func server_consume_any(id: String) -> Player:
	for peer: int in Net.players:
		var p := Net.players[peer] as Player
		for i in 2:
			if p.gear != null and String(p.gear.slots[i].get("id", "")) == id:
				p.gear.server_clear(i)
				return p
	return null


# --- Użycie rzeczy z ręki --------------------------------------------------------------------------------------
## a: {item, ped, player, van, pos, normal, from, dir, power, hit}

func _do_use(who: Player, a: Dictionary) -> void:
	var id: String = who.gear.active_id()
	if id == "" or not has_method("_use_" + id):
		return
	a["item"] = _item(a.get("item", NodePath()))
	for key: String in ["pos", "from", "dir"]:
		if not a.get(key) is Vector3 or not (a[key] as Vector3).is_finite():
			return
	if not _near(who, a["from"]):
		return
	if a["item"] != null and not _near(who, a["pos"], REACH + (a["item"] as Grabbable).size.length()):
		a["item"] = null
	if call("_use_" + id, who, a):
		who.gear.server_spend()


func _use_folia(_who: Player, a: Dictionary) -> bool:
	var it: Grabbable = a["item"]
	if it == null or (it.gear != null and it.gear.foil > 0):
		return false
	tell("foil", [it.get_path(), GearState.FOIL_HITS, true])
	return true


func _on_foil(path: NodePath, left: int, fresh: bool) -> void:
	var it: Grabbable = _item(path)
	if it != null:
		GearState.of(it, true).set_foil(left, fresh)


func _use_tasma(who: Player, a: Dictionary) -> bool:
	var it: Grabbable = a["item"]
	if it == null or it.freeze or (it.gear != null and (it.gear.partner != null or it.gear.shut)):
		return false
	var quirk: ItemQuirk = null
	for c: Node in it.get_children():
		if c is ItemQuirk:
			quirk = c as ItemQuirk
	if quirk != null and quirk.kind in ["cage", "coffin"]:
		tell("tape", [it.get_path(), NodePath()])
		return true
	var other: Grabbable = tape_partner(it)
	if other == null:
		_alert(who, "Nothing to tape together. Put things next to each other")
		return false
	tell("tape", [it.get_path(), other.get_path()])
	return true


## Najbliższa rzecz stojąca tuż obok (do sklejenia taśmą).
func tape_partner(it: Grabbable) -> Grabbable:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = it.size + Vector3.ONE * TAPE_GAP * 2.0
	q.shape = box
	q.transform = Transform3D(it.global_basis.orthonormalized(), it.global_position)
	q.collision_mask = 4
	q.exclude = [it.get_rid()]
	var best: Grabbable = null
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var o := hit["collider"] as Grabbable
		if o == null or o.freeze or (o.gear != null and o.gear.partner != null):
			continue
		if best == null or o.global_position.distance_to(it.global_position) < best.global_position.distance_to(it.global_position):
			best = o
	return best


func _on_tape(path: NodePath, other_path: NodePath) -> void:
	var it: Grabbable = _item(path)
	if it == null:
		return
	GearFx.sound(get_tree(), "tasma", it.global_position)
	var other: Grabbable = _item(other_path)
	if other != null:
		GearState.of(it, true).tape_to(other)
	else:
		GearState.of(it, true).tape_shut()


## Taśma puściła z hukiem: rzeczy tracą po 1%.
func server_tear(it: Grabbable) -> void:
	if not is_instance_valid(it) or it.gear == null or (it.gear.partner == null and not it.gear.shut):
		return
	for g: Grabbable in [it, it.gear.partner]:
		if g != null and is_instance_valid(g):
			g.server_melt(GearState.TAPE_COST)
	tell("untape", [it.get_path()])


func _on_untape(path: NodePath) -> void:
	var it: Grabbable = _item(path)
	if it != null and it.gear != null:
		it.gear.untape()


## E na rzeczy z taśmą albo na kółkach.
func _do_detach(who: Player, path: NodePath) -> void:
	var it: Grabbable = _item(path)
	if it == null or it.gear == null or not _near(who, it.global_position, REACH + it.size.length()):
		return
	if it.gear.partner != null or it.gear.shut:
		server_tear(it)
	elif it.gear.wheels != "":
		var kind: String = it.gear.wheels
		tell("wheels", [it.get_path(), ""])
		server_spawn({"id": kind, "uses": 0}, _spot_by(who, GearCatalog.bounds(GearCatalog.info(kind)["model"]).size))


func _use_napoj(who: Player, _a: Dictionary) -> bool:
	tell("drink", [who.get_multiplayer_authority()])
	return true


func _on_drink(peer: int) -> void:
	var p: Player = Net.get_player(peer)
	if p != null:
		p.gear.drink()
		GearFx.sound(get_tree(), "napoj", p.global_position + Vector3.UP * 1.3)


## Host (GearHands): beknięcie po napoju; klient to słyszy.
func server_burp(p: Player) -> void:
	tell("burp", [p.get_multiplayer_authority(), randi_range(1, 3)])
	var c: JobClient = _client()
	if c != null and c.ped() != null and c.ped().global_position.distance_to(p.global_position) < 9.0:
		c.gear_mood(-2.0, ["Cheers. Ew.", "We don't do that in my house!", "What was that?!"].pick_random())


func _on_burp(peer: int, k: int) -> void:
	var p: Player = Net.get_player(peer)
	if p != null:
		GearFx.sound(get_tree(), "bek_%d" % k, p.global_position + Vector3.UP * 1.3, 4.0)
		GearFx.word(get_tree(), ["BURP", "BUUURP", "HIC"][k - 1], p.global_position + Vector3.UP * 1.7, Color("b6e86a"))


func _use_smar(_who: Player, a: Dictionary) -> bool:
	if not a.get("ground", false):
		return false
	server_prop("smar", {"id": "smar"}, Transform3D(Basis(Vector3.UP, randf() * TAU), a["pos"]))
	return true


func _use_paczki(who: Player, a: Dictionary) -> bool:
	var c: JobClient = _client()
	if c == null or not a.get("ped", false) or c.ped() == null or not _near(who, c.ped().global_position):
		_alert(who, "Donuts are for the client (or for a cop)")
		return false
	c.gear_mood(15.0, ["Donuts? For me? You guys!", "Pink frosting! My favorite.", "On second thought, maybe I'll leave you a five."].pick_random())
	tell("word", ["+15", c.ped().global_position + Vector3.UP * 1.9, Color("7be87b")])
	return true


func _throw_live(who: Player, a: Dictionary, id: String, speed: float) -> void:
	var dir: Vector3 = (a["dir"] as Vector3).normalized()
	server_spawn({"id": id, "active": true, "by": who.get_multiplayer_authority()},
			Transform3D(Basis(Vector3.UP, who.rotation.y), a["from"] + dir * 0.6), dir * speed + Vector3.UP * 1.5, Vector3(3, 1, 2))


func _use_suchy_lod(who: Player, a: Dictionary) -> bool:
	_throw_live(who, a, "suchy_lod", 1.0)
	return true


func _use_kaczka(who: Player, a: Dictionary) -> bool:
	_throw_live(who, a, "kaczka", 8.0)
	return true


func _use_banknoty(who: Player, a: Dictionary) -> bool:
	_throw_live(who, a, "banknoty", 8.5)
	return true


## Rolka pękła: przechodnie i złodziej rzucają się na pieniądze, a czasem widzi to policja.
func server_bills(roll: GearItem) -> void:
	var at: Vector3 = roll.global_position
	tell("bills", [at])
	server_remove(roll)
	var m: PedestrianManager = PedestrianManager.instance
	if m == null:
		return
	for ped: Pedestrian in m.peds.values():
		if ped.persistent or not ped.is_standing() or ped.global_position.distance_to(at) > 9.0:
			continue
		if m.thief != null and m.thief.ped == ped:
			if m.thief.phase == PedThief.CARRY:
				m.thief._drop(false)
			else:
				m.thief._abort()
		ped.pause_t = 10.0
		ped.face_on = true
		ped.face_target = at
	var traffic: TrafficManager = m.traffic
	if traffic == null:
		return
	for car: TrafficCar in traffic.cars.values():
		if NpcCars.is_police(car.model_scene) and car.global_position.distance_to(at) < 45.0:
			if randf() < FAKE_CHANCE:
				Company.server_add_money(-FAKE_FINE, "Fine for counterfeit bills")
				tell("alert", [0, "Police: these bills have Ben Franklin smiling on them. That's a $%d fine" % FAKE_FINE, "CartoonRed"])
			return


func _on_bills(at: Vector3) -> void:
	GearFx.bills(get_tree(), at)
	GearFx.sound(get_tree(), "banknoty", at, 2.0)


func _use_klej(who: Player, a: Dictionary) -> bool:
	var it: Grabbable = a["item"]
	if it == null or not it.has_value() or it.scrap or it.value <= 0.0 or (it.gear != null and it.gear.was_glued) or not it.holders.is_empty():
		return false
	var lost: float = it._max_value - it.value
	if lost < 2.0:
		return false
	var back: int = mini(roundi(lost * 0.5), GLUE_MAX)
	it.value += back
	Ledger.refund(it.item_name, back)
	tell("glue", [it.get_path()])
	_alert(who, "Glued: +$%d. Don't touch it for 20 s" % back, "CartoonGreen")
	return true


func _on_glue(path: NodePath) -> void:
	var it: Grabbable = _item(path)
	if it != null:
		GearState.of(it, true).glue()
		GearFx.sound(get_tree(), "klej", it.global_position)


func _use_materac(who: Player, a: Dictionary) -> bool:
	if not a.get("ground", false):
		return false
	var d: Dictionary = who.gear.server_take_active()
	server_prop("materac", d, Transform3D(Basis(Vector3.UP, who.rotation.y), a["pos"]))
	return false


## Host: rzecz (albo gracz) wylądowała na materacu.
func server_mattress(p: GearProp, cost: int) -> void:
	var left: int = int(p.data.get("uses", 1)) - cost
	if left > 0:
		tell("mattress", [String(p.name), left])
		return
	var at: Vector3 = p.global_position + Vector3.UP * 0.4
	tell("burst", [String(p.name), at])
	for n: Grabbable in _items_around(at, 2.4):
		if n.freeze:
			continue
		var away: Vector3 = (n.global_position - at) * Vector3(1, 0, 1)
		var dv: Vector3 = (away.normalized() if away.length() > 0.05 else Vector3.RIGHT) * 3.5 + Vector3.UP * 4.5
		dv *= clampf(40.0 / n.mass, 0.25, 1.0)
		n.sleeping = false
		n.linear_velocity += dv
		n.shoved(dv)
	for peer: int in Net.players:
		var who := Net.players[peer] as Player
		var away: Vector3 = who.global_position - at
		if away.length() < 2.4:
			away.y = 0.0
			who.request_knockdown(away.normalized() * 4.0 + Vector3.UP * 3.0, who.down_duration)


func _on_mattress(node_name: String, left: int) -> void:
	var p: GearProp = _prop(node_name)
	if p != null:
		p.data["uses"] = left
		p._refresh_tag()
		p.wobble()


func _on_burst(node_name: String, at: Vector3) -> void:
	_on_unprop(node_name)
	GearFx.sound(get_tree(), "wybuch_materaca", at, 6.0, 1.0, 60.0)
	GearFx.puff(get_tree(), at, Color("ff6f91"), 26, 7.0, 0.09, 1.1, 6.0)
	GearFx.puff(get_tree(), at, Color(1, 1, 1, 0.5), 20, 4.0, 0.2, 0.9)
	GearFx.word(get_tree(), "POOF!", at + Vector3.UP * 0.6, Color("ff5a3c"))


func _do_jumped(_who: Player, node_name: String) -> void:
	var p: GearProp = _prop(node_name)
	if p == null:
		return
	if p.kind == "materac":
		p._land(1)
	else:
		tell("wobble", [node_name])


func _on_wobble(node_name: String) -> void:
	var p: GearProp = _prop(node_name)
	if p != null:
		p.wobble()


func _use_rakieta(who: Player, a: Dictionary) -> bool:
	var it: Grabbable = a["item"]
	if it == null or (it.gear != null and it.gear.burn > 0.0):
		return false
	var dir: Vector3 = (a["dir"] as Vector3) * Vector3(1, 0, 1)
	if dir.length() < 0.05:
		return false
	it.last_holder_id = who.get_multiplayer_authority()
	it._last_release_time = GearState.now() + 2.5   # co się po drodze obije, idzie na konto pirotechnika
	it.touched = true
	it.freeze = false if it.gear == null or not it.gear.drying() else it.freeze
	it.sleeping = false
	tell("rocket", [it.get_path(), it.global_basis.orthonormalized().inverse() * dir.normalized()])
	return true


func _on_rocket(path: NodePath, dir: Vector3) -> void:
	var it: Grabbable = _item(path)
	if it != null:
		GearState.of(it, true).ignite(dir)


## Ktoś mówi przez megafon (Voice, co pół sekundy mówienia): ludzie i auta robią miejsce, klient się spieszy, ale w domu ma tego dość.
func server_megaphone(who: Player) -> void:
	var at: Vector3 = who.global_position
	var m: PedestrianManager = PedestrianManager.instance
	if m != null:
		for ped: Pedestrian in m.peds.values():
			var away: Vector3 = (ped.global_position - at) * Vector3(1, 0, 1)
			if ped.persistent or not ped.is_standing() or away.length() > MEGAPHONE_RANGE:
				continue
			ped._hurry_t = 4.0
			ped._flee = true
			ped.shove_aside(away.normalized() * 1.3)
			if m.thief != null and m.thief.ped == ped and m.thief.phase == PedThief.CARRY:
				m.thief._drop(true)
		if m.traffic != null:
			for car: TrafficCar in m.traffic.cars.values():
				if car.global_position.distance_to(at) < MEGAPHONE_RANGE + 4.0 and not car.parked and not car._yielding:
					car._make_room_right(1.6, null)
	var c: JobClient = _client()
	if c != null and c.ped() != null and c.ped().global_position.distance_to(at) < MEGAPHONE_RANGE:
		c.hurry(12.0)
		if c.is_home(at) and GearState.now() > _mega_until:
			_mega_until = GearState.now() + MEGAPHONE_GAP
			c.gear_mood(-MEGAPHONE_MOOD, ["Quiet! The neighbors are asleep!", "Not in the house! My ears are going to burst!", "I'm standing six feet away..."].pick_random())


func _use_aparat(who: Player, a: Dictionary) -> bool:
	var it: Grabbable = a["item"]
	if it == null or not it.required or it.scrap or (it.gear != null and it.gear.photo):
		_alert(who, "You've already got a picture of that one" if it != null and it.gear != null and it.gear.photo else "There's nothing from the job in the frame")
		return false
	tell("photo", [it.get_path()])
	return true


func _on_photo(path: NodePath) -> void:
	var it: Grabbable = _item(path)
	if it == null:
		return
	GearState.of(it, true).photo = true
	_photos.append({"item": it, "full": it._max_value, "at": it.value, "now": it.value})
	GearFx.sound(get_tree(), "migawka", it.global_position)
	var flash := OmniLight3D.new()
	flash.light_energy = 9.0
	flash.omni_range = 7.0
	add_child(flash)
	flash.global_position = it.global_position + Vector3.UP * (it.size.y * 0.5 + 0.6)
	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.25)
	tw.tween_callback(flash.queue_free)
	GearFx.word(get_tree(), "CLICK", it.global_position + Vector3.UP * (it.size.y * 0.5 + 0.3), Color.WHITE)


## Ile szkód zdejmują zdjęcia "przed" (JobSession odejmuje to od rachunku).
func photo_discount() -> int:
	var sum: float = 0.0
	for p: Dictionary in _photos:
		var it: Variant = p["item"]
		p["now"] = (it as Grabbable).value if is_instance_valid(it) and not (it as Grabbable)._destroyed else 0.0
		sum += maxf(float(p["at"]) - float(p["now"]), 0.0) * PHOTO_COVER
	return roundi(sum)


# Zakładane na siebie: rękawice, kask, pasy, przebranie.

func _use_rekawice(who: Player, _a: Dictionary) -> bool:
	who.gear.server_wear(true)
	return false


func _use_balaclava(who: Player, _a: Dictionary) -> bool:
	who.gear.server_dress()
	return false


func _use_gloves(who: Player, _a: Dictionary) -> bool:
	who.gear.server_dress()
	return false


func _use_headlamp(who: Player, _a: Dictionary) -> bool:
	who.gear.server_dress()
	return false


func _use_loot_bag(who: Player, _a: Dictionary) -> bool:
	who.gear.server_dress()
	return false


## Koniec nocy: ubranie z darkwebu wraca na półkę w Siedzibie.
func server_undress_all() -> void:
	for peer: int in Net.players:
		var p := Net.players[peer] as Player
		if p == null or p.gear == null:
			continue
		for id: String in p.gear.server_undress():
			server_spawn({"id": id, "uses": 0}, _home_spot(id))


func _use_kask(who: Player, _a: Dictionary) -> bool:
	who.gear.server_wear(true)
	return false


func _use_pasy(who: Player, a: Dictionary) -> bool:
	var buddy: Player = Net.get_player(int(a.get("player", 0)))
	who.gear.server_wear(true)
	if buddy != null and buddy != who and _near(who, buddy.global_position, 4.0):
		tell("belt", [who.get_multiplayer_authority(), buddy.get_multiplayer_authority()])
	return false


func server_unbelt(peer: int) -> void:
	tell("belt", [peer, 0])


func _on_belt(peer: int, buddy: int) -> void:
	for id: int in Net.players:
		var o := Net.players[id] as Player
		if id != peer and o != null and o.gear != null and o.gear.buddy == peer:
			o.gear.buddy = 0
	var p: Player = Net.get_player(peer)
	if p == null:             # właśnie wyszedł z gry
		return
	p.gear.buddy = buddy
	var b: Player = Net.get_player(buddy)
	if b != null:
		b.gear.buddy = peer
	GearFx.sound(get_tree(), "sprzaczka", p.global_position + Vector3.UP)


func _use_kanapa(who: Player, _a: Dictionary) -> bool:
	who.gear.server_wear(true)
	var box: AABB = GearCatalog.bounds("przebranie_kanapy")
	server_spawn({"id": GearItem.COUCH, "rider": who.get_multiplayer_authority()},
			Transform3D(Basis(Vector3.UP, who.rotation.y + PI), who.global_position + Vector3.UP * (box.size.y * 0.5 + 0.03)))
	return false


## Kanapa podskakuje (Spacja / WSAD przebranego).
func _do_hop(who: Player, dir: Vector3) -> void:
	var c: GearItem = who.gear.couch
	if c == null or not is_instance_valid(c) or c.carrier != null or c.holder_count > 0 or c.get_contact_count() == 0:
		return
	c.sleeping = false
	var dv: Vector3 = (dir * Vector3(1, 0, 1)).limit_length(1.0) * 2.0 + Vector3.UP * 2.6
	c.linear_velocity += dv
	c.shoved(dv)
	var up: Vector3 = c.global_basis.y.cross(Vector3.UP)
	c.angular_velocity += up * 5.0


## Host (GearHands): koniec przebrania.
func server_uncouch(who: Player) -> void:
	if is_instance_valid(who.gear.couch):
		server_remove(who.gear.couch)
	tell("uncouch", [who.get_multiplayer_authority()])


func _on_uncouch(peer: int) -> void:
	var p: Player = Net.get_player(peer)
	if p != null:
		p.gear.leave_couch()


# --- Hak ---------------------------------------------------------------------------------------------------------

func _use_hak(who: Player, a: Dictionary) -> bool:
	var peer: int = who.get_multiplayer_authority()
	if _hooks.has(peer):
		return false
	var from: Vector3 = a["from"]
	var to: Vector3 = from + (a["dir"] as Vector3).normalized() * GearCatalog.HOOK_REACH
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | Door.OPEN_LAYER | Player.PLAYERS_LAYER | Ragdoll.RAGDOLL_LAYER)
	q.exclude = [who.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var it: Grabbable = hit.get("collider") as Grabbable
	var other: Player = hit.get("collider") as Player
	if it != null and it.mass > GearCatalog.HOOK_HOLD_MASS:
		_alert(who, "Too heavy for the hook (%d kg max)" % int(GearCatalog.HOOK_HOLD_MASS))
		it = null
	if it == null and other == null:
		tell("hook_miss", [peer, hit.get("position", to)])
		return false
	var at: Vector3 = hit["position"]
	if it != null:
		it.freeze = false if it.gear == null or not it.gear.drying() else it.freeze
		it.touched = true
		it.last_holder_id = peer
	_hooks[peer] = {"item": it, "player": other, "point": it.to_local(at) if it != null else Vector3.UP * 0.9, "length": from.distance_to(at) + 0.1, "reel": 0.0, "tug": 0.0}
	tell("hook", [peer, it.get_path() if it != null else NodePath(), other.get_multiplayer_authority() if other != null else 0, _hooks[peer]["point"]])
	return false


func _do_reel(who: Player, way: float) -> void:
	var h: Dictionary = _hooks.get(who.get_multiplayer_authority(), {})
	if not h.is_empty():
		h["reel"] = clampf(way, -1.0, 1.0)


func _do_unhook(who: Player) -> void:
	_unhook(who.get_multiplayer_authority())


func _unhook(peer: int) -> void:
	if _hooks.erase(peer):
		tell("unhook", [peer])


func is_hooked(peer: int) -> bool:
	return _ropes.has(peer)


func _on_hook(peer: int, path: NodePath, player_id: int, point: Vector3) -> void:
	_on_unhook(peer)
	var strap := GearFx.strap(Color("e8c33a"), 0.02)
	add_child(strap)
	var tip: Node3D = GearCatalog.scene("hak_grot").instantiate()
	add_child(tip)
	_ropes[peer] = {"strap": strap, "tip": tip, "item": _item(path), "player": Net.get_player(player_id), "point": point}
	var p: Player = Net.get_player(peer)
	if p != null:
		GearFx.sound(get_tree(), "hak", p.global_position + Vector3.UP, 2.0)


func _on_hook_miss(peer: int, at: Vector3) -> void:
	var p: Player = Net.get_player(peer)
	if p == null:
		return
	GearFx.sound(get_tree(), "hak", at, -4.0)
	var strap := GearFx.strap(Color("e8c33a"), 0.02)
	add_child(strap)
	GearFx.stretch(strap, p.gear.muzzle(), at)
	get_tree().create_timer(0.18).timeout.connect(strap.queue_free)


func _on_unhook(peer: int) -> void:
	var r: Dictionary = _ropes.get(peer, {})
	if not r.is_empty():
		(r["strap"] as Node).queue_free()
		(r["tip"] as Node).queue_free()
	_ropes.erase(peer)


func _pull_hooks(delta: float) -> void:
	for peer: int in _hooks.keys():
		var h: Dictionary = _hooks[peer]
		var p: Player = Net.get_player(peer)
		var it: Variant = h["item"]
		var other: Variant = h["player"]
		var alive: bool = is_instance_valid(it) and not (it as Grabbable)._destroyed if it != null else is_instance_valid(other)
		if p == null or not alive or p.is_down() or p.vehicle != null or p.gear.active_id() != "hak":
			_unhook(peer)
			continue
		var hand: Vector3 = p.gear.muzzle()
		var end: Vector3 = (it as Grabbable).to_global(h["point"]) if it != null else (other as Player).global_position + Vector3.UP * 0.9
		var dist: float = hand.distance_to(end)
		if dist > GearCatalog.HOOK_REACH + 3.0:
			_unhook(peer)
			continue
		var reel: float = h["reel"]
		var heavy: bool = it != null and (it as Grabbable).mass > GearCatalog.HOOK_PULL_MASS
		if reel > 0.0 and not heavy:
			h["length"] = maxf(minf(float(h["length"]), dist + 0.3) - 2.6 * delta, 0.9)
		elif reel < 0.0:
			h["length"] = minf(float(h["length"]) + 1.7 * delta, GearCatalog.HOOK_REACH)
		var over: float = dist - float(h["length"])
		if over <= 0.0:
			continue
		var dir: Vector3 = (hand - end) / dist
		if it != null:
			var g := it as Grabbable
			if g.freeze:
				continue
			g.sleeping = false
			g.last_holder_id = peer
			g._last_release_time = GearState.now()
			var r: Vector3 = end - g.global_position
			var speed: float = (g.linear_velocity + g.angular_velocity.cross(r)).dot(dir)
			var pull: float = clampf(over * 60.0 - speed * 14.0, 0.0, 22.0 if not heavy else 14.0) * g.mass
			g.apply_force(dir * pull, r)
			g.shoved(dir * pull / g.mass * delta)
			if reel > 0.0 and dist < 1.3:
				_unhook(peer)
		else:
			h["tug"] = float(h["tug"]) - delta
			if float(h["tug"]) <= 0.0:
				h["tug"] = 0.1
				tell("tug", [(other as Player).get_multiplayer_authority(), dir * clampf(over * 5.0, 0.0, 6.0)])


func _on_tug(peer: int, vel: Vector3) -> void:
	var p: Player = Net.get_player(peer)
	if p != null and p.is_local and p.vehicle == null:
		p.velocity = p.velocity.lerp(vel + Vector3.UP * 0.8, 0.6)


# --- Kask z kamerką -----------------------------------------------------------------------------------------------

## Właściciel kasku: ma lepszy klip niż dotychczasowy - rozsyła go (kawałkami, żeby nie zatkać gry).
func share_clip(score: float, peer: int, text: String, frames: Array[PackedByteArray]) -> void:
	_clip_start(score, peer, text)
	for f: PackedByteArray in frames:
		(HelmetCam.best["frames"] as Array).append(f)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	_clip_start.rpc(score, peer, text)
	for f: PackedByteArray in frames:
		if not is_inside_tree():
			return
		_clip_frame.rpc(score, f)
		await get_tree().create_timer(0.05).timeout


@rpc("any_peer", "call_remote", "reliable", 3)
func _clip_start(score: float, peer: int, text: String) -> void:
	if score > float(HelmetCam.best.get("score", 0.0)):
		HelmetCam.best = {"score": score, "who": Net.get_player_name(peer), "text": text.left(80), "frames": []}


@rpc("any_peer", "call_remote", "reliable", 3)
func _clip_frame(score: float, jpg: PackedByteArray) -> void:
	var frames: Array = HelmetCam.best.get("frames", [])
	if is_equal_approx(score, float(HelmetCam.best.get("score", -1.0))) and frames.size() < 60 and jpg.size() < 60000:
		frames.append(jpg)


# --- Pistolet, tarcza, minigolf --------------------------------------------------------------------------------------

func _use_pistolet(who: Player, a: Dictionary) -> bool:
	tell("shot", [who.get_multiplayer_authority(), a["from"] + (a["dir"] as Vector3) * 0.35, (a["dir"] as Vector3).normalized() * 17.0])
	return false


func _on_shot(peer: int, from: Vector3, vel: Vector3) -> void:
	var p: Player = Net.get_player(peer)
	var ball: Node3D = GearCatalog.scene("pileczka").instantiate()
	add_child(ball)
	ball.global_position = from
	_balls.append({"node": ball, "vel": vel, "life": 2.6, "by": peer, "hits": 0})
	GearFx.sound(get_tree(), "strzal", from, -2.0, randf_range(0.92, 1.12))
	if _balls.size() > 40:
		var old: Dictionary = _balls.pop_front()
		(old["node"] as Node).queue_free()
	if p != null:
		p.gear.kick()


## Tor każdy liczy u siebie, a trafienia ogłasza host.
func _fly_balls(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for i in range(_balls.size() - 1, -1, -1):
		var b: Dictionary = _balls[i]
		var node: Node3D = b["node"]
		b["life"] = float(b["life"]) - delta
		if float(b["life"]) <= 0.0:
			node.queue_free()
			_balls.remove_at(i)
			continue
		var vel: Vector3 = b["vel"]
		vel.y -= 6.5 * delta
		var from: Vector3 = node.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + vel * delta, 1 | 4 | Door.OPEN_LAYER | Player.PLAYERS_LAYER | Pedestrian.LAYER | Pedestrian.CLIENT_LAYER)
		var shooter: Player = Net.get_player(b["by"])
		if shooter != null:
			q.exclude = [shooter.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			node.global_position = from + vel * delta
			b["vel"] = vel
			continue
		var n: Vector3 = hit["normal"]
		node.global_position = (hit["position"] as Vector3) + n * 0.035
		b["vel"] = vel.bounce(n) * 0.55
		b["hits"] = int(b["hits"]) + 1
		if int(b["hits"]) == 1:
			GearFx.sound(get_tree(), "golf_strzal", hit["position"], -8.0, 1.3)
			if multiplayer.is_server():
				_server_ball_hit(hit, int(b["by"]))


func _server_ball_hit(hit: Dictionary, by: int) -> void:
	var at: Vector3 = hit["position"]
	var body: Object = hit["collider"]
	if body is Player:
		var p := body as Player
		var top: float = at.y - p.global_position.y
		if top > p.net_height * 0.68 and not p.gear.hatless():
			tell("hat", [p.get_multiplayer_authority(), (at - p.global_position) * -1.0])
			_score(by, at, 0, "HARD HAT!")
	elif body is GearProp and (body as GearProp).kind == "tarcza":
		var pts: int = (body as GearProp).points_at(at)
		if pts > 0:
			tell("target", [String((body as Node).name), pts, at])


func _score(_by: int, at: Vector3, pts: int, text: String) -> void:
	tell("word", [text if text != "" else "+%d" % pts, at, Color("ffe066")])


func _on_target(node_name: String, pts: int, at: Vector3) -> void:
	var p: GearProp = _prop(node_name)
	if p != null:
		p.score += pts
		p._refresh_tag()
	GearFx.word(get_tree(), "+%d" % pts, at, Color("ff5a3c") if pts == 10 else Color("ffe066"))
	GearFx.sound(get_tree(), "bonk", at, -6.0, 1.0 + pts * 0.04)


func _on_hat(peer: int, dir: Vector3) -> void:
	var p: Player = Net.get_player(peer)
	if p != null:
		p.gear.lose_hat(dir)


## PPM z pistoletem: tarcza; z kijem: piłeczka, a gdy już leży - dołek.
func _do_alt(who: Player, a: Dictionary) -> void:
	if who.gear.active_id() == "magnetofon":
		who.gear.server_next_tape()
		return
	var at: Variant = a.get("pos")
	if not at is Vector3 or not (at as Vector3).is_finite() or not _near(who, at) or not a.get("ground", false):
		return
	var facing := Basis(Vector3.UP, who.rotation.y)
	var peer: int = who.get_multiplayer_authority()
	match who.gear.active_id():
		"pistolet":
			server_prop("tarcza", {"id": "tarcza"}, Transform3D(facing, at))
		"golf":
			var ball: GearItem = golf_ball(peer)
			if ball == null:
				server_spawn({"id": GearItem.BALL, "by": peer}, Transform3D(Basis(), at + Vector3.UP * 0.06))
				_strokes[peer] = 0
			else:
				server_prop("dolek", {"id": "dolek"}, Transform3D(facing, at))


func golf_ball(peer: int) -> GearItem:
	for n: Node in get_children():
		var it := n as GearItem
		if it != null and it.id() == GearItem.BALL and int(it.data.get("by", 0)) == peer and not it._destroyed:
			return it
	return null


## Uderzenie kijem: najbliższa piłeczka przed graczem.
func _use_golf(who: Player, a: Dictionary) -> bool:
	var best: GearItem = null
	for n: Node in get_children():
		var it := n as GearItem
		if it != null and it.id() == GearItem.BALL and not it._destroyed and _near(who, it.global_position, 2.2):
			if best == null or it.global_position.distance_to(who.global_position) < best.global_position.distance_to(who.global_position):
				best = it
	tell("swing", [who.get_multiplayer_authority()])
	if best == null:
		return false
	var peer: int = who.get_multiplayer_authority()
	var dir: Vector3 = ((a["dir"] as Vector3) * Vector3(1, 0, 1)).normalized()
	var power: float = clampf(float(a.get("power", 0.3)), 0.05, 1.0)
	best.sleeping = false
	var dv: Vector3 = dir * lerpf(0.8, 9.0, power) + Vector3.UP * 1.6 * maxf(power - 0.55, 0.0)
	best.linear_velocity = dv
	best.shoved(dv)
	best.last_holder_id = peer
	_strokes[peer] = int(_strokes.get(peer, 0)) + 1
	tell("putt", [best.global_position, power, _strokes[peer]])
	return false


func _on_swing(peer: int) -> void:
	var p: Player = Net.get_player(peer)
	if p != null:
		p.gear.kick()


func _on_putt(at: Vector3, power: float, n: int) -> void:
	GearFx.sound(get_tree(), "golf_strzal", at, lerpf(-6.0, 5.0, power))
	GearFx.word(get_tree(), "%d" % n, at + Vector3.UP * 0.35, Color.WHITE)


func server_sunk(hole: GearProp, ball: GearItem) -> void:
	var peer: int = ball.last_holder_id if ball.last_holder_id != 0 else int(ball.data.get("by", 1))
	var n: int = maxi(int(_strokes.get(peer, 1)), 1)
	_strokes[peer] = 0
	server_remove(ball)
	tell("sunk", [String(hole.name), Net.get_player_name(peer), n])
	server_spawn({"id": GearItem.BALL, "by": peer}, Transform3D(Basis(), hole.global_position + hole.global_basis.z * 0.6 + Vector3.UP * 0.1))


func _on_sunk(node_name: String, who: String, n: int) -> void:
	golf_scores.append({"who": who, "strokes": n})
	golf_scores.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["strokes"]) < int(b["strokes"]))
	golf_scores = golf_scores.slice(0, 5)
	get_tree().call_group("golf_board", "refresh")
	var p: GearProp = _prop(node_name)
	if p == null:
		return
	p.data["text"] = "HOLE IN ONE!" if n == 1 else "%s: %d strokes" % [who, n]
	p._refresh_tag()
	GearFx.sound(get_tree(), "golf_dolek", p.global_position, 4.0)
	GearFx.confetti(get_tree(), p.global_position + Vector3.UP * 0.2, Vector3.UP)


# --- Magnetofon, poduszka, petarda ---------------------------------------------------------------------------------------

func _use_magnetofon(who: Player, _a: Dictionary) -> bool:
	who.gear.server_toggle_play()
	return false


## Wszystkie grające magnetofony: [miejsce, kaseta].
func playing() -> Array:
	var out: Array = []
	for n: Node in get_children():
		if n is GearItem and (n as GearItem).id() == "magnetofon" and bool((n as GearItem).data.get("play", false)):
			out.append([(n as GearItem).global_position, int((n as GearItem).data.get("tape", 0))])
	for peer: int in Net.players:
		var p := Net.players[peer] as Player
		if p.gear == null:
			continue
		for d: Dictionary in p.gear.slots:
			if String(d.get("id", "")) == "magnetofon" and bool(d.get("play", false)):
				out.append([p.global_position + Vector3.UP, int(d.get("tape", 0))])
	return out


## Kto stoi przy muzyce, kiwa się w rytm; ulubiona kaseta klienta podnosi mu humor raz na zlecenie.
func _nod() -> void:
	for n: Node3D in _nodding:
		if is_instance_valid(n):
			n.rotation.z = 0.0
	_nodding.clear()
	var songs: Array = playing()
	if songs.is_empty():
		return
	var beat: float = sin(GearState.now() * TAU * 1.05) * 0.075
	for s: Array in songs:
		var m: PedestrianManager = PedestrianManager.instance
		if m != null:
			for ped: Pedestrian in m.peds.values():
				if ped.is_standing() and ped.global_position.distance_to(s[0]) < 7.0 and ped.model != null:
					ped.model.rotation.z = beat
					_nodding.append(ped.model)
		for peer: int in Net.players:
			var p := Net.players[peer] as Player
			if not p.is_down() and p.vehicle == null and p.minigame == null and p.get_model() != null and p.global_position.distance_to(s[0]) < 7.0:
				p.get_model().rotation.z = beat
				_nodding.append(p.get_model())
		if multiplayer.is_server() and not _tape_liked:
			var c: JobClient = _client()
			if c != null and c.ped() != null and c.ped().global_position.distance_to(s[0]) < 8.0 and c.favourite_tape() == int(s[1]):
				_tape_liked = true
				c.gear_mood(5.0, "Oh, that's my jam! Turn it up!")
				tell("word", ["+5", c.ped().global_position + Vector3.UP * 1.9, Color("7be87b")])


func _use_poduszka(who: Player, a: Dictionary) -> bool:
	var van := get_node_or_null(a.get("van", NodePath())) as Van if a.get("van") is NodePath and not (a["van"] as NodePath).is_empty() else null
	if van != null and _near(who, van.global_position, 9.0):
		_whoopee_vans[van] = van.driver_id()
		_alert(who, "Planted on the driver's seat. Shh", "CartoonGreen")
		return true
	var it: Grabbable = a["item"]
	if it != null:
		tell("whoopee", [it.get_path()])
		_alert(who, "Planted under: %s. Shh" % it.item_name, "CartoonGreen")
		return true
	if a.get("ground", false):
		server_prop("poduszka", {"id": "poduszka", "uses": 1}, Transform3D(Basis(Vector3.UP, who.rotation.y), a["pos"]))
		return true
	return false


func _on_whoopee(path: NodePath) -> void:
	var it: Grabbable = _item(path)
	if it != null:
		GearState.of(it, true).whoopee = true


## Rzecz z poduszką odstawiona na ziemię.
func _on_fart(path: NodePath) -> void:
	var it: Grabbable = _item(path)
	if it != null and it.gear != null:
		it.gear.whoopee = false
		_on_toot(it.global_position)


func server_fart(at: Vector3, prop: GearProp) -> void:
	tell("toot", [at])
	server_unprop(prop, false)


func _on_toot(at: Vector3) -> void:
	HeistSession.noise(at, 0.32, "...pardon")
	GearFx.sound(get_tree(), "pierd_%d" % randi_range(1, 3), at, 6.0, randf_range(0.9, 1.1), 40.0)
	GearFx.puff(get_tree(), at + Vector3.UP * 0.15, Color(0.72, 0.85, 0.42, 0.55), 12, 1.6, 0.09, 1.2, -0.3)
	GearFx.word(get_tree(), ["PRRRT", "PFFFT", "BRRRAP"].pick_random(), at + Vector3.UP * 0.5, Color("c9e265"))


func _use_petarda(who: Player, a: Dictionary) -> bool:
	tell("confetti", [who.gear.muzzle(), ((a["dir"] as Vector3) + Vector3.UP * 0.8).normalized()])
	var s := get_tree().get_first_node_in_group("job") as JobSession
	var c: JobClient = _client()
	if s != null and c != null and not _confetti_done and s.total_count > 0 and s.delivered_count >= s.total_count and c.is_home(who.global_position):
		_confetti_done = true
		c.gear_mood(5.0, "Ohhh! New home, new life!")
		tell("word", ["+5", who.global_position + Vector3.UP * 2.0, Color("7be87b")])
	return true


func _on_confetti(at: Vector3, dir: Vector3) -> void:
	HeistSession.noise(at, 0.8, "petarda")
	GearFx.sound(get_tree(), "konfetti", at, 6.0, 1.0, 50.0)
	GearFx.confetti(get_tree(), at, dir)
	GearFx.word(get_tree(), "BOOM!", at + dir * 0.6, Color("ffe066"))


# --- Duże rzeczy (E, trzymając je w rękach) ------------------------------------------------------------------------------------

func _do_deploy(who: Player, path: NodePath, at: Vector3, ground: bool, target: NodePath) -> void:
	var it := _item(path) as GearItem
	if it == null or not it.holders.has(who.get_multiplayer_authority()) or not _near(who, at):
		return
	var kind: String = it.id()
	if kind in ["wozek", "deska"]:
		var load_: Grabbable = _item(target)
		if load_ == null or not _near(who, load_.global_position, REACH + load_.size.length()):
			return
		var why: String = wheels_blocker(kind, load_)
		if why != "":
			_alert(who, why)
			return
		server_remove(it)
		tell("wheels", [load_.get_path(), kind])
		return
	if not ground or not kind in ["rampa", "trampolina", "winda"]:
		return
	# Przodem do gracza; rampa zjazdem do niego, winda masztem do ściany.
	server_remove(it)
	server_prop(kind, it.data, Transform3D(Basis(Vector3.UP, who.rotation.y), at))


func wheels_blocker(kind: String, it: Grabbable) -> String:
	if it is GearItem or it.on_wheels or it.roller:
		return "That doesn't need wheels"
	if it.gear != null and it.gear.wheels != "":
		return "That one's already rolling"
	if it.freeze:
		return "That can't be moved"
	var limit: float = GearCatalog.CART_MASS if kind == "wozek" else GearCatalog.BOARD_MASS
	if it.mass > limit:
		return "Too heavy (%d kg max)" % int(limit)
	return ""


func _on_wheels(path: NodePath, kind: String) -> void:
	var it: Grabbable = _item(path)
	if it == null:
		return
	var s: GearState = GearState.of(it, true)
	if s.wheels != "":
		s.drop_wheels()
	if kind != "":
		s.put_wheels(kind)


func _do_fold(who: Player, node_name: String) -> void:
	var p: GearProp = _prop(node_name)
	if p != null and _near(who, p.global_position, REACH + 2.0):
		server_unprop(p, not p.kind in ["tarcza", "dolek"], who)


func _do_crank(who: Player, node_name: String, way: float) -> void:
	var p: GearProp = _prop(node_name)
	if p == null or p.kind != "winda" or not _near(who, p.global_position + Vector3.UP * (p.height * 0.5), REACH + 1.5):
		return
	way = signf(way)
	if way > 0.0 and p.load_mass() > GearProp.HOIST_LIMIT:
		_alert(who, "Too heavy: %d kg, and the hoist takes %d" % [int(p.load_mass()), int(GearProp.HOIST_LIMIT)])
		way = 0.0
	if way < 0.0 and p.height <= GearProp.HOIST_LOW + 0.001:
		server_unprop(p, true, who)
		return
	tell("crank", [node_name, way, p.height])


func _on_crank(node_name: String, way: float, h: float) -> void:
	var p: GearProp = _prop(node_name)
	if p != null:
		p.crank = way
		p.height = h


func _do_blow(who: Player, on: bool) -> void:
	var peer: int = who.get_multiplayer_authority()
	tell("blow", [peer, on])


func _on_blow(peer: int, on: bool) -> void:
	var old: Variant = _blow_fx.get(peer)
	if is_instance_valid(old):
		(old as Node).queue_free()
	_blow_fx.erase(peer)
	_blowing.erase(peer)
	if not on:
		return
	_blowing[peer] = true
	var root := Node3D.new()
	add_child(root)
	var air := GearFx.cloud(Color(0.95, 0.97, 1.0, 0.22), 40, 13.0, 0.05, 0.5, 0.0, Vector3.FORWARD, 13.0)
	root.add_child(air)
	var leaves := GearFx.cloud(Color("c98a2e"), 9, 10.0, 0.03, 0.7, 2.0, Vector3.FORWARD, 18.0)
	root.add_child(leaves)
	var noise: AudioStreamPlayer3D = GearFx.loop("dmuchawa", 2.0, 45.0)
	root.add_child(noise)
	noise.play()
	_blow_fx[peer] = root


func _blow_all(delta: float) -> void:
	for peer: int in _blowing.keys():
		var p: Player = Net.get_player(peer)
		if p == null or p.is_down() or p.vehicle != null:
			if multiplayer.is_server():
				tell("blow", [peer, false])
			continue
		var from: Vector3 = p.camera.global_position + Vector3.DOWN * 0.25
		var dir: Vector3 = -p.camera.global_basis.z
		var fx := _blow_fx.get(peer) as Node3D
		if fx != null:
			fx.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT), from + dir * 0.9)
		if not multiplayer.is_server():
			continue
		for it: Grabbable in _items_around(from + dir * 2.6, 3.0):
			var to: Vector3 = it.global_position - from
			var d: float = to.length()
			if d > BLOW_RANGE or it.mass > BLOW_MASS or to.normalized().dot(dir) < 0.82 or it.freeze or it.holders.has(peer):
				continue
			it.sleeping = false
			it.touched = true
			it.last_holder_id = peer
			it._last_release_time = GearState.now()
			var dv: Vector3 = (dir + Vector3.UP * 0.35).normalized() * lerpf(30.0, 9.0, d / BLOW_RANGE) * clampf(5.0 / it.mass, 0.5, 1.3) * delta
			if it.linear_velocity.dot(dir) < 7.0:
				it.linear_velocity += dv
				it.shoved(dv)
		var m: PedestrianManager = PedestrianManager.instance
		if m != null:
			for ped: Pedestrian in m.peds.values():
				var to: Vector3 = ped.global_position + Vector3.UP * 0.8 - from
				if to.length() < BLOW_RANGE and to.normalized().dot(dir) > 0.8:
					ped.shove_aside(dir * 9.0 * delta)


func _items_around(at: Vector3, radius: float) -> Array[Grabbable]:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	q.shape = ball
	q.transform = Transform3D(Basis(), at)
	q.collision_mask = 4
	var out: Array[Grabbable] = []
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 48):
		var it := hit["collider"] as Grabbable
		if it != null and not it in out:
			out.append(it)
	return out


# --- Co klatkę -----------------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not _balls.is_empty():
		_fly_balls(delta)
	if not _blowing.is_empty():
		_blow_all(delta)
	if not multiplayer.is_server():
		return
	if not _hooks.is_empty():
		_pull_hooks(delta)
	_alarm_cd = maxf(_alarm_cd - delta, 0.0)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	_kit_t -= 0.25
	if _restored and _kit_t <= 0.0 and Net.get_player(1) != null:
		_kit_t = 2.0
		Company.server_set_kit(kit(at_home))
	_lure()
	_watch_vans()
	_watch_falls()
	_smoke_alarm()


func _process(_delta: float) -> void:
	_nod()
	for peer: int in _ropes:
		var r: Dictionary = _ropes[peer]
		var p: Player = Net.get_player(peer)
		var end: Vector3
		if is_instance_valid(r["item"]):
			end = (r["item"] as Grabbable).to_global(r["point"])
		elif is_instance_valid(r["player"]):
			end = (r["player"] as Player).global_position + Vector3.UP * 0.9
		if p == null or end == Vector3.ZERO:
			(r["strap"] as Node3D).visible = false
			continue
		var hand: Vector3 = p.gear.muzzle()
		GearFx.stretch(r["strap"], hand, end)
		var tip := r["tip"] as Node3D
		var way: Vector3 = (hand - end).normalized()
		tip.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT), end)


## Kaczka kwacze: idą do niej klient i złodziej (uciekinier z klatki - patrz ItemQuirk).
func _lure() -> void:
	var ducks: Array[Node] = get_tree().get_nodes_in_group("kaczka")
	if ducks.is_empty():
		return
	var at: Vector3 = (ducks[0] as Node3D).global_position
	var c: JobClient = _client()
	if c != null and c.ped() != null and c.ped().global_position.distance_to(at) < DUCK_RANGE:
		c.lure(at)
	var m: PedestrianManager = PedestrianManager.instance
	if m != null and m.thief != null and m.thief.ped != null and is_instance_valid(m.thief.ped) \
			and m.thief.ped.global_position.distance_to(at) < DUCK_RANGE and m.thief.phase in [PedThief.APPROACH, PedThief.REACH, PedThief.CARRY]:
		var ped: Pedestrian = m.thief.ped
		if m.thief.phase == PedThief.CARRY:
			m.thief._drop(false)
		else:
			m.thief._abort()
		ped.pause_t = DUCK_TIME
		ped.face_on = true
		ped.face_target = at


func _watch_vans() -> void:
	for van in _whoopee_vans.keys():
		if not is_instance_valid(van):
			_whoopee_vans.erase(van)
			continue
		var d: int = (van as Van).driver_id()
		if d != 0 and int(_whoopee_vans[van]) == 0:
			tell("toot", [(van as Van).seat_transform(0).origin + Vector3.UP * 0.8])
			_whoopee_vans.erase(van)
		else:
			_whoopee_vans[van] = d


## Upadek rozsypuje pączki.
func _watch_falls() -> void:
	for peer: int in Net.players:
		var p := Net.players[peer] as Player
		var down: bool = p.is_down()
		if down and not bool(_down_before.get(peer, false)) and p.gear != null:
			for i in 2:
				if String(p.gear.slots[i].get("id", "")) == "paczki":
					p.gear.server_clear(i)
					_alert(p, "The donuts spilled!", "CartoonRed")
					tell("crumbs", [p.global_position + Vector3.UP * 0.7])
		_down_before[peer] = down


func _on_crumbs(at: Vector3) -> void:
	GearFx.puff(get_tree(), at, Color("d9964a"), 12, 3.0, 0.05, 1.6, 8.0)
	GearFx.puff(get_tree(), at, Color("ff8fc0"), 8, 2.6, 0.03, 1.6, 8.0)


## Suchy lód w mieszkaniu: mgła włącza czujnik dymu.
func _smoke_alarm() -> void:
	if _alarm_cd > 0.0:
		return
	var c: JobClient = _client()
	if c == null:
		return
	for n: Node in get_tree().get_nodes_in_group("suchy_lod"):
		var bag := n as GearItem
		if bag.left < ICE_TIME - 3.0 and not bag._destroyed and not bag.is_in_cargo() and c.is_home(bag.global_position):
			_alarm_cd = 12.0
			tell("sound", ["czujnik_dymu", bag.global_position + Vector3.UP * 2.0, 4.0])
			tell("word", ["BEEP BEEP BEEP", bag.global_position + Vector3.UP * 1.9, Color("ff5a3c")])
			c.gear_mood(-2.0, ["Is there a fire?! What are you doing in here?", "Turn that off!", "Where's all this fog coming from?!"].pick_random())
			return


## Leży tu obok otwarty suchy lód (ItemQuirk: mrożonki nie topnieją).
static func is_iced(tree: SceneTree, at: Vector3) -> bool:
	for n: Node in tree.get_nodes_in_group("suchy_lod"):
		if (n as Node3D).global_position.distance_to(at) < ICE_RANGE:
			return true
	return false


## Najbliższa kwacząca kaczka albo Vector3.INF.
static func duck_near(tree: SceneTree, at: Vector3) -> Vector3:
	for n: Node in tree.get_nodes_in_group("kaczka"):
		if (n as Node3D).global_position.distance_to(at) < DUCK_RANGE:
			return (n as Node3D).global_position
	return Vector3.INF
