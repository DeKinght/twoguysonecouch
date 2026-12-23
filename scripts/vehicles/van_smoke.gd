class_name VanSmoke
extends Node3D
## Dym spod tylnych opon dostawczaka: gdy jedzie bokiem albo stoją zablokowane koła (ręczny).
## Na trawie i ziemi zamiast dymu leci kurz. Liczone u każdego z replikowanego Van.net_skid.

const SMOKE: Color = Color(0.86, 0.85, 0.84)
const DUST: Color = Color(0.55, 0.43, 0.3)
const START: float = 0.3      ## od takiego tarcia opon zaczyna się dymić

var van: Van
var _puffs: Array[CPUParticles3D] = []
var _amount: float = 0.0


func setup(owner_van: Van) -> void:
	van = owner_van
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.disable_receive_shadows = true
	mat.albedo_texture = _puff_texture()
	mat.proximity_fade_enabled = true      # miękko przy ziemi i karoserii
	mat.proximity_fade_distance = 0.5
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 0.4
	mat.distance_fade_max_distance = 2.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat

	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.08, Color(1, 1, 1, 0.26))
	fade.add_point(0.45, Color(1, 1, 1, 0.15))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var grow := Curve.new()
	grow.max_value = 1.0
	grow.add_point(Vector2(0.0, 0.24))
	grow.add_point(Vector2(0.35, 0.6))
	grow.add_point(Vector2(1.0, 1.0))

	for side: float in [1.0, -1.0]:
		var p := CPUParticles3D.new()
		p.name = "Smoke" + ("L" if side > 0.0 else "R")
		p.mesh = quad
		p.emitting = false
		p.amount = 150               # gęsto, żeby przy 60 km/h była smuga, a nie kulki
		p.lifetime = 1.7
		p.local_coords = false          # zostaje za autem
		p.position = Vector3(Van.TRACK_U * side, 0.05, Van.AXLE_R_U - 0.12) * Van.S
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.24
		p.direction = Vector3.UP
		p.spread = 55.0
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 1.7
		p.gravity = Vector3(0, 0.55, 0)
		p.damping_min = 0.8
		p.damping_max = 1.6
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_min = -35.0
		p.angular_velocity_max = 35.0
		p.scale_amount_min = 1.8
		p.scale_amount_max = 3.4
		p.scale_amount_curve = grow
		p.color_ramp = fade
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_puffs.append(p)


## Kłębek: miękkie koło pogryzione szumem.
func _puff_texture() -> Texture2D:
	var n: int = 96
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.022
	noise.fractal_octaves = 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d: float = Vector2(x - n * 0.5, y - n * 0.5).length() / (n * 0.5)
			var a: float = clampf(1.0 - d + noise.get_noise_2d(x, y) * 0.4, 0.0, 1.0) * clampf((1.0 - d) * 4.0, 0.0, 1.0)
			var shade: float = 0.9 + noise.get_noise_2d(x + 200, y) * 0.25
			img.set_pixel(x, y, Color(shade, shade, shade, smoothstep(0.0, 1.0, a)))
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	if van == null:
		return
	var want: float = clampf(inverse_lerp(START, 0.9, van.net_skid.y), 0.0, 1.0)
	if van.net_skid.z > 0.5:   # po trawie kurzy się od samej jazdy
		want = maxf(want, clampf((absf(van.net_speed) - 3.0) / 14.0, 0.0, 0.45))
	_amount = move_toward(_amount, want, delta * (5.0 if want > _amount else 3.0))
	var tone: Color = DUST if van.net_skid.z > 0.5 else SMOKE
	tone.a = lerpf(0.35, 1.0, _amount)
	for p in _puffs:
		p.emitting = _amount > 0.05
		p.color = tone
