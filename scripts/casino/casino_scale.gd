class_name CasinoScale
extends Area3D
## Waga na meble przy kasie: postaw rzecz klienta i puść, a staje się żetonem MEBEL ([5] przy każdej grze). Zero = środek platformy na podłodze.
##
## Host pilnuje, co stoi na platformie, i mówi o tym puli (CasinoBank.server_put_item). Póki nikt o mebel nie gra, można go zdjąć;
## w trakcie rundy jest zastawiony (Grabbable.pledged). Wygrana: zostaje na wadze. Przegrana: klapy się otwierają i spada do piwnicy.

const PLATE := Vector2(1.70, 1.30)
const SETTLE: float = 0.7                ## tyle ma spokojnie postać, zanim kasa go przyjmie [s]
const LEAST: int = 10                    ## tańszych rzeczy kasa nie bierze [zł]
const DIAL := Vector3(0, 2.02, -0.86)    ## tarcza na ścianie, w układzie wagi
const FALL: float = 1.3

var bank: CasinoBank
var decor: CasinoDecor
var on: Grabbable                        ## host: rzecz zastawiona u kasjerki
var _still: float = 0.0
var _dear: Grabbable                     ## host: ten jest za drogi, kasjerka już to powiedziała
var _no: float = 0.0                     ## tyle jeszcze świeci „ZA DROGI” [s]
var _next: float = 0.0
var _seen: Grabbable                     ## co właśnie stoi (host)
var _flaps: Array[Node3D] = []
var _needle: Node3D
var _name: Label3D
var _sum: Label3D
var _shown: float = 0.0
var _open: float = -1.0                  ## ile trwa zapadnia (-1 = zamknięta)
var _drop: Node3D
var _drop_from: Transform3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4 | Grabbable.CARRIED_LAYER
	monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PLATE.x + 0.5, 2.0, PLATE.y + 0.5)
	cs.shape = box
	cs.position.y = 1.02
	add_child(cs)
	var body := StaticBody3D.new()
	body.name = "Platforma"
	var plate := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(PLATE.x + 0.14, 0.09, PLATE.y + 0.14)
	plate.shape = slab
	plate.position.y = 0.0
	body.add_child(plate)
	add_child(body)
	_model("rek_kas_waga", self)
	for s: float in [-1.0, 1.0]:                 # dwie klapy na zawiasach przy bokach
		var hinge := Node3D.new()
		add_child(hinge)
		hinge.position = Vector3(s * PLATE.x * 0.5, 0.036, 0)
		if s < 0.0:
			_model("rek_kas_waga_klapa", hinge)
		else:
			_model("rek_kas_waga_klapa", hinge).rotation.y = PI
		_flaps.append(hinge)
	var dial: Node3D = _model("rek_kas_waga_tarcza", self)
	dial.position = DIAL
	_needle = _model("rek_kas_waga_wskazowka", dial)
	_needle.position = Vector3(0, 0, 0.050)
	_name = _text(dial, 50, Vector3(0, -0.475, 0.070), Color("f6e6c4"))
	_sum = _text(dial, 76, Vector3(0, -0.560, 0.070), Color("ffcf5a"))
	bank.changed.connect(_refresh)
	bank.item_done.connect(_on_done)
	_refresh()


func _model(id: String, parent: Node3D) -> Node3D:
	var n: Node3D = (load(CasinoDecor.MODELS % id) as PackedScene).instantiate()
	parent.add_child(n)
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _text(parent: Node3D, px: int, at: Vector3, color: Color) -> Label3D:
	var l := Label3D.new()
	l.font = load("res://assets/ui/fonts/terminal.ttf")
	l.font_size = px
	l.pixel_size = 0.0018
	l.modulate = color
	l.outline_size = 0
	l.shaded = false
	parent.add_child(l)
	l.position = at
	return l


# --- Host -----------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	var step: float = 0.15 - _next
	_next = 0.15
	if not multiplayer.is_server():
		return
	if on != null:
		_watch()
		return
	var best: Grabbable = _candidate()
	if best == null:
		_dear = null
	if best == null or best != _seen:
		_seen = best
		_still = 0.0
		return
	_still += step
	if _still >= SETTLE and bank.item.is_empty():
		if roundi(best.value) > bank.item_max():
			if _dear != best:
				_dear = best
				_refuse.rpc()
				if decor != null:
					decor.cashier(CasinoLines.SCALE_DEAR, {"mebel": best.item_name, "kwota": CasinoCatalog.money(roundi(best.value)), "max": CasinoCatalog.money(bank.item_max())}, best.last_holder_id)
			return
		_take(best)


## Mebel, który stoi sam na środku platformy i ma jakąś wartość.
func _candidate() -> Grabbable:
	var best: Grabbable = null
	for b: Node3D in get_overlapping_bodies():
		var it := b as Grabbable
		if it == null or not _fits(it) or it.linear_velocity.length() > 0.2:
			continue
		if best == null or it.value > best.value:
			best = it
	return best


func _fits(it: Grabbable) -> bool:
	if it._destroyed or it.gear != null or it.holder_count > 0 or it.carrier != null or it.pocket_of != 0 or roundi(it.value) < LEAST:
		return false
	var at: Vector3 = to_local(it.global_position)
	return absf(at.x) < PLATE.x * 0.5 and absf(at.z) < PLATE.y * 0.5


