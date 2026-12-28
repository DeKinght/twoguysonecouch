class_name RenderTuning
extends RefCounted
## Wspólne ustawienia świateł i cieni (wydajność bez utraty cieni).
##
## - Słońce: cienie zostają, ale 2 warstwy do 80 m (zamiast 4 do 100 m) i bez drobiazgów
##   z wnętrz budynków - dach i tak je zasłania, a każda warstwa rysowała je od nowa.
## - Lampy: wygaszanie (i ich cieni) z odległości - lampy w Siedzibie nic nie kosztują w mieście.
## - Nastrój (apply_mood): wspólny wygląd wszystkich poziomów - "moody" późne popołudnie:
##   nisko stojące ciepłe słońce, ciemniejszy ambient, mocne AO, ciepła mgła, poświata
##   jasnych źródeł (glow), kontrast i winieta. Parametry niżej. Odbite światło (SSIL)
##   jest wyłączone - kosztowało ~6 ms na klatkę (RTX 3050), a różnica była niewielka.

## Słońce: kąt nad horyzontem i kierunek (skąd świeci: od zachodu-południowego zachodu,
## więc front z bramą Siedziby jest oświetlony, a długie cienie idą w głąb działki).
const SUN_PITCH_DEG: float = -24.0
const SUN_YAW_DEG: float = -60.0
const SUN_COLOR: Color = Color(1.0, 0.78, 0.55)
const SUN_ENERGY: float = 1.35
const SKY_TOP: Color = Color(0.27, 0.35, 0.52)
const SKY_HORIZON: Color = Color(0.86, 0.64, 0.5)
const GROUND_BOTTOM: Color = Color(0.16, 0.14, 0.13)
const AMBIENT_ENERGY: float = 0.45
const FOG_COLOR: Color = Color(0.66, 0.52, 0.42)
const FOG_DENSITY: float = 0.006
const CLOUDS: String = "res://shaders/clouds.gdshader"
const CLOUD_PANORAMA: String = "res://assets/textures/niebo/chmury.png"
const MOOD_OVERLAY: String = "res://shaders/mood_overlay.gdshader"

## Warstwa renderowania drobiazgów w budynkach: widzi je kamera i lampy, słońce ich nie cieniuje.
const INTERIOR_LAYER: int = 1 << 1
## Miasto na zewnątrz: lampy w domach nie rzucają jego cieni. Drzewa się kołyszą, więc inaczej każda lampa przy ścianie
## rysowałaby swoją mapę cieni co klatkę.
const CITY_LAYER: int = 1 << 14


