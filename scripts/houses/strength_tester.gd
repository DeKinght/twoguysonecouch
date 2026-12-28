class_name StrengthTester
extends Area3D
## Siłomierz MAX-O-METER: pasek mocy jeździ w górę i w dół, [użyj] w odpowiedniej chwili = młot, krążek leci pod gwiazdę.
## Liczy się moment naciśnięcia u tego, kto uderza; wynik rozsyła host, więc krążek leci u wszystkich tak samo.
## Przód = +Z, spód w (0, 0, 0). Model wieży: tools/buildings/gymkit.py (striker), krążek i młot rusza ten skrypt.

const LOW: float = 0.95                   ## skala: od do [m]
const HIGH: float = 3.70
const REST: float = 0.42
const BELL: float = 0.93                  ## od tej mocy dzwoni
const PERIOD: float = 1.15                ## pół cyklu paska [s]
const NEAR: float = 7.0
const RAIL: float = -0.185
const TEXTS: Array = [
	["A wet napkin hits harder.", "The puck didn't notice. Neither did we."],
	["Level, Kyle. Kyle's sorry.", "That would've annoyed a fly."],
	["Enough for an office chair. Without the wheels.", "An office chair! One."],
	["Dad strength. The neighbors heard the grunt.", "Dad, leave it. Dad."],
	["Gym bro! Somebody in the ring nodded.", "Strong. Your shirt's a size smaller."],
	["The forklift wants your autograph.", "Almost! The bell broke a sweat."],
	["DING! That couch will walk to the van by itself.", "DING! Wanda dropped her knitting needles.", "DING! Your prize, back pain."]]
const CODE: String = """shader_type spatial;
render_mode unshaded;
uniform float level;
uniform float flash;
void fragment() {
	float y = 1.0 - UV.y;
	vec2 c = vec2(UV.x, fract(y * 34.0));
	float led = smoothstep(0.5, 0.42, abs(c.x - 0.5)) * smoothstep(0.42, 0.34, abs(c.y - 0.5));
	vec3 hue = mix(vec3(0.15, 0.9, 0.35), vec3(1.0, 0.75, 0.1), smoothstep(0.3, 0.6, y));
	hue = mix(hue, vec3(1.0, 0.16, 0.1), smoothstep(0.75, 0.93, y));
	float on = max(step(y, level), flash);
	ALBEDO = mix(vec3(0.02), hue * (0.12 + 1.5 * on), led);
}"""

var busy: float = 0.0
var best: int = 0

var _t: float = 0.0
var _mat: ShaderMaterial
var _puck: Node3D
var _mallet: Node3D
var _score: Label3D
var _flash: float = 0.0
var _rest: Transform3D


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.9, 1.10)
	cs.shape = box
	cs.position = Vector3(0, 0.95, 0.14)
	add_child(cs)
	var bar := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, HIGH - LOW)
	bar.mesh = quad
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = CODE
	bar.material_override = _mat
	bar.position = Vector3(0.175, (HIGH + LOW) * 0.5, -0.236)
	bar.visibility_range_end = 30.0
	add_child(bar)
	_puck = _model("zab_krazek")
	_puck.position = Vector3(0, REST, RAIL)
	_mallet = _model("zab_mlot")
	var up := Vector3(0.06, -0.78, 0.53).normalized()
	var side := up.cross(Vector3.FORWARD).normalized()
	_rest = Transform3D(Basis(side, up, side.cross(up)), Vector3(-0.44, 1.02, -0.10))
	_mallet.transform = _rest
	_score = Label3D.new()
	_score.font = load("res://assets/ui/fonts/terminal.ttf")
	_score.font_size = 64
	_score.pixel_size = 0.0022
	_score.outline_size = 0
	_score.shaded = false
	_score.modulate = Color(1.0, 0.82, 0.25)
	_score.position = Vector3(0, 0.80, -0.196)
	_score.visibility_range_end = 20.0
	_score.text = "000"
	add_child(_score)


