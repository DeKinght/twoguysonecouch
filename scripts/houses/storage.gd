class_name Storage
extends Node3D
## Szuflady i drzwiczki do otwierania klawiszem E - w meblach klienta (dziecko Grabbable) i w zabudowie kuchni (dziecko
## WalkinShell). Ruchome części przychodzą z modelu: węzły "Szuflada_3_p" / "Drzwiczki_4_ma" (tools/buildings/fittings.py:
## drawer, leaf), p / m = front w stronę +Z / -Z, a / b = zawias przy mniejszym / większym x. "Miejsce_<nazwa>" to punkt,
## w którym leży znalezisko.
##
## Części nie mają kolizji - liczy je promień (pick). Stan (maska otwartych) trzyma host. W środku mogą leżeć drobiazgi
## klienta (LootCatalog, pole "in"): zamknięte są schowane, otwarte da się wziąć. Mebel wzięty w ręce sam się zamyka,
## a przechylony otwiera się z hukiem i gubi zawartość.

const SLIDE: float = 0.70           ## jaka część głębokości szuflady wyjeżdża
const SWING: float = 1.95           ## [rad] kąt otwartych drzwiczek
const TIME: float = 0.38
const TILT: float = 0.55            ## kosinus przechyłu, od którego wszystko się wysypuje
const OPEN_SOUND: AudioStream = preload("res://assets/audio/doors/wood_open.wav")
const CLOSE_SOUND: AudioStream = preload("res://assets/audio/doors/wood_close.wav")

## Modele mebli z ruchomymi częściami -> ile ich jest (losowanie zleceń nie wczytuje modeli). Pilnuje tego storage_check.
const MODELS: Dictionary = {"komoda_szuflady": 4, "szafka_nocna": 2, "toaletka": 3, "sekretarzyk": 6, "toaletka_gwiazdy": 4,
		"biurko_prezesa": 6, "szafa_dwudrzwiowa": 3, "szafka_rtv_debowa": 2, "witryna": 2, "lodowka_retro": 2, "kredens": 6,
		"mebloscianka": 7}

class Part:
	var node: Node3D
	var drawer: bool
	var out: Vector3                ## w którą stronę front (w układzie modelu)
	var hinge: Vector3
	var turn: float                 ## znak obrotu drzwiczek
	var depth: float
	var box: AABB                   ## sam front, w układzie części
	var spot: Vector3               ## miejsce na znalezisko (układ modelu, zamknięte)
	var k: float = 0.0              ## 0 zamknięte, 1 otwarte

var parts: Array[Part] = []
var mask: int = 0
var aimed: int = -1
## Mebel, do którego to należy (null = zabudowa kuchni).
var body: Grabbable
var _model: Node3D
var _closing: float = 0.0
var _sound: AudioStreamPlayer3D


## Dokłada otwieranie do modelu, jeśli ma ruchome części.
static func attach(owner_node: Node3D, model: Node3D) -> Storage:
	var found: Array[Part] = []
	for node: Node in model.get_children():
		var bits: PackedStringArray = String(node.name).split("_")
		if not node is MeshInstance3D or bits.size() != 3 or not bits[0] in ["Szuflada", "Drzwiczki"]:
			continue
		var p := Part.new()
		p.node = node
		p.drawer = bits[0] == "Szuflada"
		p.out = Vector3.BACK if bits[2].begins_with("p") else Vector3.FORWARD
		var a: AABB = (node as MeshInstance3D).get_aabb()
		p.depth = a.size.z
		var thick: float = minf(a.size.z, 0.05)
		p.box = AABB(Vector3(a.position.x, a.position.y, a.end.z - thick if p.out.z > 0.0 else a.position.z), Vector3(a.size.x, a.size.y, thick))
		if not p.drawer:
			var low: bool = bits[2].ends_with("a")
			p.hinge = Vector3(a.position.x if low else a.end.x, 0.0, p.box.get_center().z)
			p.turn = (-1.0 if low else 1.0) * p.out.z
		var at := model.get_node_or_null("Miejsce_" + String(node.name)) as Node3D
		p.spot = at.position if at != null else a.get_center()
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		found.append(p)
	if found.is_empty():
		return null
	var st := Storage.new()
	st.name = "Storage"
	st.parts = found
	st.body = owner_node as Grabbable
	st._model = model
	owner_node.add_child(st)
	return st


func _ready() -> void:
	add_to_group("storages")
	set_physics_process(body != null)
	set_process(false)


func is_open(i: int) -> bool:
	return mask & (1 << i) != 0


# --- Celowanie ---------------------------------------------------------------------------------------

## Część, na którą trafia promień: {part, dist} albo {}.
func pick(from: Vector3, dir: Vector3, reach: float) -> Dictionary:
	var best: Dictionary = {}
	for i in parts.size():
		var p: Part = parts[i]
		var inv: Transform3D = p.node.global_transform.affine_inverse()
		var hit: Variant = p.box.intersects_ray(inv * from, inv.basis * dir)
		if hit == null:
			continue
		var d: float = from.distance_to(p.node.global_transform * (hit as Vector3))
		if d <= reach and (best.is_empty() or d < float(best["dist"])):
			best = {"part": i, "dist": d}
	return best


