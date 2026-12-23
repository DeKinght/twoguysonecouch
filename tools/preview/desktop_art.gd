extends "res://tools/preview/job_art.gd"
## Tapety pulpitu renderowane z modeli gry (assets/ui/tapety/<id>.webp). Kartony i klasyczną robi tools/ui/tapety.py.
## xvfb-run ... godot --path . res://tools/preview/desktop_art.tscn -- [id ...]     (potem --import)

const PX := Vector2i(1920, 1060)
const MEBLE: String = "res://assets/models/meble/%s.glb"
const NOISE: String = """
float h(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
float fbm(vec2 p){ float a = 0.5, r = 0.0; for(int i=0;i<6;i++){ r += a*n(p); p = p*2.03 + 7.1; a *= 0.5; } return r; }
"""
const DAY: String = "vec3 c = mix(vec3(0.62,0.82,0.97), vec3(0.1,0.36,0.82), pow(clamp(y,0.0,1.0),0.6)); vec2 q = d.xz/(y+0.22)*1.5; float k = smoothstep(0.5,0.72,fbm(q+3.0))*smoothstep(0.0,0.14,y); c = mix(c, mix(vec3(0.8,0.87,0.95),vec3(1.0),fbm(q*2.0+1.0)*1.3), k*0.92);"
const DUSK: String = "vec3 c = mix(vec3(1.0,0.62,0.34), vec3(0.95,0.4,0.4), smoothstep(0.0,0.16,y)); c = mix(c, vec3(0.36,0.2,0.47), smoothstep(0.1,0.5,y)); c = mix(c, vec3(1.0,0.84,0.5), smoothstep(0.996,0.9966,dot(d,sun))); c += vec3(0.5,0.26,0.08)*pow(max(dot(d,sun),0.0),40.0); vec2 q = vec2(d.x*2.0, y*14.0); c = mix(c, vec3(1.0,0.72,0.55), smoothstep(0.52,0.75,fbm(q))*0.45*smoothstep(0.02,0.1,y));"
const SPACE: String = "vec2 q = vec2(atan(d.x,-d.z), y)*2.2; vec3 c = mix(vec3(0.015,0.012,0.05), vec3(0.23,0.07,0.36), pow(fbm(q*1.3+2.0),2.2)*1.7); c = mix(c, vec3(0.05,0.25,0.42), pow(fbm(q*1.1+9.0),3.0)*1.8); vec2 s = q*70.0; float r = h(floor(s)); c += vec3(0.9,0.95,1.0)*step(0.972,r)*smoothstep(0.32,0.05,length(fract(s)-0.5))*(0.4+h(floor(s)+3.0));"
const NEON: String = "vec3 c = mix(vec3(0.93,0.2,0.52), vec3(0.13,0.04,0.29), smoothstep(0.0,0.3,y)); c = mix(c, vec3(0.03,0.015,0.1), smoothstep(0.25,0.8,y)); vec2 q = vec2(d.x, y-0.13)/-d.z; float l = length(q-vec2(0.0,0.02)); float cut = step(0.32+0.28*(1.0-smoothstep(-0.2,0.12,q.y)), fract(q.y*22.0)); cut = max(cut, step(0.07,q.y)); c += vec3(0.6,0.12,0.35)*exp(-l*5.0); if(l<0.23 && cut>0.5) c = mix(vec3(1.0,0.2,0.5), vec3(1.0,0.85,0.3), smoothstep(-0.17,0.2,q.y)); vec2 s = vec2(d.x,y)*90.0; c += vec3(1.0)*step(0.985,h(floor(s)))*smoothstep(0.3,0.05,length(fract(s)-0.5))*smoothstep(0.25,0.5,y);"
const WINTER: String = "vec3 c = mix(vec3(0.95,0.9,0.93), vec3(0.38,0.6,0.88), pow(clamp(y,0.0,1.0),0.55)); vec2 q = d.xz/(y+0.3)*1.2; c = mix(c, vec3(1.0), smoothstep(0.5,0.8,fbm(q+5.0))*0.7*smoothstep(0.0,0.1,y));"

