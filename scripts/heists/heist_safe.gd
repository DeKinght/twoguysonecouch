class_name HeistSafe
extends StaticBody3D
## Sejf w okradanym domu. Dwie drogi: na słuch (pięć zapadek na refleks, cicho, ale jedna pomyłka cofa) albo wiertarka: wierci sama
## przez DRILL_TIME, tylko hałasuje i co jakiś czas się zacina - ktoś musi wrócić i ją kopnąć.
## W środku Storage z jedną parą drzwiczek; drobiazgi (LootCatalog, on = HeistCatalog.SAFE) leżą w nim jak w szufladzie.

const MODEL: String = "res://assets/models/wlamanie/sejf_domowy.glb"
const DRILL_TIME: float = 32.0
const DRILL_NOISE: float = 0.045

var session: HeistSession:
	get:
		return HeistSession.live
var locked: bool = true
var drill: float = -1.0               ## postęp wiercenia [s], -1 = brak wiertarki
var jammed: bool = false
var store: Storage
var _jams: Array[float] = []
var _tick: float = 0.0
var _drill_node: Node3D
var _loop: AudioStreamPlayer3D
var _bar: Label3D


## Stawia sejf w domu z kontraktu (przed drobiazgami, które mają w nim leżeć).
static func place(house: JobHouse, job: Dictionary) -> void:
	var at: Array = HeistCatalog.target(job).get("safe", [])
	if at.is_empty():
		return
	var s := HeistSafe.new()
	s.name = "Sejf"
	house.add_child(s)
	s.position = Vector3(at[0], at[1], at[2])
	s.rotation.y = deg_to_rad(at[3])


func _ready() -> void:
	collision_layer = 1 | Door.INTERACT_LAYER
	collision_mask = 0
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	var box: AABB = GearFx.mesh_bounds(model)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x, box.size.y, 0.40)
	cs.shape = shape
	cs.position = Vector3(0, box.size.y * 0.5, 0)
	add_child(cs)
	add_to_group("gear_mounts")
	store = Storage.attach(self, model)
	store.remove_from_group("storages")
	_bar = Label3D.new()
	_bar.font_size = 40
	_bar.outline_size = 14
	_bar.pixel_size = 0.0035
	_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bar.no_depth_test = true
	_bar.position = Vector3(0, box.size.y + 0.22, 0.2)
	_bar.visible = false
	add_child(_bar)


func interact_text() -> String:
	if not locked:
		store.aimed = 0
		return store.interact_text()
	if drill >= 0.0:
		return "Kopnij wiertarkę!" if jammed else "Wierci... %d%%" % roundi(drill / DRILL_TIME * 100.0)
	var me := Net.get_player(multiplayer.get_unique_id())
	return "Załóż wiertarkę" if me != null and me.gear.has("safe_drill") else "Posłuchaj zapadek"


func interact() -> void:
	var me := Net.get_player(multiplayer.get_unique_id())
	if me == null:
		return
	if not locked:
		store.aimed = 0
		store.interact()
	elif drill >= 0.0:
		if jammed:
			session.request("safe", get_path(), ["kick"])
	elif me.gear.has("safe_drill"):
		session.request("safe", get_path(), ["drill"])
	else:
		session.work.start("safe", self)


func server_use(who: Player, how: String) -> void:
	match how:
		"ear":
			if locked:
				_server_unlock()
		"drill":
			if locked and drill < 0.0 and who.gear.server_remove_id("safe_drill"):
				_jams = [randf_range(5.0, 11.0), randf_range(17.0, 25.0)]
				_share("_rpc_drill", [0.0, false])
		"kick":
			if jammed:
				_share("_rpc_drill", [drill, false])
				HeistSession.noise(global_position, 0.08, "kopniak w wiertarkę")


func _physics_process(delta: float) -> void:
	if drill < 0.0 or not locked:
		return
	if not jammed:
		drill += delta
		if _drill_node != null:
			_drill_node.position.x = sin(Time.get_ticks_msec() * 0.09) * 0.003
	_bar.text = "ZACIĘŁA SIĘ!" if jammed else "%d%%" % roundi(minf(drill / DRILL_TIME, 1.0) * 100.0)
	_bar.modulate = Color(1.0, 0.4, 0.3) if jammed else Color(1.0, 0.9, 0.5)
	if not multiplayer.is_server():
		return
	_tick -= delta
	if _tick <= 0.0 and not jammed:
		_tick = 0.6
		HeistSession.noise(global_position, DRILL_NOISE, "wiertarka")
	if not jammed and not _jams.is_empty() and drill >= _jams[0]:
		_jams.pop_front()
		_share("_rpc_drill", [drill, true])
		session.alert_all("Wiertarka się zacięła!", "CartoonYellow")
	elif drill >= DRILL_TIME:
		_server_unlock()


## Host: sejf otwarty. Założona wiertarka odpada na podłogę, także gdy ktoś był szybszy od niej i otworzył go na słuch.
func _server_unlock() -> void:
	var drilling: bool = drill >= 0.0
	_share("_rpc_open", [])
	var gear := GearWorld.of(get_tree())
	if drilling and gear != null:
		gear.server_spawn({"id": "safe_drill", "uses": 0}, Transform3D(global_basis, to_global(Vector3(0, 0.35, 0.65))))


## Sprzęt ekipy przyczepiony do sejfu (GearWorld: spis i zwrot po robocie).
func mounted_gear() -> Dictionary:
	return {"id": "safe_drill", "uses": 0} if drill >= 0.0 else {}


@rpc("authority", "call_local", "reliable")
func _rpc_drill(at: float, stuck: bool) -> void:
	drill = at
	jammed = stuck
	_bar.visible = true
	if _drill_node == null:
		_drill_node = Node3D.new()
		add_child(_drill_node)
		var m: Node3D = GearCatalog.scene("wiertarka").instantiate()
		_drill_node.add_child(m)
		m.position = Vector3(0.0, 0.16, 0.42)
		m.rotation.y = PI
		_loop = GearFx.loop("res://assets/audio/wlamanie/wiertarka.wav", 0.0, 22.0)
		add_child(_loop)
	if stuck:
		_loop.stop()
		GearFx.sound(get_tree(), "bonk", global_position, 0.0)
	elif not _loop.playing:
		_loop.play()


@rpc("authority", "call_local", "reliable")
func _rpc_open() -> void:
	locked = false
	drill = -1.0
	_bar.visible = false
	if _drill_node != null:
		_drill_node.queue_free()
		_drill_node = null
		_loop.stop()
	store.add_to_group("storages")
	GearFx.sound(get_tree(), "res://assets/audio/wlamanie/sejf.wav", global_position, 0.0)
	GearFx.word(get_tree(), "KLIK!", global_position + Vector3.UP * 0.7, Color(1.0, 0.85, 0.3))
	if multiplayer.is_server():
		store.server_set(1)


func _share(method: String, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv("rpc", [method] + args)
