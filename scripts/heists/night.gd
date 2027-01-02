class_name Night
extends Node3D
## Noc w mieście na czas włamania: księżyc zamiast słońca, ciemne niebo, zapalone latarnie i reflektory. Węzeł "Night" pod miastem
## trzyma światła, a wygląd nieba przełącza begin() / end() na poziomie Siedziby (end przywraca zwykły nastrój RenderTuning).
##
## Prawdziwe światło ma tylko LAMPS najbliższych latarni (bez cieni), reszta to świecące żarówki i plamy na chodniku.

const LAMPS: int = 9
const LAMP_HEAD: Array[Vector3] = [Vector3(-0.95, 4.35, 0.0), Vector3(0.0, 3.55, 0.0)]
const LAMP_COLOR := Color(1.0, 0.74, 0.42)
const MOON := Color(0.62, 0.74, 1.0)
const CAR_LAMPS: float = 2.4                      ## o tyle mocniej świecą nocą lampy aut z ruchu
const VAN_LAMPS := Color(1.0, 0.90, 0.68, 1.0)    ## fabryczne żarówki busa
const SKY_TOP := Color(0.032, 0.046, 0.100)
const SKY_LOW := Color(0.105, 0.130, 0.215)

const DAWN_TOP := Color(0.30, 0.40, 0.66)
const DAWN_LOW := Color(1.0, 0.60, 0.42)
const DAWN_SUN := Color(1.0, 0.76, 0.55)

static var active: bool = false
static var _level: Node

var gen: WorldGenerator
var _pool: Array[SpotLight3D] = []
var _t: float = 0.0
var _heads: PackedVector3Array = []
var _cars: Dictionary = {}


static func begin(level: Node, world: WorldGenerator) -> void:
	active = true
	_level = level
	for child: Node in level.get_children():
		if child is WorldEnvironment and (child as WorldEnvironment).environment != null:
			_tune_env((child as WorldEnvironment).environment)
		elif child is DirectionalLight3D:
			var moon := child as DirectionalLight3D
			moon.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
			moon.light_color = MOON
			moon.light_energy = 0.62
			moon.shadow_opacity = 0.85
	_tune_clouds(level, true)
	var night := Night.new()
	night.name = "Night"
	night.gen = world
	world.add_child(night)
	_van_lamps(level)


static func end(level: Node) -> void:
	if not active:
		return
	active = false
	RenderTuning.apply_mood(level)
	for child: Node in level.get_children():
		if child is WorldEnvironment and (child as WorldEnvironment).environment != null and level.get_tree().get_first_node_in_group("world_generator") != null:
			RenderTuning.city_fog((child as WorldEnvironment).environment)
	_tune_clouds(level, false)
	_van_lamps(level)


## Klosze busa: nocą świecą, w dzień jak w warsztacie.
static func _van_lamps(level: Node) -> void:
	for v: Node in level.get_tree().get_nodes_in_group("vehicles"):
		for n: Node in v.get_children():
			if n is VanStyle:
				(n as VanStyle).refresh()


## Świta: 0 = środek nocy, 1 = słońce tuż nad dachami. Porządek po nocy robi end().
static func dawn(k: float) -> void:
	if not active or not is_instance_valid(_level):
		return
	k = smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0))
	for child: Node in _level.get_children():
		if child is WorldEnvironment and (child as WorldEnvironment).environment != null:
			var env: Environment = (child as WorldEnvironment).environment
			if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
				var sky := env.sky.sky_material as ProceduralSkyMaterial
				sky.sky_top_color = SKY_TOP.lerp(DAWN_TOP, k)
				sky.sky_horizon_color = SKY_LOW.lerp(DAWN_LOW, k)
				sky.ground_horizon_color = sky.sky_horizon_color
			env.ambient_light_energy = lerpf(1.35, 0.85, k)
			env.fog_light_color = Color(0.07, 0.09, 0.17).lerp(Color(0.80, 0.55, 0.48), k)
			env.tonemap_exposure = lerpf(1.55, 1.15, k)
		elif child is DirectionalLight3D:
			(child as DirectionalLight3D).light_color = MOON.lerp(DAWN_SUN, k)
			(child as DirectionalLight3D).light_energy = lerpf(0.62, 1.1, k)
	var dome := _level.get_node_or_null("Clouds") as MeshInstance3D
	if dome != null:
		var mat := (dome.mesh as SphereMesh).material as ShaderMaterial
		mat.set_shader_parameter("lit", Color(0.17, 0.21, 0.36).lerp(Color(1.0, 0.72, 0.60), k))
		mat.set_shader_parameter("shade", Color(0.035, 0.045, 0.095).lerp(Color(0.42, 0.36, 0.52), k))
		mat.set_shader_parameter("horizon", SKY_LOW.lerp(DAWN_LOW, k))


