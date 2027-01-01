class_name SpeedReport
extends Node
## Test prędkości na komputerze gracza (F3, potem F2): kilkanaście sekund pomiarów w miejscu, w którym się stoi, i wynik do schowka.
## Licznik F3 mówi tylko, że jest wolno. Tu widać, co to robi: części obrazu wyłączają się po kolei i patrzymy, ile karta oddaje,
## krok fizyki dzieli się na gałęzie sceny, a Windows mówi, ile karty zabierają inne programy (najczęściej otwarty edytor).
## Zmienia tylko obraz u tego gracza i na końcu wszystko przywraca.

signal said(text: String)                ## postęp i zakończenie dla F3
signal done

const CALM: float = 6.0                  ## [s] zwykłej gry mierzonej na początku
const LOOK: float = 0.45                 ## [s] pomiaru jednej wyłączonej części
const SETTLE: int = 5                    ## klatek na odświeżenie cieni po zmianie; czas karty i tak przychodzi z opóźnieniem
const LAMPS_TO: float = 45.0             ## dalsze lampy nie mają cieni [m]
const WORST: int = 5                     ## tyle najgorszych kroków fizyki opisujemy

## Ile czego Windows mówi o karcie: E = zajętość według programu, M = pamięć, G = programy Godota. Nazw innych programów nie zbieramy.
const ASK_WINDOWS: String = "$ErrorActionPreference='SilentlyContinue';" \
	+ "Get-Process -Name '*godot*' | ForEach-Object { 'G|' + $_.Id };" \
	+ "Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine | Where-Object { $_.UtilizationPercentage -gt 0 } | ForEach-Object { 'E|' + $_.Name + '|' + $_.UtilizationPercentage };" \
	+ "Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory | ForEach-Object { 'M|' + $_.Name + '|' + $_.DedicatedUsage + '|' + $_.SharedUsage }"


## Znacznik między gałęziami sceny: różnica czasu między sąsiednimi to koszt gałęzi. Node3D, bo sąsiadami bywają same Node3D.
class Mark extends Node3D:
	var what: String = ""
	var report: SpeedReport
	func _physics_process(_delta: float) -> void:
		report._passed(what)


class Last extends Node:
	var at_physics: int = 0
	var at_process: int = 0
	func _physics_process(_delta: float) -> void:
		at_physics = Time.get_ticks_usec()
	func _process(_delta: float) -> void:
		at_process = Time.get_ticks_usec()


