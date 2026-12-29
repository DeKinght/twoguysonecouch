class_name KickBall
extends Grabbable
## Piłka na boisku (SportsPitch): toczy się i odbija, da się ją złapać i rzucić jak każdą rzecz, a do tego kopnąć:
## E mocno (kierunek i lot z tego, gdzie patrzysz), a wbiegnięcie w nią prowadzi ją przed sobą.
## Kopnięcie liczy host, dźwięk i dymek są u wszystkich.

const FOOTBALL: String = "res://assets/models/decor/pilka_nozna.glb"
const BASKETBALL: String = "res://assets/models/siedziba/pilka.glb"
const KICK_SPEED: float = 11.0        ## [m/s] z miejsca
const KICK_RUN: float = 0.75          ## tyle z prędkości biegu dochodzi do kopnięcia
const KICK_MAX: float = 17.0
const REACH: float = 1.35             ## [m] piłka przy nogach: E kopie, nawet gdy na nią nie patrzysz
const BODY_R: float = 0.42            ## [m] tak blisko osi gracza (bez promienia piłki) piłka dostaje z buta
const SNAP: float = 3.0               ## [m] dalszy skok z sieci to powrót na miejsce, a nie lot
const FAR_CHECK: float = 4.0          ## host nie wierzy w kopnięcia z daleka

var ball_model: String = FOOTBALL
var radius: float = 0.14
var home: Vector3                     ## miejsce, na które wraca (środek piłki, w świecie)
var kicked_by: int = 0                ## kto ostatni kopnął albo rzucił (host)

var _touch_at: int = -9999
var _fall: float = 0.0
var _last: Vector3
var _bounce_at: int = 0


func _ready() -> void:
	size = Vector3.ONE * radius * 2.0
	value = 0.0
	waterproof = true
	roller = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.62
	physics_material_override.friction = 0.7
	linear_damp = 0.16
	angular_damp = 0.9
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	cs.shape = ball
	add_child(cs)
	var look: Node3D = (load(ball_model) as PackedScene).instantiate()
	for node: Node in look.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.visibility_range_end = 90.0
		if ball_model.begins_with(CityDecorCatalog.DIR):
			mi.material_override = CityDecorCatalog.MATERIAL
			mi.set_instance_shader_parameter("look", Vector4(0, 0, 0, 0))
		else:
			look.position.y = -radius      # w tym modelu początek jest na spodzie piłki
	add_child(look)
	super()
	remove_from_group("grabbables")        # to nie ładunek
	# Piłka odbija się od graczy, ale gracz w nią nie uderza jak w ścianę ani na niej nie staje: samo wejście w nią
	# (_dribble) ją popycha. Promień chwytania widzi ją tak jak rzecz w rękach przechodnia.
	collision_layer = CARRIED_LAYER
	add_to_group("kick_balls")
	home = global_position
	_last = home
	sleeping = true
	if multiplayer.is_server() and WorldGenerator.of(self) == null:   # w mieście pokazuje ją WorldGenerator
		Net.peer_ready.connect(func(id: int) -> void:
			if id != 1:
				net_sync.set_visibility_for(id, true))
		for id: int in Net.ready_peers:
			if id != 1:
				net_sync.set_visibility_for(id, true)


## Piłka przy nogach gracza (Interactor, gdy nie patrzy na nic innego).
static func at_feet(player: Player) -> KickBall:
	var best: KickBall = null
	var near: float = REACH
	var ahead: Vector3 = -player.global_basis.z
	for node: Node in player.get_tree().get_nodes_in_group("kick_balls"):
		var b := node as KickBall
		var d: Vector3 = b.global_position - player.global_position
		if b.holder_count > 0 or d.y < -0.4 or d.y > 0.8:
			continue
		d.y = 0.0
		if d.length() < near and (d.length() < 0.5 or d.normalized().dot(ahead) > 0.35):
			near = d.length()
			best = b
	return best


func interact_text() -> String:
	return "Kick" if holder_count == 0 else ""


func interact() -> void:
	var p: Player = Net.get_player(multiplayer.get_unique_id())
	if p == null or holder_count > 0:
		return
	p.show_act("kick")
	request_kick(aim(p))


## Prędkość kopnięcia: tam, gdzie patrzysz; w dół = po ziemi, w górę = lob. Rozbieg dodaje mocy.
static func aim(p: Player) -> Vector3:
	var look: Vector3 = -(p.camera.global_basis.z if p.camera != null else p.global_basis.z)
	var flat := Vector3(look.x, 0.0, look.z)
	flat = flat.normalized() if flat.length() > 0.05 else -p.global_basis.z
	var up: float = deg_to_rad(clampf(17.0 + rad_to_deg(asin(clampf(look.y, -1.0, 1.0))) * 0.8, 7.0, 55.0))
	var power: float = minf(KICK_SPEED + KICK_RUN * maxf(Vector3(p.velocity.x, 0.0, p.velocity.z).dot(flat), 0.0), KICK_MAX)
	return (flat * cos(up) + Vector3.UP * sin(up)) * power