func _model(file: String) -> Node3D:
	var n := (load("res://assets/models/zlecenia/%s.glb" % file) as PackedScene).instantiate() as Node3D
	add_child(n)
	WalkinShell.dress(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 30.0
	return n


## Moc paska w tej chwili (0..1): na górze jest tylko przez mgnienie.
func power() -> float:
	return pow(0.5 - 0.5 * cos(PI * _t / PERIOD), 1.5)


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	if busy > 0.0:
		busy = maxf(busy - delta, 0.0)
	else:
		_t = fposmod(_t + delta, PERIOD * 2.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > 900.0:
		return
	_mat.set_shader_parameter("level", power())
	_mat.set_shader_parameter("flash", 1.0 if _flash > 0.0 and fposmod(_flash * 8.0, 1.0) < 0.5 else 0.0)


func interact_text() -> String:
	return "" if busy > 0.0 else "Swing the hammer"


func interact() -> void:
	if busy > 0.0:
		return
	if multiplayer.is_server():
		_server_hit(multiplayer.get_unique_id(), power())
	else:
		_rpc_ask.rpc_id(1, power())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask(force: float) -> void:
	if multiplayer.is_server():
		_server_hit(multiplayer.get_remote_sender_id(), force)


func _server_hit(peer: int, force: float) -> void:
	if busy > 0.0 or not is_finite(force):
		return
	force = clampf(force, 0.0, 1.0)
	HeistSession.noise(global_position, 0.45, "gym hammer")
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_hit(peer, force, randi() & 0xFFFF)
	else:
		_rpc_hit.rpc(peer, force, randi() & 0xFFFF)


@rpc("authority", "call_local", "reliable")
func _rpc_hit(peer: int, force: float, roll: int) -> void:
	busy = 3.0
	var tw := create_tween()
	_mallet.transform = Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.55, 1.08))
	tw.tween_property(_mallet, "rotation:x", -1.85, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(_land.bind(peer, force, roll))
	tw.tween_interval(0.35)
	tw.tween_callback(func() -> void: _mallet.transform = _rest)


func _land(peer: int, force: float, roll: int) -> void:
	_sound("domy/worek", 3.0, 0.8, 26.0)
	_sound("sprzet/bonk", 0.0, 0.7 + 0.5 * force, 26.0)
	var bell: bool = force >= BELL
	var top: float = lerpf(LOW, HIGH, force) if not bell else HIGH + 0.52
	var up: float = 0.22 + 0.45 * force
	var tw := create_tween()
	tw.tween_property(_puck, "position:y", top, up).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(_top.bind(peer, force, roll, bell))
	tw.tween_interval(0.12 if bell else 0.3)
	tw.tween_property(_puck, "position:y", REST, 0.3 + 0.5 * force).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_puck, "position:y", REST + 0.10, 0.10).set_ease(Tween.EASE_OUT)
	tw.tween_property(_puck, "position:y", REST, 0.10).set_ease(Tween.EASE_IN)


func _top(peer: int, force: float, roll: int, bell: bool) -> void:
	var points: int = 999 if bell else int(force * 990.0)
	best = maxi(best, points)
	_score.text = "%03d" % points
	if bell:
		_flash = 2.2
		_sound("items/gong", 3.0, 1.25, 45.0)
		GearFx.confetti(get_tree(), global_position + Vector3.UP * (HIGH + 0.6) + global_basis.z * 0.3, (global_basis.z + Vector3.UP * 0.6).normalized())
	var lines: Array = TEXTS[6] if bell else TEXTS[clampi(int(force / BELL * 6.0), 0, 5)]
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if peer == multiplayer.get_unique_id() or (me != null and me.global_position.distance_to(global_position) < NEAR):
		get_tree().call_group("hud", "show_alert", lines[roll % lines.size()], "CartoonPanel")


func _sound(file: String, db: float, pitch: float, far: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/audio/%s.wav" % file)
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 5.0
	p.max_distance = far
	p.bus = &"Effects"
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