func _take(it: Grabbable) -> void:
	if not bank.server_put_item(it.item_name, it.model.resource_path if it.model != null else "", roundi(it.value)):
		return
	on = it
	if decor != null:
		decor.cashier(CasinoLines.SCALE_PUT, _more(it.item_name, roundi(it.value)), it.last_holder_id)
	_ring.rpc(true)


## Zastawiona rzecz: blokada na czas rundy, zwrot, gdy ktoś ją zdejmie.
func _watch() -> void:
	if not is_instance_valid(on) or on._destroyed:
		on = null
		bank.server_take_item_back()
		return
	var busy: bool = not bank.item.is_empty() and int(bank.item["peer"]) != 0
	on.set_pledged(busy)
	if busy:
		return
	if not _fits(on) or bank.item.is_empty() or int(bank.item["value"]) != roundi(on.value):
		var it: Grabbable = on
		on = null
		_seen = null
		bank.server_take_item_back()
		if decor != null and it.holder_count > 0:
			decor.cashier(CasinoLines.SCALE_BACK, _more(it.item_name, 0))
		_ring.rpc(false)


func _on_done(what: Dictionary, kept: bool) -> void:
	if not multiplayer.is_server() or on == null or kept:
		return
	var it: Grabbable = on
	on = null
	_seen = null
	if not is_instance_valid(it):
		return
	_fall.rpc(String(what.get("model", "")), it.global_transform, it.model_scale)
	it.server_forfeit(int(what.get("peer", 0)))
	if decor != null:
		decor.cashier(CasinoLines.SCALE_LOST, _more(it.item_name, 0))


static func _more(name_: String, value: int) -> Dictionary:
	return {"mebel": name_, "kwota": CasinoCatalog.money(value)}


# --- U wszystkich ---------------------------------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _ring(put: bool) -> void:
	GearFx.sound(get_tree(), CasinoDecor.SOUNDS % ("ding" if put else "stuk"), global_position + Vector3.UP, -6.0, 1.0, 16.0)


@rpc("authority", "call_local", "reliable")
func _fall(model: String, at: Transform3D, k: float) -> void:
	_open = 0.0
	GearFx.sound(get_tree(), CasinoDecor.SOUNDS % "klapy", global_position, -2.0, 0.9, 20.0)
	var scene: PackedScene = CasinoBank.item_model({"model": model})
	if _drop != null:
		_drop.queue_free()
		_drop = null
	if scene == null:
		return
	_drop = Node3D.new()
	add_child(_drop)
	var m: Node3D = scene.instantiate()
	_drop.add_child(m)
	m.scale = Vector3.ONE * k
	m.position = -ItemCatalog.mesh_bounds(_drop, _drop).get_center()
	_drop.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	_drop_from = _drop.transform


## Za drogi: tarcza dobija do końca i mówi, ile najwyżej.
@rpc("authority", "call_local", "reliable")
func _refuse() -> void:
	_no = 6.0
	GearFx.sound(get_tree(), CasinoDecor.SOUNDS % "przegrana", global_position + Vector3.UP, -8.0, 1.0, 14.0)
	_refresh()


func _refresh() -> void:
	if _no > 0.0 and bank.item.is_empty():
		_name.text = "TOO PRICEY"
		_sum.text = "up to $%s" % CasinoCatalog.money(bank.item_max())
		_name.pixel_size = 0.0018
		return
	var it: Dictionary = bank.item
	_name.text = "PUT FURNITURE HERE" if it.is_empty() else String(it["name"]).to_upper()
	_sum.text = "and bet it" if it.is_empty() else ("IN PLAY" if int(it["peer"]) != 0 else "$%s" % CasinoCatalog.money(int(it["value"])))
	_name.pixel_size = 0.0018 * minf(1.0, 13.0 / maxf(_name.text.length(), 1.0))


func _process(delta: float) -> void:
	if _no > 0.0:
		_no -= delta
		if _no <= 0.0:
			_refresh()
	var want: float = clampf(float(bank.item.get("value", 0)) / maxf(bank.item_max(), 1.0), 0.0, 1.0) if _no <= 0.0 or not bank.item.is_empty() else 1.0
	_shown = lerpf(_shown, want, 1.0 - exp(-5.0 * delta))
	var shake: float = 0.02 * sin(Time.get_ticks_msec() * 0.031) if absf(_shown - want) > 0.01 else 0.0
	_needle.rotation.z = deg_to_rad(130.0 - 260.0 * (_shown + shake))
	if _open < 0.0:
		return
	_open += delta
	var gap: float = smoothstep(0.0, 0.22, _open) * (1.0 - smoothstep(FALL + 0.3, FALL + 0.9, _open))
	_flaps[0].rotation.z = -1.45 * gap
	_flaps[1].rotation.z = 1.45 * gap
	if _drop != null:
		var t: float = maxf(_open - 0.12, 0.0)
		_drop.position = _drop_from.origin + Vector3.DOWN * 4.9 * t * t
		_drop.rotation = _drop_from.basis.get_euler() + Vector3(0.5, 0.0, 0.8) * t
		if _drop.position.y < -2.6:
			GearFx.sound(get_tree(), CasinoDecor.SOUNDS % "huk", global_position + Vector3.DOWN * 3.0, -2.0, 0.85, 22.0)
			_drop.queue_free()
			_drop = null
	if _open > FALL + 1.0:
		_open = -1.0
		_flaps[0].rotation.z = 0.0
		_flaps[1].rotation.z = 0.0