var _out := PackedStringArray()
var _marks: Array[Node] = []
var _last: Last
var _on: bool = false
var _step_at: int = 0                    ## 0 = żaden krok nie trwa
var _prev: int = 0
var _parts: Dictionary = {}              ## gałąź -> ms w tym kroku
var _steps: Array = []                   ## [razem, skrypty, silnik, gałęzie]
var _frame_at: int = 0
var _draw_at: int = 0
var _drawn_at: int = 0
var _frames: Array = []                  ## [cała klatka, skrypty, rysowanie z czekaniem na kartę, reszta]
var _windows: Array = []
var _task: int = -1
var _vp: Viewport


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = get_viewport()
	_run()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _run() -> void:
	var level: Node = get_tree().current_scene
	if level == null:
		done.emit()
		return
	var dyn: Node = level.get_node_or_null("DynamicResolution")
	if dyn != null:
		dyn.set_process(false)           # rozdzielczość ma się nie zmieniać w trakcie
	_header(level)
	var meter := Settings.get_node("SpeedMeter") as SpeedMeter
	meter.watching = false               # nvidia-smi też potrafi na chwilę zatrzymać kartę
	await _normal(level)
	if is_instance_valid(level):
		await _movers(level)
	if is_instance_valid(level):
		await _picture(level)
	if OS.get_name() == "Windows" and OS.is_debug_build():     # dopiero teraz: samo pytanie zajmuje procesor na parę sekund
		_task = WorkerThreadPool.add_task(_ask_windows, false, "speed report")
		said.emit("Speed test: asking Windows about other programs...")
		while not WorkerThreadPool.is_task_completed(_task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_out.append_array(programs_text(_windows, OS.get_process_id()))
	if is_instance_valid(dyn):
		dyn.set_process(true)
	meter.watching = Settings._perf_layer.visible
	var text: String = "\n".join(_out)
	var file := FileAccess.open("user://speed_report.txt", FileAccess.WRITE)
	if file != null:
		file.store_string(text)
	DisplayServer.clipboard_set(text)
	said.emit("Speed test done. The result is copied: paste it with Ctrl+V.")
	done.emit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _header(level: Node) -> void:
	_out.append("SPEED TEST  %s  %s" % [Time.get_datetime_string_from_system(), level.name])
	var size: Vector2i = DisplayServer.window_get_size()
	_out.append("%s, %s, editor attached: %s, %s mode, players %d, guest: %s" % [OS.get_name(), "debug" if OS.is_debug_build() else "release",
		EngineDebugger.is_active(), "creative" if Company.creative else "normal", get_tree().get_nodes_in_group("players").size(), not multiplayer.is_server()])
	_out.append("%s %dx%d, 3D scale %.2f, quality %d%s, edges %s, fog %d m, card %s" % [
		"full screen" if DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN else "window", size.x, size.y, _vp.scaling_3d_scale,
		Settings.quality_level(), " auto" if Settings.quality == 0 else "", Settings.EDGE_NAMES[Settings.edges].to_lower(), Settings.fog_far,
		RenderingServer.get_video_adapter_name()])
	_out.append("video memory %d MB (images %d, meshes %d). %s" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		(Settings.get_node("SpeedMeter") as SpeedMeter).text().replace("\n", ". ")])
	_out.append(ram_text(OS.get_memory_info(), OS.get_static_memory_usage()))
	var things: Array[Node] = get_tree().get_nodes_in_group("grabbables")
	var build := BuildWorld.of(get_tree())
	var cam: Camera3D = _vp.get_camera_3d()
	_out.append("things %d (awake %d), furniture from the list %d, camera %s" % [things.size(), things.filter(func(g: Node) -> bool:
		return g is RigidBody3D and not (g as RigidBody3D).sleeping and not (g as RigidBody3D).freeze).size(),
		build.pieces().size() if build != null else 0, cam.global_position.snapped(Vector3.ONE * 0.1) if cam != null else Vector3.ZERO])
	var awake: Array[Node] = get_tree().get_nodes_in_group(Grabbable.THINGS).filter(func(g: Node) -> bool:
		return not (g as Grabbable).sleeping and not (g as Grabbable).freeze)
	for it: Grabbable in awake.slice(0, 8):
		_out.append("  not asleep: %s/%s, %s" % [it.get_parent().name, it.name, it.why_awake()])


## Zwykła pamięć: gdy jej brakuje, Windows odkłada programy na dysk i wszystko staje na dziesiątki milisekund, także fizyka.
static func ram_text(info: Dictionary, game: int) -> String:
	const GB: float = 1073741824.0
	var free: float = minf(info.get("free", 0), info.get("available", 0)) if OS.get_name() == "Windows" else float(info.get("available", 0))     # tam "available" liczy też plik wymiany
	return "computer memory %.1f GB, free %.1f GB, this game about %.1f GB" % [float(info.get("physical", 0)) / GB, free / GB, game / GB]


# --- Zwykła gra: z czego składa się klatka i krok fizyki ---------------------------------------------------