static func mark_city(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is JobHouse or node is RigidBody3D or node is CharacterBody3D:
			continue
		stack.append_array(node.get_children())
		var geo := node as GeometryInstance3D
		if geo != null and geo.layers == 1:
			geo.layers = CITY_LAYER


static func tune_sun(sun: DirectionalLight3D) -> void:
	if sun == null:
		return
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_split_1 = 0.15
	sun.directional_shadow_blend_splits = true
	sun.shadow_caster_mask = 0xFFFFF & ~INTERIOR_LAYER


static func tune_lamp(light: Light3D) -> void:
	# Cień zostaje "cube" (6 stron): tańszy dual paraboloid gubił cienie mebli na podłodze.
	light.shadow_caster_mask = 0xFFFFF & ~CITY_LAYER
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_shadow = 25.0
	light.distance_fade_length = 10.0
	if light.shadow_enabled:
		light.add_to_group(LampGate.LAMPS)


## Lampa w domu ze zlecenia: prawdziwe cienie mebli i brak światła przeciekającego przez ściany i stropy. Cień nie jest
## czarny (LAMP_SHADOW) - resztę dopowiada światło odbite od ścian, którego silnik nie liczy. Mapy cieni liczą się od nowa
## tylko wtedy, gdy coś się rusza w zasięgu lampy, a dalekie lampy w ogóle ich nie mają.
const LAMP_SHADOW: float = 0.9
const LAMP_BOOST: float = 1.3       ## w środku nie świeci już niebo (add_room_light), więc lampy dają trochę więcej
static func tune_house_lamp(light: OmniLight3D) -> void:
	tune_lamp(light)
	if light.omni_range < 2.5 or light.light_energy < 0.3:
		return   # świeczka, żar w kominku - tylko poświata
	light.light_energy *= LAMP_BOOST
	light.position.y -= 0.12       # dalej od krawędzi abażuru: krąg na suficie jest mniejszy i łagodniejszy
	light.shadow_enabled = true
	light.add_to_group(LampGate.LAMPS)
	light.shadow_opacity = LAMP_SHADOW
	light.shadow_blur = 1.8
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.2
	light.distance_fade_shadow = 16.0


## Lampa na kablu: abażur trochę prześwituje, więc sufit nad nim nie jest czarny. `gap` = odległość źródła od sufitu [m].
static func add_shade_glow(light: OmniLight3D, gap: float) -> void:
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.position = Vector3(0, minf(gap - 0.3, 0.55), 0)
	glow.light_color = light.light_color
	glow.light_energy = light.light_energy * 0.22
	glow.light_specular = 0.0
	glow.omni_range = 2.6
	glow.omni_attenuation = 0.7
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 25.0
	glow.distance_fade_length = 6.0
	light.add_child(glow)


## Wnętrze domu bez światła nieba: sonda odbić o wielkości budynku daje własne, słabe i ciepłe światło otoczenia. Bez niej
## niebo rozjaśniało pokoje tak samo jak ulicę i zjadało cienie. Kolor to średnia z lamp domu (chłodnia zostaje zimna). Sonda robi jedno zdjęcie wnętrza, potem nic nie kosztuje.
const ROOM_AMBIENT_ENERGY: float = 0.20
static func add_room_light(house: Node3D, inside: AABB) -> void:
	if inside.size.x < 1.0 or inside.size.y < 1.0 or house.has_node("RoomLight"):
		return
	var probe := ReflectionProbe.new()
	probe.name = "RoomLight"
	probe.size = inside.size + Vector3(0.6, 0.6, 0.6)   # razem ze ścianami, bez elewacji
	probe.position = inside.get_center()
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	var tone := Vector3.ZERO
	var sum: float = 0.0
	for node: Node in house.find_children("*", "OmniLight3D", true, false):
		var lamp := node as OmniLight3D
		tone += Vector3(lamp.light_color.r, lamp.light_color.g, lamp.light_color.b) * lamp.light_energy
		sum += lamp.light_energy
	tone = tone / sum if sum > 0.0 else Vector3(1.0, 0.86, 0.72)
	probe.ambient_color = Color(tone.x, tone.y, tone.z)
	probe.ambient_color_energy = ROOM_AMBIENT_ENERGY
	probe.intensity = 0.6
	probe.max_distance = 40.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.blend_distance = 0.02
	house.add_child(probe)


## Nieruchome rzeczy pod `root` rzucają cień wspólną, uproszczoną bryłą zamiast setek osobnych siatek: każda lampa rysuje
## sześć stron, a mebel ma 5-12 materiałów. Rzeczy mniejsze niż `from` w ogóle nie rzucają cienia.
## Bryła musi być naprawdę prosta: z pełnych modeli miała w Siedzibie 1,5 mln trójkątów i szła do cieni kilkunastu lamp,
## czyli ponad 40 mln na klatkę. Duży teren dzielimy na kawałki po SHADE_CELL, żeby lampa rysowała tylko swoje okolice.
const SHADE_FROM: float = 0.3
const SHADE_LOD: float = 0.02      ## z której wersji siatki z importu wychodzimy [m]
const SHADE_ERROR: float = 0.006   ## o tyle najwyżej bryła cienia odbiega od modelu [m]; przy 1 cm znikały cienkie rzeczy
const SHADE_CELL: float = 4.0
const SHADE_WHOLE := Vector3i(9999, 0, 0)   ## długie ściany i płyty: osobna bryła, żeby nie rozdymały małych
const SHADE_TASK: int = 60000      ## wierzchołków trójkątów na jedno zadanie w wątku
const SHADE_META: StringName = &"shade_points"   ## wynik _shade_points trzyma sama siatka: znika razem z nią


static func merge_shadow(root: Node3D, parts: Array[MeshInstance3D], from: float = SHADE_FROM) -> Array[MeshInstance3D]:
	return merge_shadows({root: parts}, from)


## To samo dla wielu rzeczy naraz: {węzeł: [siatki]}. Każda dostaje własną bryłę cienia, która chodzi i znika razem z nią.
static func merge_shadows(things: Dictionary, from: float = SHADE_FROM) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	if DisplayServer.get_name() == "headless":
		return made
	var solids: Array = []
	var owners: Array = []   ## [węzeł, warstwy]
	for root: Node3D in things:
		var cells: Dictionary = {}   ## Vector4i(kawałek terenu x, y, z, warstwy) -> wierzchołki trójkątów
		var to_root: Transform3D = root.global_transform.affine_inverse()
		for mi: MeshInstance3D in things[root]:
			if mi.mesh == null or mi.cast_shadow in [GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY]:
				continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var xf: Transform3D = to_root * mi.global_transform
			var box: AABB = xf * mi.get_aabb()
			if box.get_longest_axis_size() >= from:
				var at := Vector3i((box.get_center() / SHADE_CELL).floor()) if box.get_longest_axis_size() < SHADE_CELL * 2.0 else SHADE_WHOLE
				var cell := Vector4i(at.x, at.y, at.z, mi.layers)
				if not cells.has(cell):
					cells[cell] = PackedVector3Array()
				cells[cell].append_array(xf * _shade_points(mi.mesh))
		for cell: Vector4i in cells:
			solids.append(cells[cell])
			owners.append([root, cell.w])
	var simple: Array[PackedVector3Array] = simplify(solids)
	for i in simple.size():
		if simple[i].is_empty():
			continue
		var one := MeshInstance3D.new()
		one.name = "Cien"
		one.mesh = shade_mesh(simple[i])
		one.layers = owners[i][1]
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		(owners[i][0] as Node3D).add_child(one, true)
		made.append(one)
	return made


## Siatka do samych cieni, bez materiałów i z obu stron.
static func shade_mesh(points: PackedVector3Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	var solid := StandardMaterial3D.new()
	solid.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(solid)
	return st.commit()


## Jedna duża bryła pocięta na siatki po `cell_size` metrów (trójkąty dłuższe niż dwa kawałki idą razem).
static func shade_cells(points: PackedVector3Array, cell_size: float = 6.0) -> Array[ArrayMesh]:
	var cells: Dictionary = {}
	for i in range(0, points.size(), 3):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var c: Vector3 = points[i + 2]
		var size: Vector3 = a.max(b).max(c) - a.min(b).min(c)
		var cell: Vector3i = SHADE_WHOLE if size[size.max_axis_index()] > cell_size * 2.0 else Vector3i(((a + b + c) / (3.0 * cell_size)).floor())
		if not cells.has(cell):
			cells[cell] = PackedInt32Array()
		cells[cell].append(i)
	var out: Array[ArrayMesh] = []
	for cell: Vector3i in cells:
		var part := PackedVector3Array()
		for i: int in cells[cell]:
			part.append(points[i])
			part.append(points[i + 1])
			part.append(points[i + 2])
		out.append(shade_mesh(part))
	return out


## Uproszczone bryły (wierzchołki trójkątów) w tej samej kolejności co `solids`; liczą wszystkie rdzenie naraz.
static func simplify(solids: Array) -> Array[PackedVector3Array]:
	var jobs: Array = []   ## [numer bryły, wierzchołki, wynik]
	for i in solids.size():
		var points: PackedVector3Array = solids[i]
		for from in range(0, points.size(), SHADE_TASK):
			jobs.append([i, points.slice(from, from + SHADE_TASK), PackedVector3Array()])
	var out: Array[PackedVector3Array] = []
	out.resize(solids.size())
	if jobs.is_empty():
		return out
	var work: Callable = func(k: int) -> void: jobs[k][2] = _simplified(jobs[k][1])
	# generate_lod() jest oznaczone jako przestarzałe i ostrzega w konsoli przy każdym starcie, a następca (ImporterMesh)
	# umie tylko połowić siatkę, bez podania dokładności.
	var loud: bool = Engine.print_error_messages
	Engine.print_error_messages = false
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, jobs.size(), -1, true, "Cienie"))
	Engine.print_error_messages = loud
	for job: Array in jobs:
		out[job[0]].append_array(job[2])
	return out