## Najbliższa część przed `limit` metrami (coś innego zasłania dalej). `limit` ma zapas na grubość frontu.
static func aim(tree: SceneTree, from: Vector3, dir: Vector3, reach: float, limit: float) -> Storage:
	var best: Storage = null
	var near: float = minf(reach, limit + 0.07)
	for node: Node in tree.get_nodes_in_group("storages"):
		var st := node as Storage
		if not st.is_visible_in_tree() or st.global_position.distance_to(from) > (4.5 if st.body != null else 40.0):
			continue
		if st.body != null and (st.body.holder_count > 0 or st.body.carrier != null):
			continue
		var hit: Dictionary = st.pick(from, dir, near)
		if not hit.is_empty():
			near = hit["dist"]
			st.aimed = hit["part"]
			best = st
	return best


## Znalezisko w otwartej szufladzie na drodze promienia (mebel ma pełną kolizję, więc zwykły promień by go nie widział).
static func item_on_ray(tree: SceneTree, from: Vector3, dir: Vector3, reach: float) -> Grabbable:
	var best: Grabbable = null
	var near: float = reach
	for node: Node in tree.get_nodes_in_group("stowed"):
		var it := node as Grabbable
		if it.stowed == null or not it.visible or it.global_position.distance_to(from) > reach + 0.5:
			continue
		var inv: Transform3D = it.global_transform.affine_inverse()
		var hit: Variant = AABB(-it.size * 0.5, it.size).grow(0.03).intersects_ray(inv * from, inv.basis * dir)
		if hit == null or from.distance_to(it.global_transform * (hit as Vector3)) >= near:
			continue
		var d: float = from.distance_to(it.global_transform * (hit as Vector3))
		var p: Part = it.stowed.parts[it.stow_part]       # front szuflady zasłania: celowanie w niego ją zamyka
		var inv_p: Transform3D = p.node.global_transform.affine_inverse()
		var wall: Variant = p.box.grow(-0.004).intersects_ray(inv_p * from, inv_p.basis * dir)
		if wall == null or from.distance_to(p.node.global_transform * (wall as Vector3)) > from.distance_to(it.global_position):
			near = d
			best = it
	return best


# --- E ------------------------------------------------------------------------------------------------

func interact_text() -> String:
	if aimed < 0 or aimed >= parts.size():
		return ""
	var what: String = "szufladę" if parts[aimed].drawer else "drzwiczki"
	return ("Zamknij " if is_open(aimed) else "Otwórz ") + what


func interact() -> void:
	if aimed < 0:
		return
	if multiplayer.is_server():
		_server_toggle(aimed)
	else:
		_rpc_toggle.rpc_id(1, aimed)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_toggle(i: int) -> void:
	if multiplayer.is_server():
		_server_toggle(i)


func _server_toggle(i: int) -> void:
	if i >= 0 and i < parts.size() and (body == null or body.holder_count == 0):
		server_set(mask ^ (1 << i))


func server_set(new_mask: int) -> void:
	if new_mask == mask:
		return
	WorldGenerator.tell_crew(self, &"_rpc_mask", [new_mask])


## Host: gość dopiero teraz ma tę szafkę u siebie.
func catch_up(peer: int) -> void:
	if mask != 0:
		_rpc_mask.rpc_id(peer, mask)


@rpc("authority", "call_local", "reliable")
func _rpc_mask(new_mask: int) -> void:
	var opened: bool = new_mask & ~mask != 0
	var which: int = new_mask ^ mask
	mask = new_mask
	set_process(true)
	for i in parts.size():
		if which & (1 << i):
			_play(OPEN_SOUND if opened else CLOSE_SOUND, parts[i])
			break


func _play(stream: AudioStream, p: Part) -> void:
	if _sound == null:
		_sound = AudioStreamPlayer3D.new()
		_sound.unit_size = 3.0
		_sound.max_distance = 18.0
		_sound.volume_db = -9.0
		add_child(_sound)
	_sound.stream = stream
	_sound.pitch_scale = 1.35 if p.drawer else 1.2
	_sound.global_position = _model.global_transform * p.spot
	_sound.play()


# --- Ruch ---------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var busy: bool = false
	for i in parts.size():
		var want: float = 1.0 if is_open(i) else 0.0
		if parts[i].k != want:
			parts[i].k = move_toward(parts[i].k, want, delta / TIME)
			busy = busy or parts[i].k != want
			_pose(parts[i])
	set_process(busy)


func _pose(p: Part) -> void:
	var e: float = 1.0 - pow(1.0 - p.k, 3.0)
	if p.drawer:
		p.node.position = p.out * p.depth * SLIDE * e
	else:
		var turn := Basis(Vector3.UP, p.turn * SWING * e)
		p.node.transform = Transform3D(turn, p.hinge - turn * p.hinge)


## Gdzie leży znalezisko w części `i` (podstawa rzeczy, układ świata). `forward` - wysunięte przed mebel.
func spot(i: int, forward: float = 0.0) -> Transform3D:
	var p: Part = parts[i]
	var at: Vector3 = p.spot + (p.node.position if p.drawer else Vector3.ZERO) + p.out * forward
	var t: Transform3D = _model.global_transform
	return Transform3D(t.basis.orthonormalized(), t * at)


## Tylko mebel: w rękach zamyka się sam, przechylony wysypuje zawartość.
func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var held: bool = body.holder_count > 0 or body.carrier != null
	if held and body.global_basis.y.y < TILT:
		_closing = 0.0
		server_set((1 << parts.size()) - 1)
		for node: Node in get_tree().get_nodes_in_group("stowed"):
			var it := node as Grabbable
			if it.stowed == self and parts[it.stow_part].k > 0.6:
				it.server_unstow()
	elif held and mask != 0:
		_closing += delta
		if _closing > 0.35:
			server_set(0)
	else:
		_closing = 0.0