func _normal(level: Node) -> void:
	said.emit("Speed test: stand still for half a minute...")
	_put_marks(level)
	get_tree().physics_frame.connect(_step_begins)
	get_tree().process_frame.connect(_frame_begins)
	RenderingServer.frame_pre_draw.connect(_draw_begins)
	RenderingServer.frame_post_draw.connect(_draw_ends)
	await _wait(0.5)
	_on = true
	await _wait(CALM)
	_on = false
	get_tree().physics_frame.disconnect(_step_begins)
	get_tree().process_frame.disconnect(_frame_begins)
	RenderingServer.frame_pre_draw.disconnect(_draw_begins)
	RenderingServer.frame_post_draw.disconnect(_draw_ends)
	for m: Node in _marks:
		if is_instance_valid(m):
			m.queue_free()
	_marks.clear()
	_last.queue_free()
	_out.append("")
	_out.append("FRAME ms (middle / worst 5%% / worst), %d frames in %.0f s" % [_frames.size(), CALM])
	for k in 4:
		_out.append("  %-34s %s" % [["whole", "scripts", "drawing and waiting for the card", "the rest (physics, system)"][k], _spread(_frames, k)])
	_out.append("PHYSICS STEP ms, %d steps" % _steps.size())
	for k in 3:
		_out.append("  %-34s %s" % [["whole", "scripts", "engine"][k], _spread(_steps, k)])
	var sums: Dictionary = {}
	for s: Array in _steps:
		for what: String in s[3]:
			sums[what] = float(sums.get(what, 0.0)) + s[3][what]
	_out.append("  usual cost: " + _top(sums, 7, 1.0 / maxi(_steps.size(), 1)))
	_steps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for s: Array in _steps.slice(0, WORST):
		_out.append("  worst %.1f = scripts %.1f + engine %.1f: %s" % [s[0], s[1], s[2], _top(s[3], 4, 1.0)])


static func _spread(rows: Array, k: int) -> String:
	if rows.is_empty():
		return "-"
	var all: Array = rows.map(func(r: Array) -> float: return r[k])
	all.sort()
	return "%6.1f / %6.1f / %6.1f" % [all[all.size() / 2], all[int(all.size() * 0.95)], all[-1]]


static func _top(costs: Dictionary, count: int, scale: float) -> String:
	var names: Array = costs.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return costs[a] > costs[b])
	return ", ".join(names.slice(0, count).map(func(n: String) -> String: return "%s %.2f" % [n, costs[n] * scale]))


func _put_marks(level: Node) -> void:
	_last = Last.new()
	_last.process_mode = Node.PROCESS_MODE_ALWAYS
	_last.process_priority = 1 << 20
	_last.process_physics_priority = 1 << 20
	add_child(_last)
	var tops: Array[Node] = [get_tree().root, level]
	if level.get("world") is Node:
		tops.append(level.get("world"))
	for top: Node in tops:
		for c: Node in top.get_children():
			if c != self and c != level and c.get_parent() == top and not c in tops and _works(c):
				var m := Mark.new()
				m.report = self
				m.what = _called(c)
				top.add_child(m)
				top.move_child(m, c.get_index() + 1)
				_marks.append(m)


static func _called(node: Node) -> String:
	var script := node.get_script() as Script
	return script.resource_path.get_file() if String(node.name).begins_with("@") and script != null else String(node.name)


static func _works(node: Node) -> bool:
	if node.is_physics_processing():
		return true
	for c: Node in node.get_children():
		if _works(c):
			return true
	return false


func _passed(what: String) -> void:
	var now: int = Time.get_ticks_usec()
	_parts[what] = float(_parts.get(what, 0.0)) + (now - _prev) / 1000.0
	_prev = now


func _step_begins() -> void:
	_step_ends()
	_step_at = Time.get_ticks_usec()
	_prev = _step_at
	_parts = {}


func _step_ends() -> void:
	if _step_at > 0 and _on:
		var now: int = Time.get_ticks_usec()
		_steps.append([(now - _step_at) / 1000.0, (_last.at_physics - _step_at) / 1000.0, (now - _last.at_physics) / 1000.0, _parts])
	_step_at = 0


func _frame_begins() -> void:
	_step_ends()
	var now: int = Time.get_ticks_usec()
	if _frame_at > 0 and _drawn_at > _frame_at and _draw_at > _frame_at and _on:
		_frames.append([(now - _frame_at) / 1000.0, (_last.at_process - _frame_at) / 1000.0, (_drawn_at - _draw_at) / 1000.0, (now - _drawn_at) / 1000.0])
	_frame_at = now


func _draw_begins() -> void:
	_draw_at = Time.get_ticks_usec()