static func _simplified(points: PackedVector3Array) -> PackedVector3Array:
	if points.size() < 900:
		return points
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()   # wierzchołki bez normalnych i UV sklejają się po samym położeniu - dopiero wtedy jest co upraszczać
	var size: float = maxf(st.get_aabb().get_longest_axis_size(), 0.01)
	arrays = st.commit_to_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Kartka z dwóch stron (chorągiewka, firanka, liść) to pary takich samych trójkątów. Zostaje jeden z pary: wtedy kartka
	# ma prawdziwy brzeg, którego upraszczanie pilnuje. Z parą brzegu nie ma i cała kartka znikała.
	var seen: Dictionary = {}
	var single := PackedInt32Array()
	for i in range(0, index.size(), 3):
		var a: int = index[i]
		var b: int = index[i + 1]
		var c: int = index[i + 2]
		var low: int = mini(a, mini(b, c))
		var high: int = maxi(a, maxi(b, c))
		var key: int = low | (a + b + c - low - high) << 21 | high << 42
		if not seen.has(key):
			seen[key] = true
			single.append(a)
			single.append(b)
			single.append(c)
	arrays[Mesh.ARRAY_INDEX] = single
	st.clear()
	st.create_from_arrays(arrays)
	var lod: PackedInt32Array = st.generate_lod(SHADE_ERROR / size, 3)
	if lod.is_empty():   # same druciki: uprościły się do zera
		return points
	var out := PackedVector3Array()
	out.resize(lod.size())
	for i in lod.size():
		out[i] = verts[lod[i]]
	return out