func request_kick(vel: Vector3) -> void:
	if multiplayer.is_server():
		_server_kick(multiplayer.get_unique_id(), vel)
	else:
		_rpc_ask_kick.rpc_id(1, vel)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_kick(vel: Vector3) -> void:
	if multiplayer.is_server():
		_server_kick(multiplayer.get_remote_sender_id(), vel)


func _server_kick(peer: int, vel: Vector3) -> void:
	var p: Player = Net.get_player(peer)
	if p == null or holder_count > 0 or not vel.is_finite() or p.global_position.distance_to(global_position) > FAR_CHECK:
		return
	kicked_by = peer
	last_holder_id = peer
	freeze = false
	sleeping = false
	vel = vel.limit_length(KICK_MAX)
	linear_velocity = vel
	_thrown_until = Time.get_ticks_msec() / 1000.0 + THROW_SAFE      # w kogo trafi, ten wie, kto kopnął
	angular_velocity = Vector3.UP.cross(vel) / radius * 0.6
	_tell(&"_rpc_kicked", [global_position, vel.length()])


## Własny gracz wchodzi w piłkę: prowadzi ją przed sobą.
func _dribble() -> void:
	var p: Player = Net.get_player(multiplayer.get_unique_id())
	var now: int = Time.get_ticks_msec()
	if p == null or holder_count > 0 or now - _touch_at < 110 or p.is_down() or p.vehicle != null or p.minigame != null:
		return
	var gap: Vector3 = global_position - p.global_position
	if gap.y < -0.25 or gap.y > 0.9 or Vector2(gap.x, gap.z).length() > BODY_R + radius:
		return
	_touch_at = now
	var along := Vector3(p.velocity.x, 0.0, p.velocity.z)
	var speed: float = along.length()
	if speed < 0.4:
		return
	var away: Vector3 = global_position - p.global_position
	away.y = 0.0
	var dir: Vector3 = (along / speed + (away.normalized() if away.length() > 0.01 else Vector3.ZERO) * 0.45).normalized()
	var vel: Vector3 = dir * (speed * 1.35 + 0.5) + Vector3.UP * (0.25 + speed * 0.08)
	if multiplayer.is_server():
		_server_touch(multiplayer.get_unique_id(), vel)
	else:
		_rpc_touch.rpc_id(1, vel)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_touch(vel: Vector3) -> void:
	if multiplayer.is_server():
		_server_touch(multiplayer.get_remote_sender_id(), vel)


func _server_touch(peer: int, vel: Vector3) -> void:
	var p: Player = Net.get_player(peer)
	if p == null or holder_count > 0 or not vel.is_finite() or p.global_position.distance_to(global_position) > FAR_CHECK * 0.6:
		return
	kicked_by = peer
	last_holder_id = peer
	freeze = false
	sleeping = false
	linear_velocity = vel.limit_length(9.5)
	angular_velocity = Vector3.UP.cross(linear_velocity) / radius
	if vel.length() > 4.0:
		_tell(&"_rpc_kicked", [global_position, vel.length() * 0.45])


@rpc("authority", "call_local", "unreliable")
func _rpc_kicked(at: Vector3, speed: float) -> void:
	var k: float = clampf(speed / KICK_MAX, 0.0, 1.0)
	GearFx.sound(get_tree(), MiniGame.SOUNDS % "kop", at, lerpf(-14.0, 1.0, k), randf_range(0.93, 1.07), 45.0)
	if k > 0.45:
		GearFx.puff(get_tree(), at - Vector3.UP * radius * 0.6, Color(0.75, 0.70, 0.62, 0.8), 6, 1.4, 0.10, 0.45)


## Host: wraca na miejsce (po golu, zgubiona, kopnięta w siną dal).
func server_home(at: Vector3 = Vector3.INF) -> void:
	for id: int in holders.keys():
		server_end_hold(id)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = home if at == Vector3.INF else at
	sleeping = false


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() and global_position.distance_to(net_position) > SNAP:
		global_position = net_position
		_last = net_position
	super(delta)
	_dribble()
	if multiplayer.is_server():
		if holder_count > 0:
			kicked_by = last_holder_id
		if sleeping:
			_last = global_position
			return
	# Odbicie o ziemię słychać u każdego: z tego, jak piłka naprawdę leci.
	var fall: float = (global_position.y - _last.y) / maxf(delta, 0.001)
	_last = global_position
	if _fall < -1.4 and fall > _fall * 0.25 and holder_count == 0:
		var now: int = Time.get_ticks_msec()
		if now - _bounce_at > 120:
			_bounce_at = now
			GearFx.sound(get_tree(), MiniGame.SOUNDS % "odbicie", global_position, clampf(-20.0 - _fall * 2.6, -18.0, -2.0), randf_range(0.95, 1.05), 32.0)
	_fall = fall


## Odbicia piłki gra sama (_physics_process), u każdego z jej lotu.
func _thud(_dv: float) -> void:
	pass


func _tell(method: StringName, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)