const ROOF: float = 1.655 * Van.S   ## dach paki (kanapa na aucie)

var _vp: SubViewport
var _cam: Camera3D
var _sun: DirectionalLight3D
var _root: Node3D
var _env: Environment


func _ready() -> void:
	_vp = _viewport(PX, false)
	_cam = Camera3D.new()
	_vp.add_child(_cam)
	_cam.current = true
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	_vp.add_child(_sun)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = _env
	_vp.add_child(we)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for id: String in ["wzgorze", "plaza", "kosmos", "neon", "zima"]:
		if not only.is_empty() and not id in only:
			continue
		_root = Node3D.new()
		_vp.add_child(_root)
		await call("_" + id)
		var img: Image = await _shoot(_vp, 8)
		img.convert(Image.FORMAT_RGB8)
		img.save_webp("res://assets/ui/tapety/%s.webp" % id, true, 0.88)
		print(id)
		_root.free()
	get_tree().quit()


func _look(from: Vector3, at: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.position = from
	_cam.look_at(at)


func _light(dir: Vector3, color: Color, energy: float, ambient: Color, amb: float) -> void:
	_sun.basis = Basis.looking_at(-dir.normalized())
	_sun.light_color = color
	_sun.light_energy = energy
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = ambient
	_env.ambient_light_energy = amb


## Niebo: wielka kula bez cieniowania; `code` liczy kolor c z kierunku d (y = wysokość).
func _sky(code: String) -> void:
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, cull_front, shadows_disabled, fog_disabled; uniform vec3 sun; varying vec3 wd;" + NOISE \
			+ "void vertex(){ wd = VERTEX; } void fragment(){ vec3 d = normalize(wd); float y = d.y; " + code + " ALBEDO = pow(max(c,vec3(0.0)), vec3(2.2)); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("sun", _sun.basis.z)
	var ball := SphereMesh.new()
	ball.radius = 400.0
	ball.height = 800.0
	ball.radial_segments = 128
	ball.rings = 64
	_mesh(ball, m, _cam.position)


func _mesh(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	if mesh is SphereMesh and (mesh as SphereMesh).radius > 300.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)
	return mi


## Teren z funkcji wysokości: gładki, kolor od c0 (dół) do c1 (góra) z plamami.
func _land(height: Callable, x0: float, x1: float, z0: float, z1: float, n: int, c0: Color, c1: Color, grain: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in n + 1:
		for j in n + 1:
			var x: float = lerpf(x0, x1, i / float(n))
			var z: float = lerpf(z0, z1, j / float(n))
			st.add_vertex(Vector3(x, height.call(x, z), z))
	for i in n:
		for j in n:
			var a: int = i * (n + 1) + j
			for k: int in [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]:
				st.add_index(k)
	st.generate_normals()
	var sh := Shader.new()
	sh.code = "shader_type spatial; uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform float grain; varying vec3 w;" + NOISE \
			+ "void vertex(){ w = VERTEX; } void fragment(){ float t = fbm(w.xz*0.35)*0.65 + fbm(w.xz*vec2(9.0,9.0))*grain; ALBEDO = mix(c0, c1, clamp(t*1.5-0.25,0.0,1.0)); ROUGHNESS = 0.95; SPECULAR = 0.1; }"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("c0", c0)
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("grain", grain)
	_mesh(st.commit(), m, Vector3.ZERO).material_override = m


func _mebel(id: String, at: Vector3, turn: Vector3, size: float = 1.0) -> Node3D:
	var m: Node3D = (load(MEBLE % id) as PackedScene).instantiate()
	_root.add_child(m)
	m.position = at
	m.rotation_degrees = turn
	m.scale = Vector3.ONE * size
	return m


func _van(at: Vector3, turn: float) -> Node3D:
	var van := (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as RigidBody3D
	van.freeze = true
	_root.add_child(van)
	await get_tree().process_frame
	van.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	return van


func _wzgorze() -> void:
	_look(Vector3(0, 1.7, 13), Vector3(0, 3.1, 0), 42.0)
	_light(Vector3(-0.6, 0.9, 0.6), Color(1.0, 0.96, 0.86), 1.15, Color(0.75, 0.86, 1.0), 0.5)
	_sky(DAY)
	var hill := func(x: float, z: float) -> float:
		return 3.0 * exp(-pow((x - 4.5) / 9.0, 2) - pow((z + 3.0) / 8.0, 2)) + 2.6 * exp(-pow((x + 17.0) / 11.0, 2) - pow((z + 24.0) / 10.0, 2)) \
				+ 0.25 * sin(x * 0.35) * cos(z * 0.3)
	_land(hill, -60, 60, -60, 14, 240, Color(0.24, 0.5, 0.09), Color(0.5, 0.74, 0.16), 0.55)
	_mebel("sofa_chesterfield", Vector3(3.6, hill.call(3.6, -1.5) - 0.05, -1.5), Vector3(-8, -14, 0), 1.35)
	_mebel("lampa_stojaca", Vector3(5.7, hill.call(5.7, -2.0) - 0.05, -2.0), Vector3.ZERO, 1.3)
	_put(_root, "drzewo_lipa", Vector3(-13.5, hill.call(-13.5, -20.0) - 0.1, -20), 1.0)
	_put(_root, "drzewo_brzoza", Vector3(-17.5, hill.call(-17.5, -22.0) - 0.1, -22), 1.0)
	_put(_root, "drzewo_klon", Vector3(17.0, hill.call(17.0, -18.0) - 0.1, -18), 1.0)


func _plaza() -> void:
	_look(Vector3(0, 1.75, 9.5), Vector3(0, 1.75, 0), 40.0)
	_light(Vector3(0.45, 0.19, -1.0), Color(1.0, 0.72, 0.45), 1.5, Color(1.0, 0.75, 0.72), 0.62)
	_sky(DUSK)
	_land(func(x: float, z: float) -> float: return minf(0.0, (z + 3.5 + sin(x * 0.4) * 0.5) * 0.12) + 0.03 * sin(x * 3.0 + z * 2.0), -40, 40, -12, 10, 200, Color(0.86, 0.63, 0.42), Color(0.98, 0.81, 0.58), 0.5)
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded; uniform vec3 sun; varying vec3 w;" + NOISE + "void vertex(){ w = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; } void fragment(){ float far = clamp((-w.z-4.0)/90.0,0.0,1.0); vec3 c = mix(vec3(0.2,0.42,0.52), vec3(0.95,0.55,0.42), pow(far,0.5)); float wave = fbm(vec2(w.x*0.6, w.z*2.4)); c += (wave-0.5)*0.22; vec3 v = normalize(w-CAMERA_POSITION_WORLD); float g = exp(-pow((v.x/-v.z - sun.x/-sun.z)*7.0,2.0)); c = mix(c, vec3(1.0,0.86,0.55), g*smoothstep(0.42,0.7,fbm(vec2(w.x*1.5,w.z*5.0)))*0.95); float foam = smoothstep(-4.9,-4.2,w.z+sin(w.x*0.4)*0.5+fbm(w.xz*2.0)*0.5); c = mix(c, vec3(1.0,0.95,0.9), foam*0.8); ALBEDO = pow(max(c,vec3(0.0)),vec3(2.2)); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("sun", _sun.basis.z)
	var sea := PlaneMesh.new()
	sea.size = Vector2(800, 390)
	_mesh(sea, m, Vector3(0, -0.12, -199))
	_mebel("sofa_pastelowa", Vector3(-0.3, 0, 0.6), Vector3(0, 155, 0), 1.25)
	_mebel("parasol_plazowy", Vector3(-2.2, 0, -0.3), Vector3(0, 0, -8), 1.3)
	_mebel("flaming", Vector3(5.2, -0.1, -2.6), Vector3(0, -40, 0), 1.2)
	_mebel("beczka_piwa", Vector3(1.75, 0, 0.9), Vector3.ZERO, 1.1)


func _kosmos() -> void:
	_look(Vector3(0, 0, 9), Vector3.ZERO, 40.0)
	_light(Vector3(-0.8, 0.5, 0.7), Color(1.0, 0.93, 0.82), 1.5, Color(0.5, 0.45, 0.9), 0.45)
	_sky(SPACE)
	var sh := Shader.new()
	sh.code = "shader_type spatial; uniform vec3 ca : source_color; uniform vec3 cb : source_color; varying vec3 w;" + NOISE + "void vertex(){ w = normalize(VERTEX); } void fragment(){ float s = fbm(vec2(w.x*1.4, w.y*9.0+fbm(w.xy*3.0)*2.0)); ALBEDO = mix(ca,cb,smoothstep(0.3,0.7,s)); ROUGHNESS = 0.9; EMISSION = cb*pow(1.0-dot(NORMAL,VIEW),3.0)*0.5; }"
	for p: Array in [[Vector3(-26, 14, -60), 13.0, Color(0.85, 0.42, 0.25), Color(0.98, 0.76, 0.48)], [Vector3(30, -15, -70), 8.0, Color(0.15, 0.45, 0.6), Color(0.5, 0.85, 0.85)]]:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("ca", p[2])
		m.set_shader_parameter("cb", p[3])
		var ball := SphereMesh.new()
		ball.radius = p[1]
		ball.height = p[1] * 2.0
		ball.radial_segments = 96
		ball.rings = 48
		_mesh(ball, m, p[0])
	var ring := TorusMesh.new()
	ring.inner_radius = 17.0
	ring.outer_radius = 23.0
	ring.rings = 128
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.95, 0.8, 0.6, 0.55)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var r := _mesh(ring, rm, Vector3(-26, 14, -60))
	r.scale.y = 0.02
	r.rotation_degrees = Vector3(18, 0, 22)
	_mebel("sofa_chesterfield", Vector3(1.0, -0.9, 0), Vector3(14, -28, 12), 1.15)
	_mebel("pudlo_jego", Vector3(3.8, 1.0, -1.0), Vector3(30, 20, 40), 1.1)
	_mebel("pudlo_jej", Vector3(-1.9, 1.5, -2.0), Vector3(-20, 60, 25), 1.1)
	_mebel("lampa_stojaca", Vector3(-1.4, -1.7, -0.6), Vector3(10, 0, 58), 1.0)
	_mebel("monstera", Vector3(3.7, -1.6, 0.4), Vector3(-15, 0, -35), 1.0)
	_mebel("beczka_piwa", Vector3(0.6, 1.8, -1.5), Vector3(50, 0, 20), 0.9)


func _neon() -> void:
	_look(Vector3(0, 2.6, 13), Vector3(0, 2.75, 0), 42.0)
	_light(Vector3(-0.4, 0.5, 1.0), Color(1.0, 0.45, 0.8), 0.75, Color(0.45, 0.3, 0.95), 0.7)
	_sky(NEON)
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded; varying vec3 w; void vertex(){ w = VERTEX; } void fragment(){ vec2 g = abs(fract(w.xz/2.6-0.5)-0.5)/fwidth(w.xz/2.6); float road = smoothstep(3.7,3.75,abs(w.x)); float l = (1.0-clamp(min(g.x,g.y)/1.7,0.0,1.0))*road; float edge = smoothstep(0.1,0.03,abs(abs(w.x)-3.7)); float dash = step(abs(w.x),0.09)*step(0.5,fract(w.z/5.0)); float far = clamp(-w.z/230.0,0.0,1.0); vec3 c = mix(vec3(0.045,0.015,0.12), vec3(0.03,0.02,0.07), 1.0-road); c = mix(c, vec3(0.2,0.9,1.0), max(l*0.8, edge)); c = mix(c, vec3(1.0,0.85,0.35), dash); c = mix(c, vec3(0.93,0.2,0.52), pow(far,1.3)); ALBEDO = pow(c,vec3(2.2)); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	var p := PlaneMesh.new()
	p.size = Vector2(700, 420)
	_mesh(p, m, Vector3(0, 0, -190))
	# Góry po bokach.
	var hm := ShaderMaterial.new()
	hm.shader = Shader.new()
	hm.shader.code = "shader_type spatial; render_mode unshaded; varying vec3 w;" + "void vertex(){ w = VERTEX; } void fragment(){ vec2 g = abs(fract(w.xz/5.0-0.5)-0.5)/fwidth(w.xz/5.0); float l = 1.0-clamp(min(g.x,g.y)/1.6,0.0,1.0); vec3 c = mix(vec3(0.06,0.02,0.15), vec3(0.75,0.2,0.85), l*0.75); ALBEDO = pow(c,vec3(2.2)); }"
	for side: float in [-1.0, 1.0]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5 + int(side)
		var n := FastNoiseLite.new()
		n.seed = 8 + int(side)
		n.frequency = 0.035
		_land(func(x: float, z: float) -> float: return maxf(0.0, (n.get_noise_2d(x, z) + 0.45) * 17.0 * smoothstep(20.0, 45.0, absf(x))) - 0.1,
				20.0 if side > 0 else -95.0, 95.0 if side > 0 else -20.0, -115, -40, 30, Color.BLACK, Color.BLACK, 0.0)
		(_root.get_child(_root.get_child_count() - 1) as MeshInstance3D).material_override = hm
	var van: Node3D = await _van(Vector3(0, 0.05, 1.0), 180)
	for x: float in [-1.0, 1.0]:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.2, 0.3)
		o.light_energy = 1.5
		o.omni_range = 4.0
		van.add_child(o)
		o.global_position = Vector3(x, 0.7, 5.4)
	_mebel("sofa_pastelowa", Vector3(0, ROOF, 2.0), Vector3(0, 180, 0), 1.2)


func _zima() -> void:
	_look(Vector3(0, 2.2, 15), Vector3(0, 3.6, 0), 42.0)
	_light(Vector3(-0.7, 0.65, 0.6), Color(1.0, 0.9, 0.78), 1.0, Color(0.72, 0.82, 1.0), 0.6)
	_sky(WINTER)
	var n := FastNoiseLite.new()
	n.seed = 21
	n.frequency = 0.013
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 4
	_land(func(x: float, z: float) -> float: return (n.get_noise_2d(x, z) + 0.75) * 34.0 * smoothstep(-70.0, -130.0, z) - 2.0, -190, 190, -200, -65, 180, Color(0.36, 0.45, 0.62), Color(0.93, 0.96, 1.0), 0.35)
	var ground := func(x: float, z: float) -> float:
		return 0.5 * sin(x * 0.13 + 1.0) * cos(z * 0.1) * smoothstep(3.0, 9.0, absf(z - 2.0)) + smoothstep(-12.0, -60.0, z) * 5.0
	_land(ground, -90, 90, -80, 16, 220, Color(0.82, 0.88, 0.97), Color(1.0, 1.0, 1.0), 0.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 46:
		var z: float = rng.randf_range(-55, -9)
		var x: float = rng.randf_range(-1.0, 1.0) * (14.0 - z * 0.75)
		_put(_root, ["drzewo_swierk", "drzewko_swierk", "drzewo_sosna"][rng.randi() % 3], Vector3(x, ground.call(x, z) - 0.1, z), rng.randf_range(0.9, 1.5))
	await _van(Vector3(3.2, 0.0, 2.0), -62)
	_mebel("sofa_chesterfield", Vector3(4.6, ROOF, 1.25), Vector3(0, 28, 0), 1.1)
	_mebel("pingwin_roman", Vector3(-2.6, 0.0, 5.0), Vector3(0, 25, 0), 1.2)
	var flake := SphereMesh.new()
	flake.radius = 0.035
	flake.height = 0.07
	flake.radial_segments = 8
	flake.rings = 4
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 260:
		var f := _mesh(flake, fm, Vector3(rng.randf_range(-10, 10), rng.randf_range(0, 10), rng.randf_range(-6, 11)))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
