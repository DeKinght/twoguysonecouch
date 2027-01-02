class_name BuildWorld
extends Node3D
## Meble z listy w trybie kreatywnym ("Build" w każdym poziomie). Gracz prosi (request), host stawia i usuwa, a wszyscy tworzą
## tę samą rzecz pod tą samą nazwą. To zwykłe Grabbable: da się je nosić, rzucać i wozić. Co stoi w Siedzibie, trafia do zapisu
## (Company.furniture), a co zostanie w mieście, znika razem z nim.

const MAX: int = 120
const REACH: float = 9.0              ## tak daleko od oczu można postawić albo usunąć mebel
const SLACK: float = 6.0              ## host liczy odległość od swojej kopii gracza, a ten mógł właśnie lecieć
const FALL_Y: float = -12.0
const SAVE_EVERY: float = 2.0
const SETTLED: float = 0.01           ## o tyle [m] i [rad] rzecz musi się ruszyć, żeby warto było zapisać od nowa

var at_home: Callable                 ## Siedziba: czy punkt leży na jej działce; inne poziomy nic nie zapisują
var _next: int = 0
var _restored: bool = false
var _save_t: float = SAVE_EVERY


static func of(tree: SceneTree) -> BuildWorld:
	return tree.get_first_node_in_group("build_world") as BuildWorld


func _enter_tree() -> void:
	add_to_group("build_world")


func pieces() -> Array[Grabbable]:
	var out: Array[Grabbable] = []
	for n: Node in get_children():
		if n is Grabbable and not (n as Grabbable)._destroyed and not n.is_queued_for_deletion():
			out.append(n as Grabbable)
	return out


## Czy to mebel z listy (tylko takie wolno usuwać - rzeczy ze zlecenia muszą zostać).
func owns(node: Node) -> bool:
	return node is Grabbable and node.get_parent() == self and not (node as Grabbable)._destroyed


# --- Prośby graczy ------------------------------------------------------------------------------------

func request_place(kind: String, model: String, xf: Transform3D) -> void:
	if multiplayer.is_server():
		_server_place(multiplayer.get_unique_id(), kind, model, xf)
	else:
		_rpc_place.rpc_id(1, kind, model, xf)


func request_remove(it: Grabbable) -> void:
	if multiplayer.is_server():
		_server_remove(multiplayer.get_unique_id(), it.name)
	else:
		_rpc_remove.rpc_id(1, String(it.name))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place(kind: String, model: String, xf: Transform3D) -> void:
	if multiplayer.is_server():
		_server_place(multiplayer.get_remote_sender_id(), kind, model, xf)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_remove(node_name: String) -> void:
	if multiplayer.is_server():
		_server_remove(multiplayer.get_remote_sender_id(), node_name)


func _allowed(peer: int, at: Vector3) -> bool:
	var who: Player = Net.get_player(peer)
	return Company.creative and who != null and at.is_finite() and who.global_position.distance_to(at) < REACH + SLACK


func _server_place(peer: int, kind: String, model: String, xf: Transform3D) -> void:
	if not xf.is_finite() or absf(xf.basis.determinant()) < 0.5 or not FurnitureCatalog.has(kind, model) or not _allowed(peer, xf.origin):
		return
	if pieces().size() >= MAX:
		_tell("_on_full", [peer])
		return
	_server_spawn(kind, model, xf.orthonormalized())


func _server_remove(peer: int, node_name: String) -> void:
	var it := get_node_or_null(NodePath(node_name)) as Grabbable
	if it != null and owns(it) and _allowed(peer, it.global_position):
		_tell("_on_gone", [it.global_position])
		it._server_destroy(false)


func _server_spawn(kind: String, model: String, xf: Transform3D, quiet: bool = false) -> void:
	var node_name: String = "m%d" % _next
	_next += 1
	_tell("_on_spawn", [node_name, kind, model, xf, quiet])
	var it := get_node(node_name) as Grabbable
	for peer: int in Net.ready_peers:
		if peer != 1:
			it.net_sync.set_visibility_for(peer, true)


func _tell(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


@rpc("authority", "call_local", "reliable")
func _on_spawn(node_name: String, kind: String, model: String, xf: Transform3D, quiet: bool) -> void:
	if not FurnitureCatalog.has(kind, model):
		return
	var it: Grabbable = FurnitureCatalog.make(kind, model)
	it.name = node_name
	it.transform = global_transform.affine_inverse() * xf
	add_child(it)
	if _to_thin.is_empty():
		_thin.call_deferred()
	_to_thin.append(it)
	if not quiet:
		GearFx.sound(get_tree(), "res://assets/audio/workshop/install.wav", xf.origin, -8.0, randf_range(0.95, 1.1))


var _to_thin: Array = []              ## świeżo postawione; meble z zapisu przychodzą wszystkie naraz, a bryły liczą się razem


## Lekkie cienie jak w domach ze zleceń. Bez nich pełny mebel rysowało słońce i każda lampa w hali, także gdy stał w innym pokoju.
func _thin() -> void:
	RenderTuning.thin_shadows(_to_thin.filter(func(it: Variant) -> bool: return is_instance_valid(it)))
	_to_thin.clear()


@rpc("authority", "call_local", "reliable")
func _on_gone(at: Vector3) -> void:
	GearFx.sound(get_tree(), "res://assets/audio/workshop/back.wav", at, -4.0)


@rpc("authority", "call_local", "reliable")
func _on_full(peer: int) -> void:
	if Net.mine(peer):
		Couch.as_peer(peer, _tell_full)


func _tell_full() -> void:
	get_tree().call_group("hud", "tell", "There are %d pieces of furniture already, no more will fit. Remove something with %s" % [MAX, Settings.event_text("build_remove")], "CartoonRed")


# --- Host: zapis i porządki -----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or get_child_count() == 0 and not _restored:
		return
	for it: Grabbable in pieces():
		if it.global_position.y < FALL_Y:
			it._server_destroy(false)
	_save_t -= delta
	if _save_t <= 0.0:
		_save_t = SAVE_EVERY
		if _restored and Company.creative and at_home.is_valid():
			var now: Array = snapshot()
			if not _same(now, Company.furniture):
				Company.server_set_furniture(now)


## Co stoi w Siedzibie: [{kind, model, xf}].
func snapshot() -> Array:
	var out: Array = []
	for it: Grabbable in pieces():
		if at_home.call(it.global_position):
			var what: Array = it.get_meta("furniture")
			out.append({"kind": what[0], "model": what[1], "xf": it.global_transform.orthonormalized()})
	return out


static func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		var p: Transform3D = a[i]["xf"]
		var q: Transform3D = b[i]["xf"]
		if a[i]["model"] != b[i]["model"] or p.origin.distance_to(q.origin) > SETTLED \
				or p.basis.get_rotation_quaternion().angle_to(q.basis.get_rotation_quaternion()) > SETTLED:
			return false
	return true


## Host: meble z zapisu wracają na swoje miejsca i od razu śpią, żeby stosy się nie rozsypały.
func server_restore(list: Array) -> void:
	for d: Dictionary in list.slice(0, MAX):
		_server_spawn(d["kind"], d["model"], d["xf"], true)
	_restored = true
	for it: Grabbable in pieces():
		it.sleeping = true


## Host, koniec zlecenia: miasto znika, więc meble zostawione poza Siedzibą też.
func server_cleanup(keep: Callable) -> void:
	for it: Grabbable in pieces():
		if not keep.call(it.global_position):
			it._server_destroy(false)
