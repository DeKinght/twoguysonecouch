class_name GearState
extends Node3D
## Sprzęt przyczepiony do rzeczy (Grabbable): folia, taśma, klej, zdjęcie, rakieta, wózek albo deska pod spodem.
## Węzeł "Sprzet" powstaje u każdego gracza (GearWorld.tell), siły i szkody liczy tylko host.

const FOIL_HITS: int = 3
const FOIL_SOFT: float = 0.25
const TAPE_TEAR: float = 3.2          ## tyle m/s ponad próg zrywa taśmę
const TAPE_COST: float = 0.01
const GLUE_TIME: float = 20.0
const ROCKET_TIME: float = 3.0
const ROCKET_PUSH: float = 13.0       ## [m/s2]
const ROCKET_SPEED: float = 9.0
const CART_LIFT: float = 0.35         ## taka część ciężaru zostaje w rękach
const BOARD_FRICTION: float = 0.03
const CART_FRICTION: float = 0.05

var item: Grabbable
var foil: int = 0
var partner: Grabbable = null         ## druga rzecz sklejona taśmą
var _paired: bool = false             ## sklejona z drugą (`partner` usunięty z gry porównuje się już jak null)
var shut: bool = false                ## taśma trzyma klatkę / wieko
var dry_until: float = -1.0
var was_glued: bool = false
var photo: bool = false
var wheels: String = ""               ## "wozek" albo "deska"
var burn: float = 0.0
var whoopee: bool = false

var _foil_mat: ShaderMaterial
var _tape: Node3D
var _joint: Generic6DOFJoint3D
var _badge: Label3D
var _rocket: Node3D
var _heading: Vector3                 ## dokąd ciągnie rakieta (świat)
var _wheels_node: Node3D
var _wheel_shapes: Array[CollisionShape3D] = []
var _old_material: PhysicsMaterial
var _rng := RandomNumberGenerator.new()
var _held_once: bool = false


static func of(it: Grabbable, create: bool = false) -> GearState:
	if it == null or not is_instance_valid(it):
		return null
	if it.gear == null and create:
		var s := GearState.new()
		s.name = "Sprzet"
		s.item = it
		s.add_to_group("gear_state")
		it.gear = s
		it.add_child(s)
	return it.gear


## Przesunięcie zegara sprzętu (testy przewijają nim czas).
static var skew: float = 0.0


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0 + skew


func _physics_process(delta: float) -> void:
	if burn > 0.0:
		_burn(delta)
	if _badge != null:
		_badge.global_position = item.global_position + Vector3.UP * (item.top_height() - item.global_position.y + 0.25)
		_badge.text = "drying, %d s" % ceili(dry_until - now())
		if not drying():
			_badge.queue_free()
			_badge = null
			if multiplayer.is_server() and not item.start_frozen:
				item.freeze = false
	if _paired and not is_instance_valid(partner):   # druga rzecz zniszczona: pas taśmy nie zostaje w powietrzu
		untape(false)
	if multiplayer.is_server():
		if wheels == "wozek":
			_steady_cart()
		if whoopee:
			if item.holder_count > 0:
				_held_once = true
			elif _held_once and item.get_contact_count() > 0:
				_held_once = false
				GearWorld.of(get_tree()).tell("fart", [item.get_path()])


# --- Pytania z Grabbable / Grabber -----------------------------------------------------------------

func drying() -> bool:
	return now() < dry_until


## Ile kilogramów czuje niosący (razem z przyklejoną rzeczą, na wózku lżej).
func carry_mass() -> float:
	var m: float = item.mass + (partner.mass if partner != null and is_instance_valid(partner) else 0.0)
	if wheels == "wozek":
		return m * CART_LIFT * 0.7
	return m * 0.2 if wheels == "deska" else m


func rolls() -> bool:
	return wheels == "deska"


## Nowe uderzenie: jaką część szkody przepuszcza folia (zużywa jedną warstwę).
func absorb(excess: float) -> float:
	if partner != null or shut:
		if excess > TAPE_TEAR:
			GearWorld.of(get_tree()).server_tear.call_deferred(item)
	if foil <= 0:
		return 1.0
	foil -= 1
	GearWorld.of(get_tree()).tell.call_deferred("foil", [item.get_path(), foil, false])
	return FOIL_SOFT


# --- E na rzeczy -------------------------------------------------------------------------------------

func interact_text() -> String:
	if partner != null or shut:
		return "Rip off the tape"
	if wheels != "":
		return "Take the hand truck" if wheels == "wozek" else "Take the dolly"
	return ""


func interact() -> void:
	GearWorld.of(get_tree()).request("detach", [item.get_path()])


# --- Folia -------------------------------------------------------------------------------------------

