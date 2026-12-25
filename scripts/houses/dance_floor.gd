class_name DanceFloor
extends Node3D
## Świecący parkiet klubu: płyty pulsują w rytm, zapalają się pod nogami i gaszą powoli za tancerzem.
## Minigra: jedna płyta miga na złoto - kto na nią wejdzie, nabija combo; za długo pusto i licznik się zeruje.
## Każdy gracz liczy u siebie z tego, co i tak widzi (gracze + węzły z grupy "dancers").

const COLS: int = 6
const ROWS: int = 4
const HEIGHT: float = 0.7                 ## wyżej niż tyle nad płytami już się nie tańczy
const BEATS: float = 12.0                 ## tyle uderzeń na dojście do złotej płyty
const PARTY: int = 10                     ## co tyle punktów leci "drop"
const CODE: String = """shader_type spatial;
render_mode cull_back;
uniform float heat[24];
uniform float beat;
uniform float flash;
uniform int gold = -1;
vec3 hue(float h) { return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
	vec2 g = UV * vec2(6.0, 4.0);
	ivec2 c = ivec2(floor(g));
	int id = clamp(c.y * 6 + c.x, 0, 23);
	vec2 f = fract(g);
	vec2 d = min(f, 1.0 - f);
	float edge = smoothstep(0.02, 0.05, min(d.x, d.y));
	float inner = 0.55 + 0.45 * smoothstep(0.0, 0.5, min(d.x, d.y));
	float step_ = floor(beat);
	float phase = fract(sin(float(id) * 12.9898 + mod(floor(step_ / 2.0), 64.0) * 78.233) * 43758.5453);
	float on = step(0.62, phase) * (0.35 + 0.65 * exp(-3.0 * fract(beat)));
	vec3 base = mix(vec3(0.95, 0.12, 0.55), vec3(0.15, 0.35, 1.0), hue(phase).r);
	vec3 col = base * on * 0.85 + vec3(0.02, 0.02, 0.06);
	float h = heat[id];
	col = mix(col, hue(fract(float(id) * 0.13 + step_ * 0.07)) * 1.7 + 0.15, h);
	if (id == gold) {
		col = mix(vec3(0.5, 0.28, 0.02), vec3(1.7, 1.15, 0.25), 0.5 + 0.5 * sin(TIME * 9.0));
	}
	col = mix(col, vec3(1.5), flash);
	ALBEDO = vec3(0.03) + col * 0.10;
	EMISSION = col * inner * edge;
	ROUGHNESS = 0.18;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}"""

@export var size: Vector2 = Vector2(4.8, 3.2)
@export var screen: Vector3               ## środek wyświetlacza combo (napis z obu stron)
@export var depth: float = 0.072

var combo: int = 0
var best: int = 0

var _mat: ShaderMaterial
var _heat := PackedFloat32Array()
var _gold: int = -1
var _left: float = 0.0
var _flash: float = 0.0
var _labels: Array[Label3D] = []
var _ding: AudioStreamPlayer3D


func _ready() -> void:
	_heat.resize(COLS * ROWS)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	mi.mesh = plane
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = CODE
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0
	add_child(mi)
	_ding = AudioStreamPlayer3D.new()
	_ding.stream = load("res://assets/audio/domy/dzwonek.wav")
	_ding.volume_db = -5.0
	_ding.max_distance = 18.0
	_ding.bus = &"Effects"
	add_child(_ding)
	for side: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.font = load("res://assets/ui/fonts/terminal.ttf")
		l.font_size = 72
		l.pixel_size = 0.0022
		l.outline_size = 0
		l.shaded = false
		l.modulate = Color(1.0, 0.35, 0.75)
		l.visibility_range_end = 20.0
		add_child(l)
		l.position = screen - position + Vector3(0, 0, side * depth)
		l.rotation.y = 0.0 if side > 0.0 else PI
		_labels.append(l)
	_next()
	_write()


## Numer płyty pod punktem świata albo -1.
func tile_at(p: Vector3) -> int:
	var q: Vector3 = to_local(p)
	if absf(q.x) >= size.x * 0.5 or absf(q.z) >= size.y * 0.5 or q.y < -0.3 or q.y > HEIGHT:
		return -1
	return int((q.z / size.y + 0.5) * ROWS) * COLS + int((q.x / size.x + 0.5) * COLS)


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > 900.0:
		return
	for i in _heat.size():
		_heat[i] = maxf(_heat[i] - delta * 1.1, 0.0)
	for n: Node in get_tree().get_nodes_in_group("dancers"):
		var t: int = tile_at((n as Node3D).global_position)
		if t >= 0:
			_heat[t] = 1.0
	for n: Node in get_tree().get_nodes_in_group("players"):
		var t: int = tile_at((n as Node3D).global_position)
		if t >= 0:
			_heat[t] = 1.0
			if t == _gold:
				_hit()
	_left -= delta
	if _left <= 0.0:
		if combo > 0:
			combo = 0
			_write()
		_next()
	_flash = maxf(_flash - delta * 2.0, 0.0)
	_mat.set_shader_parameter("heat", _heat)
	_mat.set_shader_parameter("beat", DiscoLights.beat())
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("gold", _gold)


func _hit() -> void:
	combo += 1
	best = maxi(best, combo)
	_ding.pitch_scale = 0.9 + 0.06 * float(mini(combo, 16))
	_ding.play()
	if combo % PARTY == 0:
		_flash = 1.0
		get_tree().call_group("disco", "burst")
	_next()
	_write()


func _next() -> void:
	var before: int = _gold
	while _gold == before:
		_gold = randi() % (COLS * ROWS)
	_left = BEATS * 60.0 / DiscoLights.BPM


func _write() -> void:
	var t: String = "COMBO x%d" % combo if combo > 0 else ("BEST x%d" % best if best > 0 else "STEP ON GOLD")
	for l: Label3D in _labels:
		l.text = t
		l.modulate = Color(1.0, 0.82, 0.25) if combo >= 5 else Color(1.0, 0.35, 0.75)
