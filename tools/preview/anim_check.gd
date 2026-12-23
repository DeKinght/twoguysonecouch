extends Node3D
## Animacje robotnika: mierzy, czy stopy nie wchodzą w podłogę, nie wiszą nad nią i nie ślizgają się, a z oknem rysuje klatki
## każdej animacji w rzędzie (z boku i z przodu).
##   godot --headless --path . res://tools/preview/anim_check.tscn
##   godot --path . --resolution 1500x900 res://tools/preview/anim_check.tscn -- <katalog> [stan ...]

## stan -> [prędkość m/s, kucanie, w powietrzu, niesie, siedzi]
const STATES: Dictionary = {
	"idle": [0.0], "walk": [1.6], "trot": [4.5], "run": [6.5], "sprint": [8.5], "carry": [0.0, 0.0, false, true], "carry_walk": [3.0, 0.0, false, true],
	"crouch": [0.0, 1.0], "crouch_walk": [1.8, 1.0], "jump": [2.0, 0.0, true], "sit": [0.0, 0.0, false, false, true],
}
const SHOTS: int = 8
const FEET: Array[String] = ["mixamorig_LeftToeBase", "mixamorig_RightToeBase", "mixamorig_LeftFoot", "mixamorig_RightFoot"]

var bad: int = 0


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front() if not args.is_empty() else ""
	for state: String in (args if not args.is_empty() else STATES.keys()):
		_measure(state)
		if out != "":
			await _draw_state(state, out)
	print("WYNIK: ", "OK" if bad == 0 else "%d ŹLE" % bad)
	get_tree().quit(bad)


func _model(state: String) -> CharacterModel:
	var m := CharacterModel.new()
	add_child(m)
	m.setup(CharacterModel.MAIN_VARIANT)
	m.ragdoll.process_mode = Node.PROCESS_MODE_DISABLED
	m.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_set_state(m, state)
	m.set_process(false)
	for i in 90:  # rozpędzenie i koniec przejść
		_step(m, 1.0 / 60.0)
	return m


func _step(m: CharacterModel, delta: float) -> void:
	m.motion.advance(delta)
	m.anim.advance(delta)


func _set_state(m: CharacterModel, state: String) -> void:
	var s: Array = STATES[state]
	m.update_state(s[0], s[1] if s.size() > 1 else 0.0, not (s.size() > 2 and s[2]), false, s.size() > 3 and s[3], s.size() > 4 and s[4])


## Stopa, która stoi (najniższa), powinna jechać do tyłu dokładnie z prędkością marszu.
func _measure(state: String) -> void:
	var m: CharacterModel = _model(state)
	var speed: float = STATES[state][0]
	var rest: Dictionary = {}
	for b: String in FEET:
		rest[b] = m.bone_transform(b, true).origin.y
	var low: float = 9.0
	var high: float = -9.0
	var slip: float = 0.0
	var steps: int = 0
	var last: Dictionary = {}
	const DT: float = 1.0 / 60.0
	for i in 240:
		_set_state(m, state)
		_step(m, DT)
		m.skeleton.force_update_all_bone_transforms()
		var floor_y: float = 9.0
		var stand: String = ""
		var now: Dictionary = {}
		for b: String in FEET:
			now[b] = m.bone_transform(b).origin
			var h: float = now[b].y - rest[b]
			if h < floor_y:
				floor_y = h
				stand = b
		low = minf(low, floor_y)
		high = maxf(high, floor_y)
		if last.has(stand) and speed > 0.0 and floor_y < 0.012:  # w locie nic się nie ślizga
			slip += absf((now[stand].z - last[stand].z) / DT - speed)
			steps += 1
		last = now
	var part: float = slip / steps / speed if steps > 0 else 0.0
	var on_ground: bool = not state in ["jump", "sit"]
	var ok: bool = not on_ground or (low > -0.035 and high < 0.09 and part < 0.35)
	bad += int(not ok)
	print("%s %-12s podłoga od %+.3f do %+.3f m, poślizg %d%%, kroków/s %.1f" % ["OK  " if ok else "ŹLE ", state, low, high, roundi(part * 100.0), m.motion.contacts / 5.5])
	m.free()


## Miejsce na dodatkowe przygotowanie postaci (anim_sheet.gd).
func _prepare(m: CharacterModel, i: int) -> void:
	m.motion._time = i * 0.4
	while m.motion._move >= 1.0 and absf(m.motion._phase - float(i) / SHOTS) > 0.05:
		_step(m, 1.0 / 240.0)
	_step(m, 0.0001)


func _draw_state(state: String, out: String, file: String = "") -> void:
	var box := Node3D.new()
	add_child(box)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.6
	box.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	box.add_child(sun)
	for row in 2:
		var ground := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(20, 0.01, 0.02)
		ground.mesh = mesh
		ground.position = Vector3(0, -row * 1.75 - 0.005, 1)
		box.add_child(ground)
		for i in SHOTS:
			var m: CharacterModel = _model(state)
			m.reparent(box)
			m.position = Vector3((i - (SHOTS - 1) * 0.5) * 1.02, -row * 1.75, 0)
			m.rotation.y = -PI * 0.5 if row == 0 else PI + 0.35
			_prepare(m, i)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = 8.3
	cam.position = Vector3(0, -0.15, 6)
	box.add_child(cam)
	cam.make_current()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join((file if file != "" else state) + ".png"))
	box.free()
