class_name PipeOrgan
extends Node3D
## Piszczałki organów (dom pogrzebowy): gdy ktoś gra (zabawka "organy", fx "organ"), podskakują do melodii i puszczają parę.
## Stoją w rzędzie wzdłuż osi X, środek rzędu w (0, 0, 0), przód = +Z.

const TIME: float = 6.0
const BEAT: float = 0.23

@export var heights: PackedFloat32Array
@export var gap: float = 0.155
@export var pipes: Array[PackedScene]     ## inne piszczałki na zmianę (klaksony na złomowisku); puste = organy

var playing: float = 0.0

var _pipes: Array[Node3D] = []
var _jump: PackedFloat32Array
var _next: float = 0.0
var _step: int = 0


func _ready() -> void:
	add_to_group("organ")
	_jump.resize(heights.size())
	for i in heights.size():
		var look: PackedScene = pipes[i % pipes.size()] if not pipes.is_empty() else load("res://assets/models/zlecenia/zab_piszczalka%s.glb" % ("" if i % 2 == 0 else "_b"))
		var p := look.instantiate() as Node3D
		add_child(p)
		WalkinShell.dress(p)
		p.position.x = (i - (heights.size() - 1) * 0.5) * gap
		p.scale.y = heights[i]
		_pipes.append(p)
	set_process(false)


func play(_roll: int) -> void:
	playing = TIME
	_next = 0.0
	_step = 0
	set_process(true)


func _process(delta: float) -> void:
	playing = maxf(playing - delta, 0.0)
	_next -= delta
	if playing > 0.0 and _next <= 0.0:
		_next = BEAT * (1.0 if _step % 4 != 3 else 2.0)
		var n: int = _pipes.size()
		for k in ([_step % n, n - 1 - _step % n] if _step % 3 == 0 else [(_step * 5 + 2) % n]):
			_jump[k] = 1.0
			_puff(k)
		_step += 1
	var still: bool = true
	for i in _pipes.size():
		_jump[i] = maxf(_jump[i] - delta * 3.4, 0.0)
		var j: float = sin(PI * (1.0 - _jump[i])) if _jump[i] > 0.0 else 0.0
		_pipes[i].position.y = 0.13 * j
		_pipes[i].scale = Vector3(1.0 - 0.10 * j, heights[i] * (1.0 + 0.06 * j), 1.0 - 0.10 * j)
		still = still and _jump[i] <= 0.0
	if playing <= 0.0 and still:
		set_process(false)


func _puff(i: int) -> void:
	var c := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.045
	ball.height = 0.09
	ball.radial_segments = 8
	ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.98, 0.94, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	ball.material = mat
	c.mesh = ball
	c.amount = 5
	c.lifetime = 0.8
	c.one_shot = true
	c.explosiveness = 0.9
	c.direction = Vector3.UP
	c.spread = 18.0
	c.initial_velocity_min = 0.5
	c.initial_velocity_max = 1.1
	c.gravity = Vector3(0, 0.3, 0)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	c.color_ramp = ramp
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)
	c.position = Vector3(_pipes[i].position.x, heights[i] + 0.05, 0.0)
	c.emitting = true
	c.finished.connect(c.queue_free)
