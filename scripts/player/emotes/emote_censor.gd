class_name EmoteCensor
extends MeshInstance3D
## Pikseloza na to, czego w grze nie pokazujemy: kwadrat zawsze przodem do kamery, rysowany nad ciałem. Każdy duży piksel bierze kolor ekranu
## ze swojego środka, a bliżej środka miesza go z losową skórą, która miga kilka razy na sekundę - widać cenzurę, a pod nią i tak nic nie ma.

const SIZE := Vector2(0.27, 0.24)
const BLOCKS := Vector2(8.0, 7.0)
const SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, ambient_light_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 size;
uniform vec2 blocks;
uniform float amount;

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 mid = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	mid -= normalize(mid) * 0.13;                  // przed ubraniem, bliżej kamery
	VERTEX = mid + vec3((UV.x - 0.5) * size.x, (0.5 - UV.y) * size.y, 0.0);
}

void fragment() {
	vec2 cell = floor(UV * blocks);
	vec2 mid = (cell + 0.5) / blocks;
	vec2 per = vec2(dFdx(SCREEN_UV.x) / dFdx(UV.x), dFdy(SCREEN_UV.y) / dFdy(UV.y));
	vec3 under = texture(screen, SCREEN_UV + (mid - UV) * per).rgb;
	float tick = floor(TIME * 7.0);
	float n = noise(cell + tick * 3.7);
	float away = length((mid - 0.5) * vec2(2.0, 2.0));
	vec3 skin = mix(vec3(0.62, 0.27, 0.16), vec3(0.98, 0.66, 0.47), n);
	ALBEDO = mix(under, skin, (1.0 - smoothstep(0.45, 1.0, away)) * (0.55 + 0.45 * noise(cell.yx + tick)));
	// Poszarpany brzeg: rogi i co któryś skrajny piksel wypadają.
	if (away > 1.02 + 0.25 * noise(cell * 1.7 + tick) || noise(cell + 9.1) > amount * 1.01) {
		discard;
	}
}
"""

static var _shader: Shader


func _init() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.render_priority = 10                       # nad strumieniem
	m.set_shader_parameter("size", SIZE)
	m.set_shader_parameter("blocks", BLOCKS)
	var quad := QuadMesh.new()
	quad.size = SIZE
	quad.material = m
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.5
	visible = false


## amount 0..1: piksele wskakują po kolei. Od tyłu nie ma czego zasłaniać.
func show_at(at: Vector3, front: Vector3, amount: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	visible = amount > 0.01 and (cam == null or (cam.global_position - at).normalized().dot(front) > -0.15)
	global_position = at
	(mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("amount", amount)