func _draw_ends() -> void:
	_drawn_at = Time.get_ticks_usec()


# --- Co się rusza przy lampach: każda taka rzecz każe lampie narysować cienie od nowa ---------------------------

func _movers(level: Node) -> void:
	var cam: Camera3D = _vp.get_camera_3d()
	if cam == null:
		return
	var lamps: Array = _lamps(level).filter(func(l: Light3D) -> bool:
		return l.shadow_enabled and l.is_visible_in_tree() and l.global_position.distance_to(cam.global_position) < LAMPS_TO)
	var pairs: Array = []                # [rzecz, jej ułożenie, lampy, ile razy się ruszyła]
	for g: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not g.is_visible_in_tree():
			continue
		var box: AABB = g.global_transform * g.get_aabb()
		var near: Array = lamps.filter(func(l: Light3D) -> bool:
			return g.layers & (l.light_cull_mask | LampGate.LAYER | LampGate.CAR_LAYERS) != 0 and box.grow(_reach(l)).has_point(l.global_position))
		if not near.is_empty():
			pairs.append([g, _pose(g), near, 0])
	const TURNS: int = 20
	var masks: Dictionary = {}
	for l: Light3D in lamps:
		masks[l] = l.light_cull_mask
	var by: Dictionary = {}              # gałąź -> [siatki, ruchów, lampy]
	var woken: Dictionary = {}           # lampa -> klatki, w których rysowała cienie od nowa
	for k in TURNS:
		await get_tree().process_frame
		if not is_instance_valid(level):
			return
		for l: Light3D in lamps:
			if l.light_cull_mask != masks[l]:      # LampGate dołożył jej albo zabrał postacie lub auta
				masks[l] = l.light_cull_mask
				_wake(by, woken, "switched by LampGate", l, l, k)
		for p: Array in pairs:
			if not is_instance_valid(p[0]):
				continue
			var now: Variant = _pose(p[0])
			if now == p[1]:
				continue
			p[1] = now
			var what: String = "/".join(String(level.get_path_to(p[0])).split("/").slice(0, 3))
			for l: Light3D in p[2]:
				if (p[0] as GeometryInstance3D).layers & l.light_cull_mask != 0:     # tak budzi silnik, cokolwiek lampa potem narysuje
					_wake(by, woken, what, p[0], l, k)
	_out.append("")
	_out.append("LAMPS near %d, redrawn because something moves (frames of %d): %s" % [lamps.size(), TURNS,
		", ".join(woken.keys().map(func(l: Node) -> String: return "%s %d" % [l.name, (woken[l] as Dictionary).size()]))])
	var names: Array = by.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return (by[a][2] as Dictionary).size() * (by[a][1] as Dictionary).size() > (by[b][2] as Dictionary).size() * (by[b][1] as Dictionary).size())
	for what: String in names.slice(0, 10):
		_out.append("  %s: %d meshes, in %d frames, lamps %s" % [what, (by[what][0] as Dictionary).size(), (by[what][1] as Dictionary).size(), ", ".join((by[what][2] as Dictionary).keys().slice(0, 12))])


static func _wake(by: Dictionary, woken: Dictionary, what: String, thing: Node, lamp: Node, frame: int) -> void:
	var row: Array = by.get_or_add(what, [{}, {}, {}])
	row[0][thing] = true
	row[1][frame] = true
	row[2][String(lamp.name)] = true
	(woken.get_or_add(lamp, {}) as Dictionary)[frame] = true


## Ułożenie siatki; postać liczy się razem z kośćmi (co czwarta wystarczy).
static func _pose(g: GeometryInstance3D) -> Variant:
	var mi := g as MeshInstance3D
	var bones := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi != null and mi.skin != null else null
	if bones == null:
		return g.global_transform
	var all: Array = [g.global_transform]
	for i in range(0, bones.get_bone_count(), 4):
		all.append(bones.get_bone_pose_rotation(i))
	return hash(all)


static func _lamps(level: Node) -> Array:
	return level.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return not l is DirectionalLight3D)