static func _tune_env(env: Environment) -> void:
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		var sky := env.sky.sky_material as ProceduralSkyMaterial
		sky.sky_top_color = SKY_TOP
		sky.sky_horizon_color = SKY_LOW
		sky.ground_horizon_color = SKY_LOW
		sky.ground_bottom_color = Color(0.03, 0.035, 0.05)
		sky.sun_angle_max = 4.0
		sky.sky_energy_multiplier = 1.0
	env.ambient_light_energy = 1.35
	env.fog_light_color = Color(0.07, 0.09, 0.17)
	env.fog_light_energy = 1.0
	RenderTuning.city_fog(env, true)
	env.tonemap_exposure = 1.55
	env.adjustment_saturation = 0.98
	env.adjustment_brightness = 1.0
	env.glow_intensity = 0.85


static func _tune_clouds(level: Node, dark: bool) -> void:
	var dome := level.get_node_or_null("Clouds") as MeshInstance3D
	if dome == null:
		return
	var mat := (dome.mesh as SphereMesh).material as ShaderMaterial
	mat.set_shader_parameter("lit", Color(0.17, 0.21, 0.36) if dark else Color(1.0, 0.80, 0.62))
	mat.set_shader_parameter("shade", Color(0.035, 0.045, 0.095) if dark else Color(0.50, 0.42, 0.52))
	mat.set_shader_parameter("horizon", SKY_LOW if dark else RenderTuning.SKY_HORIZON)


## Dom śpi: lampy zgaszone (włączniki działają), w środku tylko poświata z okien.
static func house_lights_off(house: JobHouse) -> void:
	for toy: Node in house.find_children("*", "HouseToy", true, false):
		if (toy as HouseToy).kind == "swiatlo":
			(toy as HouseToy).off = true
			(toy as HouseToy)._switch_lamps()
	for l: Node in house.find_children("*", "OmniLight3D", true, false):
		if l.name.begins_with("Lampa"):
			(l as OmniLight3D).visible = false
	var probe := house.get_node_or_null("RoomLight") as ReflectionProbe
	if probe != null:
		probe.ambient_color = Color(0.50, 0.62, 1.0)
		probe.ambient_color_energy = 0.13
		probe.intensity = 0.25


## Lampka nad wejściem: widać, które to drzwi - i kto przy nich majstruje.
static func porch_light(house: JobHouse, target: Dictionary) -> void:
	var door := house.find_child(String((target["doors"] as Array)[0]), true, false) as Node3D
	if door == null:
		return
	var l := OmniLight3D.new()
	l.name = "Ganek"
	l.light_color = LAMP_COLOR
	l.light_energy = 1.5
	l.omni_range = 5.5
	l.shadow_enabled = true
	l.shadow_blur = 1.5
	house.add_child(l)
	var at: Vector3 = house.to_local(door.global_position)
	l.position = at + Vector3(0.35, 2.25, -0.55 if at.z < 0.0 else 0.55)


static func make_torch(k: float) -> SpotLight3D:
	var s := SpotLight3D.new()
	s.light_color = Color(1.0, 0.93, 0.78)
	s.light_energy = 5.5 * k
	s.spot_range = 15.0
	s.spot_angle = 27.0
	s.spot_angle_attenuation = 0.7
	s.spot_attenuation = 0.8
	s.light_specular = 0.4
	s.shadow_enabled = true
	s.shadow_blur = 1.4
	s.distance_fade_enabled = true
	s.distance_fade_begin = 40.0
	s.distance_fade_shadow = 16.0
	s.distance_fade_length = 8.0
	return s