func set_foil(left: int, fresh: bool) -> void:
	foil = left
	if _foil_mat == null and left > 0:
		_foil_mat = ShaderMaterial.new()
		_foil_mat.shader = preload("res://shaders/bubble_wrap.gdshader")
		if item._overlay != null:
			item._overlay.next_pass = _foil_mat
			item.update_cover()
		elif item._material != null:
			item._material.next_pass = _foil_mat
	if _foil_mat != null:
		_foil_mat.set_shader_parameter("left", float(left) / float(FOIL_HITS))
		if left <= 0:
			if item._overlay != null:
				item._overlay.next_pass = null
				item.update_cover()
			elif item._material != null:
				item._material.next_pass = null
			_foil_mat = null
	if not fresh:
		GearFx.sound(get_tree(), "folia_strzal", item.global_position, 0.0, _rng.randf_range(0.9, 1.15))
		GearFx.puff(get_tree(), item.global_position, Color(0.85, 0.94, 1.0), 14, 2.4, 0.02, 0.7, 4.0)


# --- Taśma -------------------------------------------------------------------------------------------

func tape_to(other: Grabbable) -> void:
	partner = other
	var os: GearState = GearState.of(other, true)
	os.partner = item
	_paired = true
	os._paired = true
	var rel: Transform3D = item.global_transform.affine_inverse() * other.global_transform
	var both: AABB = AABB(-item.size * 0.5, item.size).merge(rel * AABB(-other.size * 0.5, other.size))
	var way: Vector3 = rel.origin.abs()
	var u: int = way.max_axis_index()
	var up: Vector3 = (item.global_basis.inverse() * Vector3.UP).abs()
	up[u] = -1.0
	_tape = GearFx.band(both, u, up.max_axis_index())
	item.add_child(_tape)
	if multiplayer.is_server():
		_joint = Generic6DOFJoint3D.new()
		item.add_child(_joint)
		_joint.global_position = (item.global_position + other.global_position) * 0.5
		_joint.node_a = _joint.get_path_to(item)
		_joint.node_b = _joint.get_path_to(other)
		_joint.exclude_nodes_from_collision = true


func tape_shut() -> void:
	shut = true
	var box := AABB(-item.size * 0.5, item.size)
	_tape = Node3D.new()
	_tape.add_child(GearFx.band(box, 0, 1))
	_tape.add_child(GearFx.band(box, 2, 1))
	item.add_child(_tape)


func untape(loud: bool = true) -> void:
	var other: Grabbable = partner
	partner = null
	_paired = false
	shut = false
	for n: Node in [_tape, _joint]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_tape = null
	_joint = null
	if other != null and is_instance_valid(other) and other.gear != null and other.gear.partner == item:
		other.gear.untape(false)
	if loud:
		GearFx.sound(get_tree(), "tasma_zerwana", item.global_position)


# --- Klej --------------------------------------------------------------------------------------------

func glue() -> void:
	was_glued = true
	dry_until = now() + GLUE_TIME
	item._shown_value = -1.0
	if multiplayer.is_server() and _on_ground():
		item.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		item.freeze = true
	_badge = Label3D.new()
	_badge.font = UITheme.hud_font(800)
	_badge.font_size = 56
	_badge.outline_size = 18
	_badge.pixel_size = 0.0028
	_badge.modulate = Color("7ae0ff")
	_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge.top_level = true
	add_child(_badge)


## Czy pod rzeczą jest nieruchoma podłoga. W pace busa, na windzie albo na innej rzeczy schnie luzem: zamrożona trzymałaby auto w miejscu.
func _on_ground() -> bool:
	var q := PhysicsRayQueryParameters3D.create(item.global_position, item.global_position + Vector3.DOWN * (item.size.length() * 0.5 + 0.15), 1 | 4)
	q.exclude = [item.get_rid()]
	var under: Object = item.get_world_3d().direct_space_state.intersect_ray(q).get("collider")
	return under is StaticBody3D and not under is AnimatableBody3D and not item.is_in_cargo()


# --- Rakieta -----------------------------------------------------------------------------------------