static func _reach(l: Light3D) -> float:
	return (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range


# --- Obraz: ile karta oddaje, gdy nie ma jednej z części -------------------------------------------------------

func _picture(level: Node) -> void:
	_out.append("")
	_out.append("CARD ms, then draws and triangles: picture + shadows")
	var world: Node3D = level.get("world") as Node3D
	var env: Environment = null
	for e: Node in level.find_children("*", "WorldEnvironment", true, false):
		env = (e as WorldEnvironment).environment
	var suns: Array = level.find_children("*", "DirectionalLight3D", true, false)
	var lamps: Array = _lamps(level)
	var many: Array = world.find_children("*", "MultiMeshInstance3D", false, false) if world != null else []
	var flat: Array = world.find_children("*", "MeshInstance3D", false, false) if world != null else []
	var tests: Array = [       # [nazwa, co, właściwość, wartość na czas pomiaru]
		["everything", [], &"", null],
		["no sun shadow", suns, &"shadow_enabled", false],
		["no lamp shadows", lamps, &"shadow_enabled", false],
		["no lamps", lamps, &"visible", false],
		["no corner shade (SSAO)", [env], &"ssao_enabled", false],
		["no glow", [env], &"glow_enabled", false],
		["no fog", [env], &"fog_enabled", false],
		["no edge smoothing", [_vp], &"screen_space_aa", Viewport.SCREEN_SPACE_AA_DISABLED],
		["no extra edge samples", [_vp] if _vp.msaa_3d != Viewport.MSAA_DISABLED else [], &"msaa_3d", Viewport.MSAA_DISABLED],
		["no light and materials", [_vp], &"debug_draw", Viewport.DEBUG_DRAW_UNSHADED],
		["half of the pixels", [_vp], &"scaling_3d_scale", _vp.scaling_3d_scale * 0.707],
		["everything again", [], &"", null],
		["with new picture buffers", [], &"renew", null],
		["no clouds", [level.get_node_or_null("Clouds")], &"visible", false],
		["no 2D (HUD, mood)", get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(c: Node) -> bool: return not is_ancestor_of(c) and c.get_parent() != Settings), &"visible", false],
		["no cars", [_child(world, "Traffic"), _child(world, "HighwayTraffic")], &"visible", false],
		["no people", [_child(world, "Pedestrians")], &"visible", false],
		["no grass", [_child(world, "Grass")], &"visible", false],
		["no buildings and trees", many, &"visible", false],
		["no ground and roads", flat, &"visible", false],
		["no city at all", [world], &"visible", false],
		["no furniture and things", get_tree().get_nodes_in_group("grabbables"), &"visible", false],
		["no HQ rooms", ["Layout", "ShopRoom", "StaffRoom", "OfficeRoom", "BathRoom", "GarageRoom", "GearRack"].map(func(n: String) -> Node: return level.get_node_or_null(n)), &"visible", false],
		["no 3D at all", [_vp], &"disable_3d", true],
		["everything at the end", [], &"", null],
	]
	for i in tests.size():
		said.emit("Speed test: %d of %d, stand still..." % [i + 1, tests.size()])
		var was: Array = []
		var property: StringName = tests[i][2]
		for o: Variant in tests[i][1]:
			if is_instance_valid(o) and property in o:
				was.append([o, (o as Object).get(property)])
				(o as Object).set(property, tests[i][3])
		if property == &"renew":
			var dyn := level.get_node_or_null("DynamicResolution") as DynamicResolution
			if dyn == null:
				continue
			await dyn.renew()
		elif was.is_empty() and property != &"":
			continue
		for k in SETTLE:
			await get_tree().process_frame
		var got: String = await _look()
		for w: Array in was:
			if is_instance_valid(w[0]):
				(w[0] as Object).set(property, w[1])
		_out.append("  %-26s %s" % [tests[i][0], got])
		for k in 2:
			await get_tree().process_frame


static func _child(of: Node, called: String) -> Node:
	return of.get_node_or_null(called) if of != null else null