func _ready() -> void:
	var lamps: StreetLamps = gen.lamps
	for l: Array in lamps.lamps:
		_heads.append((l[0] as Vector3) + Basis(Vector3.UP, float(l[1])) * LAMP_HEAD[int(l[2])])
	for i in LAMPS:
		var s := SpotLight3D.new()
		s.light_color = LAMP_COLOR
		s.light_energy = 0.0
		s.spot_range = 9.5
		s.spot_angle = 62.0
		s.spot_attenuation = 0.6
		s.spot_angle_attenuation = 1.3
		s.rotation.x = -PI * 0.5
		add_child(s)
		_pool.append(s)
	_glow_points(_heads, 0.26, Color(1.0, 0.80, 0.48), 3.2)
	var traffic := gen.get_node_or_null("Traffic") as TrafficManager
	if traffic != null:
		for car: Variant in traffic.cars.values():
			(car as TrafficCar).flash(not (car as TrafficCar).parked)      # te już jeżdżą, więc lampy na nocną moc


## Świecące kule (żarówki latarni) jedną siatką.
func _glow_points(points: PackedVector3Array, r: float, color: Color, power: float) -> void:
	if points.is_empty():
		return
	var ball := SphereMesh.new()
	ball.radius = r * 0.5
	ball.height = r
	ball.radial_segments = 10
	ball.rings = 5
	ball.material = _glow(color, power)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = points.size()
	for i in points.size():
		mm.set_instance_transform(i, Transform3D(Basis(), points[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _glow(color: Color, power: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = power
	return m


## Reflektory busa, wózka i kradzionych aut: prawdziwy snop światła. Same klosze świecą w modelach (NpcCars, VanStyle).
func _headlights(car: Van) -> void:
	var s: SpotLight3D = make_torch(1.5)
	s.name = "Reflektory"
	s.shadow_enabled = false
	s.spot_range = 26.0
	s.spot_angle = 36.0
	if car is Forklift:                       # jedna lampa na słupku kabiny
		var k: float = (car as Forklift).model_scale / Forklift.BASE_SCALE
		s.position = Vector3(0.415, 1.645, 0.16) * k
		s.rotation = Vector3(-0.35, PI, 0)
		s.light_energy *= 0.7
		var bulb := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.075, 0.075, 0.012) * k
		box.material = _glow(Color(1.0, 0.80, 0.45), 3.0)
		bulb.mesh = box
		bulb.position = Vector3(0, 0, 0.068) * k          # tuż przed szkiełkiem (snop świeci w -Z)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(bulb)
	else:
		s.position = Vector3(0, 0.60 if car is StolenCar else 0.97, car.nose + 0.15)
		s.rotation = Vector3(-0.13, PI, 0)
		var own: Color = Company.van_params().get("lights", Color(0, 0, 0, 0)) if car.is_company_van() else Color(0, 0, 0, 0)
		if own.a > 0.5:
			s.light_color = own
	car.add_child(s)
	_cars[car] = s


## Bus stoi pod domem na światłach, wózek i kradzione auto świecą, gdy ktoś nimi jedzie.
func _shine(car: Van) -> void:
	var on: bool = car.is_company_van() or car.driver_id() != 0
	if on and not _cars.has(car):
		_headlights(car)
	elif not on and _cars.has(car):
		(_cars[car] as Node).queue_free()
		_cars.erase(car)


func _exit_tree() -> void:
	for car: Variant in _cars:
		if is_instance_valid(car) and is_instance_valid(_cars[car]):
			(_cars[car] as Node).queue_free()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.3
	var eyes: Array = Couch.eyes().map(func(cam: Camera3D) -> Vector3: return cam.global_position - cam.global_basis.z * 8.0)
	if eyes.is_empty():
		return
	var near: Array = []
	for i in _heads.size():
		var d: float = INF
		for eye: Vector3 in eyes:
			d = minf(d, eye.distance_squared_to(_heads[i]))
		if d < 3600.0 and not gen.lamps.is_broken(i):
			near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in _pool.size():
		if k < near.size():
			_pool[k].global_position = _heads[near[k][1]]
			_pool[k].light_energy = 7.0 * clampf(1.4 - sqrt(near[k][0]) / 45.0, 0.0, 1.0)
		else:
			_pool[k].light_energy = 0.0
	for car: Variant in _cars.keys():
		if not is_instance_valid(car):
			_cars.erase(car)
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van:
			_shine(v as Van)