## Trójkąty najprostszej wersji siatki (LOD z importu), która jeszcze trzyma kształt.
static func _shade_points(mesh: Mesh) -> PackedVector3Array:
	if mesh.has_meta(SHADE_META):
		return mesh.get_meta(SHADE_META)
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var mat := mesh.surface_get_material(s) as BaseMaterial3D
		if mat != null and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			continue   # szkło i woda nie rzucają cienia
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var index := PackedInt32Array()
		var best := PackedByteArray()
		for lod: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), s).get("lods", []):
			if float(lod["edge_length"]) <= SHADE_LOD:
				best = lod["index_data"]
		if best.is_empty():
			var raw: Variant = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			index = raw if raw != null else PackedInt32Array(range(verts.size()))
		elif verts.size() > 65536:
			index = best.to_int32_array()
		else:
			index.resize(best.size() / 2)
			for i in index.size():
				index[i] = best.decode_u16(i * 2)
		var at: int = out.size()
		out.resize(at + index.size())
		for i in index.size():
			out[at + i] = verts[index[i]]
	mesh.set_meta(SHADE_META, out)
	return out


## Drobne obiekty (do `max_size` m) w prostokącie `inside` (lokalnie względem `root`)
## dostają warstwę wnętrz. Meble do noszenia zostają - wyniesione na dwór muszą mieć cień.
static func mark_interior(root: Node3D, inside: AABB, max_size: float = 2.6) -> int:
	var count: int = 0
	var to_root: Transform3D = root.global_transform.affine_inverse()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Grabbable or node is Player:
			continue
		stack.append_array(node.get_children())
		var geo := node as GeometryInstance3D
		if geo == null or not geo.is_inside_tree():
			continue
		var box: AABB = to_root * geo.global_transform * geo.get_aabb()
		if box.size.x > max_size or box.size.z > max_size or not inside.encloses(box):
			continue
		geo.layers = INTERIOR_LAYER
		count += 1
	return count


## Z jak daleka rysować rzeczy pod `root`: wnętrze (`inside`, w układzie `root`) tylko z bliska, resztę zależnie
## od wielkości, a ściany i dachy zawsze. Bez tego meble, półki i śrubki z Siedziby rysowały się z każdego
## miejsca w mieście: 1600 wywołań i 1,6 mln trójkątów na klatkę przez całe zlecenie.
const INTERIOR_RANGE: float = 45.0


static func limit_range(root: Node3D, inside: AABB) -> int:
	var count: int = 0
	var to_root: Transform3D = root.global_transform.affine_inverse()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Player or node is Van or node is WorldGenerator:
			continue
		stack.append_array(node.get_children())
		var geo := node as GeometryInstance3D
		if geo == null or not geo.is_inside_tree() or geo.visibility_range_end > 0.0:
			continue
		var box: AABB = to_root * geo.global_transform * geo.get_aabb()
		var longest: float = box.get_longest_axis_size()
		if inside.encloses(box) and longest < 8.0:
			set_range(geo, INTERIOR_RANGE)
		elif longest < 6.0:
			set_range(geo, 60.0 if longest < 1.2 else (110.0 if longest < 3.0 else 180.0))
		else:
			continue
		count += 1
	return count