## dir: kierunek w układzie rzeczy (leci razem z nią, gdy ta się obróci).
func ignite(dir: Vector3) -> void:
	if _rocket != null and is_instance_valid(_rocket):
		_rocket.queue_free()
	_heading = ((item.global_basis * dir) * Vector3(1, 0, 1)).normalized()
	burn = ROCKET_TIME
	_rocket = Node3D.new()
	item.add_child(_rocket)
	var model: Node3D = GearCatalog.scene("rakieta").instantiate()
	var box: AABB = GearCatalog.bounds("rakieta")
	_rocket.add_child(model)
	model.position = -box.get_center()
	var axis: int = dir.abs().max_axis_index()
	var back := Vector3.ZERO
	var up: Vector3 = item.global_basis.inverse() * Vector3.UP
	var high: int = up.abs().max_axis_index()
	back[high] = signf(up[high]) * (item.size[high] * 0.5 + box.size.y * 0.5)
	if high == axis:
		back = Vector3.ZERO
	# Dziób rakiety w +Z modelu.
	var fwd: Vector3 = dir.normalized()
	var top: Vector3 = up if absf(up.normalized().dot(fwd)) < 0.95 else Vector3.RIGHT
	_rocket.transform = Transform3D(Basis.looking_at(-fwd, top), back)
	var fire := GearFx.cloud(Color("ffb13a"), 60, 6.0, 0.05, 0.35, 0.0, Vector3(0, 0, -1), 14.0)
	fire.position = Vector3(0, 0, -box.size.z * 0.5)
	(fire.mesh.surface_get_material(0) as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rocket.add_child(fire)
	var smoke := GearFx.cloud(Color(0.8, 0.8, 0.8, 0.5), 40, 2.5, 0.12, 1.4, -0.6, Vector3(0, 0, -1), 25.0)
	smoke.position = fire.position
	_rocket.add_child(smoke)
	GearFx.sound(get_tree(), "rakieta", item.global_position, 4.0, 1.0, 50.0)


func _burn(delta: float) -> void:
	burn -= delta
	if burn <= 0.0:
		burn = 0.0
		if is_instance_valid(_rocket):
			_rocket.queue_free()
			GearFx.puff(get_tree(), _rocket.global_position, Color(0.6, 0.6, 0.6, 0.7), 14, 1.5, 0.1, 1.0, -0.4)
		_rocket = null
		return
	if not multiplayer.is_server() or item.freeze:
		return
	var t: float = ROCKET_TIME - burn
	var dir: Vector3 = _heading.rotated(Vector3.UP, sin(t * 5.3) * 0.22 + sin(t * 2.1) * 0.2)
	var m: float = item.mass + (partner.mass if partner != null and is_instance_valid(partner) else 0.0)
	var push := Vector3.ZERO
	if item.linear_velocity.dot(dir) < ROCKET_SPEED:
		push = dir * ROCKET_PUSH
	push += Vector3.UP * item._gravity() * 0.45
	item.sleeping = false
	item.apply_central_force(push * m)
	item.shoved(push * m / item.mass * delta)
	item.apply_torque(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0.0) * item.mass * 0.7)


# --- Wózek i deska -------------------------------------------------------------------------------------

func put_wheels(kind: String) -> void:
	wheels = kind
	var up: Vector3 = item.global_basis.inverse() * Vector3.UP
	var axis: int = up.abs().max_axis_index()
	var s: float = signf(up[axis])
	var model: String = GearCatalog.info(kind)["model"]
	var box: AABB = GearCatalog.bounds(model)
	var down := Vector3.ZERO
	down[axis] = -s
	# Układ sprzętu w rzeczy: jego góra = góra rzeczy, przód (Z) w poprzek węższego boku.
	var side: int = (axis + 1) % 3
	var other: int = (axis + 2) % 3
	var long: int = side if item.size[side] >= item.size[other] else other
	var short: int = other if long == side else side
	var z := Vector3.ZERO
	z[short] = 1.0
	var rot := Basis(-down.cross(z), -down, z)
	var under: Vector3 = down * (item.size[axis] * 0.5)
	var lift: float = box.size.y if kind == "deska" else 0.05
	_wheels_node = Node3D.new()
	item.add_child(_wheels_node)
	_wheels_node.add_child(GearCatalog.scene(model).instantiate())
	_wheels_node.transform = Transform3D(rot, under + down * lift)
	var plate := Vector2(0.45, 0.45)
	if kind == "deska":
		plate = Vector2(box.size.x, box.size.z)
	else:  # wózek stoi za rzeczą, a jej spód leży na łopacie
		_wheels_node.position -= z * (item.size[short] * 0.5 + 0.10)
		plate = Vector2(minf(item.size[long], 0.7), item.size[short] * 0.9)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(plate.x, lift, plate.y)
	cs.shape = shape
	cs.transform = Transform3D(rot, under + down * lift * 0.5)
	item.add_child(cs)
	_wheel_shapes = [cs]
	_old_material = item.physics_material_override
	var slick := PhysicsMaterial.new()
	slick.friction = BOARD_FRICTION if kind == "deska" else CART_FRICTION
	slick.rough = false
	item.physics_material_override = slick
	if multiplayer.is_server():
		item.sleeping = false
		item.global_position += item.global_basis * -down * (lift + 0.02)
		item.shoved(Vector3.ZERO)
		item._no_hit_until = now() + 1.0
	GearFx.sound(get_tree(), "kolka", item.global_position, -6.0)


func drop_wheels() -> void:
	wheels = ""
	for cs: CollisionShape3D in _wheel_shapes:
		cs.queue_free()
	_wheel_shapes.clear()
	if _wheels_node != null:
		_wheels_node.queue_free()
		_wheels_node = null
	item.physics_material_override = _old_material
	item.gravity_scale = 1.0
	if multiplayer.is_server():
		item.sleeping = false
		item._no_hit_until = now() + 1.0


## Wózek: trzymany bierze na siebie większość ciężaru i pilnuje pionu, puszczony jedzie, dokąd chce.
func _steady_cart() -> void:
	item.gravity_scale = CART_LIFT if item.holder_count > 0 else 1.0
	if item.holder_count == 0 or _wheels_node == null:
		return
	var up: Vector3 = _wheels_node.global_basis.y.normalized()
	var lean: Vector3 = up.cross(Vector3.UP)
	item.apply_torque(item.get_inverse_inertia_tensor().inverse() * (lean * 60.0 - item.angular_velocity * 9.0))