func _look() -> String:
	var rid: RID = _vp.get_viewport_rid()
	var gpu: float = 0.0
	var cpu: float = 0.0
	var n: int = 0
	var info: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var until: int = Time.get_ticks_msec() + int(LOOK * 1000.0)
	var from: int = Time.get_ticks_usec()
	while Time.get_ticks_msec() < until or n < 3:
		await get_tree().process_frame
		n += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		for t in 2:
			var type: int = [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW][t]
			info[t * 2] += RenderingServer.viewport_get_render_info(rid, type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			info[t * 2 + 1] += RenderingServer.viewport_get_render_info(rid, type, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6
	return "%6.1f  (frame %5.1f, drawing %4.1f)  %4.0f %5.2fM + %4.0f %5.2fM" % [gpu / n, (Time.get_ticks_usec() - from) / 1000.0 / n, cpu / n, info[0] / n, info[1] / n, info[2] / n, info[3] / n]


# --- Inne programy na tej samej karcie (Windows) ---------------------------------------------------------------

func _ask_windows() -> void:
	var out: Array = []
	if OS.execute("powershell", ["-NoProfile", "-NonInteractive", "-Command", ASK_WINDOWS], out) == 0 and not out.is_empty():
		_windows = [String(out[0])]


static func _card_of(counter: String) -> String:
	return counter.get_slice("luid_", 1).get_slice("_phys", 0)


## Odpowiedź Windowsa na trzy wiersze: ta gra, inne okna Godota (edytor) i wszystko inne razem.
static func programs_text(answer: Array, me: int) -> PackedStringArray:
	var lines := PackedStringArray()
	if answer.is_empty():
		return lines
	var godot: Dictionary = {}
	var rows: Dictionary = {"this game": [0.0, 0.0, 0.0], "Godot editor": [0.0, 0.0, 0.0], "other programs": [0.0, 0.0, 0.0]}
	var seen: Dictionary = {}            # program i rodzaj pracy -> zajętość; rodzaje idą równolegle, więc liczy się najbardziej zajęty
	var card: String = ""                # laptop ma dwie karty: liczy się ta, na której gra trzyma swoje obrazki
	var most: float = -1.0
	for line: String in String(answer[0]).split("\n", false):
		var f: PackedStringArray = line.strip_edges().split("|")
		if f[0] == "M" and f.size() >= 4 and f[1].begins_with("pid_%d_" % me) and f[2].to_float() > most:
			most = f[2].to_float()
			card = _card_of(f[1])
	for line: String in String(answer[0]).split("\n", false):
		var f: PackedStringArray = line.strip_edges().split("|")
		if f[0] == "G" and f.size() == 2:
			godot[f[1].to_int()] = true
		elif f.size() >= 3 and f[1].begins_with("pid_") and (card == "" or _card_of(f[1]) == card):
			var pid: int = f[1].get_slice("_", 1).to_int()
			var who: String = "this game" if pid == me else ("Godot editor" if godot.has(pid) else "other programs")
			if f[0] == "E":
				var kind: String = "%d %s" % [pid, f[1].get_slice("luid_", 1)]
				seen[kind] = [who, pid, float(seen.get(kind, [who, pid, 0.0])[2]) + f[2].to_float()]
			elif f[0] == "M" and f.size() >= 4:
				rows[who][1] += f[2].to_float() / 1048576.0
				rows[who][2] += f[3].to_float() / 1048576.0
	var busy: Dictionary = {}
	for kind: String in seen:
		busy[seen[kind][1]] = [seen[kind][0], maxf(float(busy.get(seen[kind][1], ["", 0.0])[1]), seen[kind][2])]
	for pid: int in busy:
		rows[busy[pid][0]][0] += busy[pid][1]
	lines.append("")
	lines.append("CARD SHARED WITH (busy, memory on the card, memory borrowed from RAM)")
	for who: String in rows:
		lines.append("  %-16s %3.0f%%  %5.0f MB  %5.0f MB" % [who, rows[who][0], rows[who][1], rows[who][2]])
	return lines