static func set_range(geo: GeometryInstance3D, end: float) -> void:
	geo.visibility_range_end = end
	geo.visibility_range_end_margin = end * 0.12


## Wspólny nastrój poziomu: szuka WorldEnvironment i słońca (DirectionalLight3D) wśród dzieci
## `level` i nadpisuje ich ustawienia. Wywoływane z level.gd dla każdego poziomu.
static func apply_mood(level: Node) -> void:
	for child in level.get_children():
		if child is WorldEnvironment and (child as WorldEnvironment).environment != null:
			tune_environment((child as WorldEnvironment).environment)
		elif child is DirectionalLight3D:
			var sun := child as DirectionalLight3D
			sun.rotation_degrees = Vector3(SUN_PITCH_DEG, SUN_YAW_DEG, 0.0)
			sun.light_color = SUN_COLOR
			sun.light_energy = SUN_ENERGY
			sun.shadow_blur = 1.6           # miękkie brzegi długich cieni
			sun.shadow_opacity = 0.92
	add_mood_overlay(level)
	add_clouds(level)
	if not level.has_node("DynamicResolution"):
		var dyn := DynamicResolution.new()
		dyn.name = "DynamicResolution"
		level.add_child(dyn)
	Settings.apply_quality(level)


static func tune_environment(env: Environment) -> void:
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		var sky := env.sky.sky_material as ProceduralSkyMaterial
		sky.sky_top_color = SKY_TOP
		sky.sky_horizon_color = SKY_HORIZON
		sky.ground_horizon_color = SKY_HORIZON
		sky.ground_bottom_color = GROUND_BOTTOM
		sky.sun_angle_max = 25.0
		sky.sky_energy_multiplier = 0.9
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = AMBIENT_ENERGY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0

	env.ssao_enabled = true             # kontaktowe cienie w kątach i pod meblami
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.6
	env.ssao_power = 1.7
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.25
	env.ssil_enabled = false

	env.glow_enabled = true             # poświata wokół lamp, okien i nieba
	env.glow_intensity = 0.6
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.fog_enabled = true              # ciepłe, zakurzone powietrze
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = FOG_COLOR
	env.fog_light_energy = 0.9
	env.fog_density = FOG_DENSITY
	env.fog_sun_scatter = 0.25
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.3

	env.adjustment_enabled = true
	env.adjustment_brightness = 0.97
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.05


## Chmury: kopuła doklejona do kamery, rysowana za wszystkim (shaders/clouds.gdshader). Nie jest częścią Sky, więc płynąc
## nie każe silnikowi przeliczać odbić nieba.
static func add_clouds(level: Node) -> void:
	if level.has_node("Clouds") or not ResourceLoader.exists(CLOUDS) or not ResourceLoader.exists(CLOUD_PANORAMA):
		return
	var dome := MeshInstance3D.new()
	dome.name = "Clouds"
	var ball := SphereMesh.new()
	ball.radius = 10.0
	ball.height = 20.0
	ball.radial_segments = 48
	ball.rings = 24
	var mat := ShaderMaterial.new()
	mat.shader = load(CLOUDS)
	mat.render_priority = -100
	mat.set_shader_parameter("panorama", load(CLOUD_PANORAMA))
	mat.set_shader_parameter("horizon", SKY_HORIZON)
	mat.set_shader_parameter("sun_dir", Basis.from_euler(Vector3(deg_to_rad(SUN_PITCH_DEG), deg_to_rad(SUN_YAW_DEG), 0.0)).z)
	ball.material = mat
	dome.mesh = ball
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)   # kamera jest zawsze w środku
	level.add_child(dome)


## Winieta i ziarno na wierzchu obrazu (pod HUD-em, który ma warstwy >= 1).
static func add_mood_overlay(level: Node) -> void:
	if not ResourceLoader.exists(MOOD_OVERLAY) or level.has_node("MoodOverlay"):
		return
	var layer := CanvasLayer.new()
	layer.name = "MoodOverlay"
	layer.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load(MOOD_OVERLAY)
	rect.material = mat
	layer.add_child(rect)
	level.add_child(layer)
