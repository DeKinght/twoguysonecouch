class_name GearProp
extends StaticBody3D
## Rozstawiony sprzęt: materac, rampa, trampolina, tarcza, dołek, winda okienna, plama smaru, poduszka pierdziuszka.
## Stawia go GearWorld u każdego gracza z tych samych liczb, stan prowadzi host.

const MATTRESS_MASS: float = 60.0
const HOIST_LIMIT: float = 200.0
const HOIST_LOW: float = 0.115
const HOIST_HIGH: float = 2.95
const HOIST_SPEED: float = 0.45
const GREASE_TIME: float = 60.0
const MODELS: Dictionary = {"materac": "materac", "rampa": "rampa", "trampolina": "trampolina", "tarcza": "tarcza",
		"dolek": "minigolf_dolek", "winda": "winda_rama", "smar": "smar_plama", "poduszka": "poduszka_pierdziuszka"}

var kind: String = ""
var data: Dictionary = {}
var left: float = -1.0
var score: int = 0
var crank: float = 0.0
var height: float = HOIST_LOW
var platform: AnimatableBody3D

var _visual: Node3D
var _label: Label3D
var _area: Area3D
var _quiet: float = 0.0
var _bounce: Dictionary = {}         ## Grabbable -> prędkość odbicia (po klatce fizyki)
var _wobble: float = 0.0
var _ratchet: AudioStreamPlayer3D
var _slick: Dictionary = {}          ## Grabbable -> jego zwykły materiał


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("gear_props")
	_visual = GearCatalog.scene(MODELS[kind]).instantiate()
	add_child(_visual)
	match kind:
		"smar":
			collision_layer = 0
			_visual.scale = Vector3.ONE * 0.86
			_grease()
		"poduszka":
			collision_layer = Door.INTERACT_LAYER
			_hull(_visual)
			_area = _zone(Vector3(0.36, 0.25, 0.42), Vector3(0, 0.12, 0), Player.PLAYERS_LAYER | 4)
			_area.body_entered.connect(_pressed)
		"materac":
			var box: AABB = GearCatalog.bounds("materac")
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(box.size.x - 0.08, box.size.y - 0.12, box.size.z - 0.08)
			cs.shape = shape
			cs.position = Vector3(box.get_center().x, shape.size.y * 0.5, box.get_center().z)
			add_child(cs)
			_tag(Vector3(0, 0.95, 0))
			_visual.scale = Vector3(1.0, 0.05, 1.0)
			create_tween().tween_property(_visual, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		"winda":
			_hull(_visual)
			platform = AnimatableBody3D.new()
			platform.sync_to_physics = false
			platform.collision_layer = 1
			platform.collision_mask = 0
			platform.position.y = height
			var top: Node3D = GearCatalog.scene("winda_platforma").instantiate()
			platform.add_child(top)
			for piece: CollisionShape3D in GearFx.hulls(top, GearCatalog.scene("winda_platforma")):
				platform.add_child(piece)
			add_child(platform)
			_area = Area3D.new()
			_area.collision_layer = 0
			_area.collision_mask = 4
			_area.monitorable = false
			var load_shape := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(0.8, 1.6, 0.8)
			load_shape.shape = b
			load_shape.position = Vector3(0, 0.95, 0)
			_area.add_child(load_shape)
			platform.add_child(_area)
		_:
			_hull(_visual)
			if kind == "rampa":  # gładki pomost nad szczelinami w blasze
				var deck := CollisionShape3D.new()
				var plank := BoxShape3D.new()
				plank.size = Vector3(0.82, 0.04, 2.27)
				deck.shape = plank
				deck.transform = Transform3D(Basis(Vector3.RIGHT, atan2(0.576, 2.15)), Vector3(0, 0.334, -0.03))
				add_child(deck)
			if kind == "trampolina":  # równa mata (bryły modelu mają tu dziurę - tools/preview/static_shapes.gd)
				var mat := CollisionShape3D.new()
				var disc := CylinderShape3D.new()
				disc.radius = 0.83
				disc.height = 0.14
				mat.shape = disc
				mat.position.y = 0.431 - disc.height * 0.5
				add_child(mat)
			if kind == "tarcza":
				_tag(Vector3(0, 1.15, 0))
			elif kind == "dolek":
				_tag(Vector3(0, 0.72, 0))
	_refresh_tag()


func _hull(root: Node3D) -> void:
	for piece: CollisionShape3D in GearFx.hulls(root, GearCatalog.scene(MODELS[kind])):
		add_child(piece)


func _zone(size: Vector3, at: Vector3, mask: int) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = mask
	a.monitorable = false
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = at
	a.add_child(cs)
	add_child(a)
	return a


func _tag(at: Vector3) -> void:
	_label = Label3D.new()
	_label.font = UITheme.hud_font(900)
	_label.font_size = 64
	_label.outline_size = 20
	_label.pixel_size = 0.0028
	_label.outline_modulate = UITheme.INK
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = at
	_label.visibility_range_end = 12.0
	add_child(_label)


func _refresh_tag() -> void:
	if _label == null:
		return
	match kind:
		"materac":
			_label.text = "%d" % int(data.get("uses", 0))
			_label.modulate = Color("7ae0ff") if int(data.get("uses", 0)) > 1 else Color("ff5a3c")
		"tarcza":
			_label.text = "%d pkt" % score if score > 0 else ""
		"dolek":
			_label.text = String(data.get("text", ""))


# --- E ---------------------------------------------------------------------------------------------------

func interact_text() -> String:
	match kind:
		"materac":
			return "Deflate and roll up"
		"rampa":
			return "Fold the ramp"
		"trampolina":
			return "Take the trampoline"
		"tarcza":
			return "Put the target away"
		"dolek":
			return "Take the hole"
		"winda":
			var low: String = "pack up the hoist" if height <= HOIST_LOW + 0.01 else "down"
			return "hold: up   [%s] hold: %s" % [Settings.event_text("rotate"), low]
	return ""


func interact() -> void:
	if kind != "winda":  # windę kręci GearHands (trzymany klawisz)
		GearWorld.of(get_tree()).request("fold", [String(name)])


# --- Co chwilę --------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_quiet = maxf(_quiet - delta, 0.0)
	if left > 0.0:
		left -= delta
		if left <= 3.0:
			_visual.scale = Vector3.ONE * 0.86 * clampf(left / 3.0, 0.05, 1.0)
		if left <= 0.0 and multiplayer.is_server():
			GearWorld.of(get_tree()).server_unprop(self, false)
	if _wobble > 0.0 and kind != "smar":
		_wobble = maxf(_wobble - delta * 2.2, 0.0)
		var k: float = sin(_wobble * 22.0) * _wobble * 0.16
		_visual.scale = Vector3(1.0 + k * 0.3, 1.0 - k, 1.0 + k * 0.3)
	if kind == "winda":
		_ride(delta)
	if not multiplayer.is_server():
		return
	for it in _bounce:                        # bez typu - zniszczona rzecz to zwolniony obiekt
		if is_instance_valid(it):
			_kick_up(it as Grabbable, _bounce[it])
	_bounce.clear()
	if kind == "dolek":
		_watch_ball()


func _ride(delta: float) -> void:
	var before: float = height
	height = clampf(height + crank * HOIST_SPEED * delta, HOIST_LOW, HOIST_HIGH)
	platform.position.y = height
	platform.constant_linear_velocity = Vector3.UP * (height - before) / maxf(delta, 0.0001)
	var moving: bool = height != before
	if moving and _ratchet == null:
		_ratchet = GearFx.loop("korba", -4.0, 25.0)
		platform.add_child(_ratchet)
		_ratchet.play()
	elif not moving and _ratchet != null:
		_ratchet.queue_free()
		_ratchet = null
	if moving and multiplayer.is_server():
		for body: Node3D in _area.get_overlapping_bodies():
			if body is Grabbable:
				(body as Grabbable).sleeping = false
		if crank > 0.0 and load_mass() > HOIST_LIMIT:
			GearWorld.of(get_tree()).tell("crank", [String(name), 0.0, height])
			GearWorld.of(get_tree()).tell("word", ["TOO HEAVY", global_position + Vector3.UP * 1.6, Color("ff5a3c")])


func load_mass() -> float:
	var sum: float = 0.0
	for body: Node3D in _area.get_overlapping_bodies():
		if body is Grabbable:
			sum += (body as Grabbable).mass
	return sum


# --- Lądowania ---------------------------------------------------------------------------------------------

## Host (Grabbable._integrate_forces): rzecz dotyka tego sprzętu. true = lądowanie jest miękkie i nie szkodzi.
func softens(item: Grabbable, speed: Vector3) -> bool:
	if kind == "trampolina":
		if speed.y < -1.2:
			_bounce[item] = clampf(-speed.y * 0.88 + 0.7, 2.0, 11.0)
		return true
	if kind != "materac":
		return false
	if item.mass > MATTRESS_MASS:
		if speed.y < -2.0:
			_land.call_deferred(99)
		return false
	if speed.y < -3.0:
		_land.call_deferred(1)
	return true


func _kick_up(it: Grabbable, up: float) -> void:
	if it.freeze:
		return
	var dv := Vector3(0.0, up - it.linear_velocity.y, 0.0)
	it.linear_velocity += dv
	it.shoved(dv)
	it._no_hit_until = GearState.now() + 0.1
	if it._throw_by == 0 and it.last_holder_id != 0 and it.holders.is_empty() and up > 4.0:
		it._throw_by = it.last_holder_id   # lot z trampoliny też jest numerem
		it._throw_from = it.global_position
		it._throw_peak = it.global_position.y
		it._throw_t = 0.0
		it._throw_crew = 1
		it._throw_value = it.value
	if _quiet <= 0.0:
		_quiet = 0.15
		GearWorld.of(get_tree()).tell("wobble", [String(name)])


func _land(cost: int) -> void:
	if _quiet > 0.0 or is_queued_for_deletion():
		return
	_quiet = 0.6
	GearWorld.of(get_tree()).server_mattress(self, cost)


func wobble() -> void:
	_wobble = 1.0
	GearFx.sound(get_tree(), "boing" if kind == "trampolina" else "pisk_gumy", global_position, 0.0, randf_range(0.9, 1.12))


## Lokalny gracz spadł na ten sprzęt. Zwraca true, gdy nic mu się nie stało.
func player_landed(p: Player, vy: float) -> bool:
	if kind == "trampolina":
		if vy < -1.0 or Input.is_action_pressed("jump"):
			p.velocity.y = clampf(-vy * 0.9 + (3.2 if Input.is_action_pressed("jump") and not Settings.input_blocked() else 0.0), 3.0, 12.5)
			GearWorld.of(get_tree()).request("jumped", [String(name)])
		return true
	if kind == "materac":
		if vy < -5.0:
			p.velocity.y = 2.5
			GearWorld.of(get_tree()).request("jumped", [String(name)])
		return true
	return false


# --- Smar, poduszka, dołek, tarcza ---------------------------------------------------------------------------

func _grease() -> void:
	left = GREASE_TIME
	var zone := SlipZone.new()
	zone.size = Vector2(1.5, 1.4)
	zone.grip = 0.08
	zone.fall_speed = 3.0
	zone.fall_chance = 1.6
	add_child(zone)
	if not multiplayer.is_server():
		return
	_area = _zone(Vector3(1.5, 0.5, 1.4), Vector3(0, 0.2, 0), 4 | Pedestrian.CLIENT_LAYER | Pedestrian.LAYER)
	_area.body_entered.connect(func(b: Node3D) -> void:
		var it := b as Grabbable
		if it != null and not _slick.has(it):
			_slick[it] = it.physics_material_override
			var m := PhysicsMaterial.new()
			m.friction = 0.02
			it.physics_material_override = m
		elif b is Pedestrian:
			_trip(b as Pedestrian))
	_area.body_exited.connect(func(b: Node3D) -> void:
		var it := b as Grabbable
		if it != null and _slick.has(it):
			it.physics_material_override = _slick[it]
			_slick.erase(it))


func _exit_tree() -> void:
	for it in _slick:
		if is_instance_valid(it):
			(it as Grabbable).physics_material_override = _slick[it]
	_slick.clear()


func _trip(ped: Pedestrian) -> void:
	if not ped.is_standing() or ped.vel.length() < 0.35 or PedestrianManager.instance == null:
		return
	PedestrianManager.instance.knock.call_deferred(ped, ped.vel.normalized() * 1.6 + Vector3.UP * 0.8, 0.2, false)


func _pressed(_body: Node3D) -> void:
	if multiplayer.is_server() and _quiet <= 0.0:
		_quiet = 9.0
		GearWorld.of(get_tree()).server_fart(global_position, self)


func _watch_ball() -> void:
	for n: Node in get_tree().get_nodes_in_group("gear"):
		var ball := n as GearItem
		if ball == null or ball.id() != GearItem.BALL or ball._destroyed:
			continue
		var d: Vector3 = to_local(ball.global_position)
		if Vector2(d.x, d.z).length() < 0.052 and d.y < 0.05 and d.y > -0.1 and ball.linear_velocity.length() < 3.5:
			GearWorld.of(get_tree()).server_sunk(self, ball)


## Punkty za trafienie w tarczę: środek 10, dalej 5 i 2.
func points_at(at: Vector3) -> int:
	var box: AABB = GearCatalog.bounds("tarcza")
	var face := Vector2(0.0, box.end.y - 0.31)
	var p: Vector3 = to_local(at)
	var d: float = Vector2(p.x, p.y).distance_to(face)
	return 10 if d < 0.08 else (5 if d < 0.18 else (2 if d < 0.33 else 0))
