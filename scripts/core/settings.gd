extends Node
## Autoload "Settings": czułość myszy, przypisania klawiszy, stan menu.
## Zapisywane w user://settings.cfg (na Windows: %APPDATA%\Godot\app_userdata\<nazwa gry>).
## Musi być w autoloadach PO InputSetup, bo zapamiętuje jego domyślne klawisze.

signal changed

const PATH: String = "user://settings.cfg"
const GUEST_PATH: String = "user://settings_2.cfg"      ## drugi gracz na podzielonym ekranie: tylko jego wygląd i pad, reszta jak u pierwszego

## Zmiana domyślnych klawiszy: zapis ze starszą wersją nie przywraca starych (akcja -> [dawny klawisz, wersja ze zmianą]).
const KEYS_VERSION: int = 3
const MOVED_KEYS: Dictionary = {"shove": ["key:66", 2], "flop": ["key:71", 2], "throw": ["mouse:2", 3], "rotate": ["key:82", 3]}

## Akcje do przypisania w ustawieniach: [nazwa akcji, opis].
const ACTIONS: Array = [
	["move_forward", "Forward"],
	["move_back", "Back"],
	["move_left", "Left"],
	["move_right", "Right"],
	["jump", "Jump"],
	["sprint", "Sprint"],
	["crouch", "Crouch"],
	["grab", "Grab / hold"],
	["throw", "Throw what you're holding (hold down)"],
	["rotate", "Rotate what you're holding (hold + mouse)"],
	["interact", "Use (door, gate, car)"],
	["pocket_1", "Pocket 1: take out / put away gear"],
	["pocket_2", "Pocket 2: take out / put away gear"],
	["drop_gear", "Drop gear from hand or pocket"],
	["shove", "Shove a buddy"],
	["flop", "Play dead (ragdoll)"],
	["fork_up", "Forks up (forklift)"],
	["fork_down", "Forks down (forklift)"],
	["horn", "Horn"],
	["radio", "Car radio: next station"],
	["lean", "Lean out of the window (passenger)"],
	["notes", "Job notebook"],
	["emote", "Emotes (hold for the wheel)"],
	["phone", "Answer the work phone"],
	["voice", "Microphone (mute, or hold to talk)"],
	["torch", "Flashlight"],
	["build", "Furniture list"],
	["build_remove", "Remove furniture (from the list, the one you're looking at)"],
]

## W aucie nie ma czym rzucać ani czego obracać, więc te akcje mogą mieć te same klawisze.
const CAR_ACTIONS: Array[String] = ["radio", "lean"]
const HAND_ACTIONS: Array[String] = ["throw", "rotate"]

const KEY_NAMES: Dictionary = {
	"Space": "Space",
	"Escape": "Esc",
	"Up": "↑",
	"Down": "↓",
	"Left": "←",
	"Right": "→",
}

## Mnożnik czułości myszy (1.0 = domyślna).
var sensitivity_mult: float = 1.0
## Pad: szybkość kamery, odwrócona góra i dół, drgania.
var pad_speed: float = 1.0:
	set(v):
		if Couch.who == Couch.TWO:
			mate["pad_speed"] = v
		else:
			pad_speed = v
	get:
		return mate["pad_speed"] if Couch.who == Couch.TWO else pad_speed
var pad_invert: bool = false:
	set(v):
		if Couch.who == Couch.TWO:
			mate["pad_invert"] = v
		else:
			pad_invert = v
	get:
		return mate["pad_invert"] if Couch.who == Couch.TWO else pad_invert
var pad_rumble: bool = true:
	set(v):
		if Couch.who == Couch.TWO:
			mate["pad_rumble"] = v
		else:
			pad_rumble = v
	get:
		return mate["pad_rumble"] if Couch.who == Couch.TWO else pad_rumble
## Głośność całej gry (0.0 - 1.0), szyna audio "Master".
var master_volume: float = 1.0
## Limit klatek na sekundę (0 = bez limitu). Mniej klatek = chłodniejszy, cichszy laptop.
var max_fps: int = 60
const FPS_OPTIONS: Array[int] = [30, 60, 90, 120, 144, 0]
## Ruch uliczny: indeks w TRAFFIC_OPTIONS (liczy się ustawienie hosta).
var traffic_level: int = 2
## Wygląd notesu ze zleceniem (kolejność jak w Notebook.SKINS).
const NOTEBOOK_NAMES: Array[String] = ["Paper", "Clay"]
var notebook_skin: int = 0
const TRAFFIC_OPTIONS: Array[int] = [0, 8, 14, 22]
## Ilu pieszych chodzi po chodnikach przy danym poziomie ruchu ulicznego.
const PEDESTRIAN_OPTIONS: Array[int] = [0, 16, 28, 40]  ## w śródmieściu (gdzie indziej mniej - PedestrianManager._limit)
const TRAFFIC_NAMES: Array[String] = ["Off", "Light", "Medium", "Heavy"]
## Grupy dźwięków (osobne szyny audio, każda z suwakiem w ustawieniach): id -> podpis.
## Która grupa gra dany dźwięk: po folderze pliku w assets/audio (SOUND_FOLDERS), patrz
## _assign_bus. Dźwięki tworzone w kodzie: w 3D -> pojazdy (klaksony), płaskie -> interfejs.
const SOUND_GROUPS: Array = [
	["Ambient", "Ambience (wind, birds, city)"],
	["Vehicles", "Vehicles (engines, horns)"],
	["Effects", "Effects (steps, doors, breaking stuff)"],
	["Voices", "Characters (emotes, shouting)"],
	["UI", "Interface and mod shop"],
	["Music", "Music (menu and radio)"],
	[TALK_GROUP, "Crew voices"],
]
const TALK_GROUP: String = "Talk"       ## rozmowa głosowa (Voice), suwak w swojej zakładce
const SOUND_FOLDERS: Dictionary = {
	"ambient": "Ambient",
	"engines": "Vehicles", "van": "Vehicles",
	"footsteps": "Effects", "doors": "Effects", "gate": "Effects",
	"emotes": "Voices", "player": "Voices",
	"ui": "UI", "workshop": "UI",
}
## Głośność każdej grupy (0..1).
var group_volume: Dictionary = {}

## Rozmowa głosowa (Voice): kiedy działa mikrofon (Voice.OPEN / KEY / OFF), który to mikrofon i jak łatwo reaguje na głos (0..1).
const VOICE_NAMES: Array[String] = ["Always listening", "Push to talk", "Off"]
var voice_mode: int = 0
var voice_device: String = "Default"
var voice_sense: float = 0.5
var voice_usual: float = 0.0            ## zwykła głośność tego gracza na tym mikrofonie [dB] (VoiceMic.usual_db), 0 = jeszcze nieznana

## Drugi gracz na podzielonym ekranie, dopóki nie przebierze się w garderobie: niebieski kask i zielona koszula.
const SECOND_LOOK: Dictionary = {"skin": "d98e5f", "hair": "c7421c", "hat": "2b6fd0", "shirt": WorkerOutfit.Pattern.PLAID, "shirt_a": "3f9a4a", "shirt_b": "f6f3ec",
	"pants": WorkerOutfit.Pattern.PLAIN, "pants_a": "7a5430", "pants_b": "f6f3ec", "boots": "3a3c44"}

## Wygląd własnej postaci (WorkerLook). Zmienia go Net.set_look, żeby zobaczyli to wszyscy.
var look: Dictionary = WorkerLook.DEFAULT.duplicate():
	set(v):
		if Couch.who == Couch.TWO:
			mate["look"] = v
		else:
			look = v
	get:
		return mate["look"] if Couch.who == Couch.TWO else look

## Ostatnio grany slot zapisu (Company.SLOTS albo Company.CREATIVE).
var save_slot: int = 0
## Najwyższa ranga, jaką miała którakolwiek firma tego gracza - następna dochodzi do niej szybciej (Company, "stare znajomości").
var best_rank: int = 1

## Język napisów (Lang.LANGS). Każdy gracz w ekipie ma swój; za pierwszym razem taki, jak w systemie.
var language: String = Lang.LANGS[0]

## Otwarte menu pauzy - gracz nie steruje postacią.
var menu_open: bool = false:
	set(v):
		if Couch.who == Couch.TWO:
			mate["menu_open"] = v
		else:
			menu_open = v
	get:
		return mate["menu_open"] if Couch.who == Couch.TWO else menu_open

## To, co drugi gracz na podzielonym ekranie ma własne (te same nazwy co wyżej). Reszta ustawień jest wspólna.
var mate: Dictionary = {"pad_speed": 1.0, "pad_invert": false, "pad_rumble": true, "look": SECOND_LOOK, "menu_open": false}

## akcja -> Array[InputEvent] (stan sprzed wczytania ustawień)
var _defaults: Dictionary = {}


func _ready() -> void:
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		_defaults[action] = InputMap.action_get_events(action).duplicate()
	_make_buses()
	language = Lang.system()
	_load()
	Lang.use(language)
	_apply_volume()
	get_tree().node_added.connect(_on_node_added)
	_apply_fps()
	_apply_edges()
	_build_perf_overlay()


func _exit_tree() -> void:
	Lang.close()


## Czy sterowanie postacią jest zablokowane (menu pauzy, ekran podsumowania albo wczytywanie).
func input_blocked() -> bool:
	return menu_open or Net.input_locked or LoadingScreen.busy()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	_save()
	changed.emit()


func set_group_volume(group: String, value: float) -> void:
	group_volume[group] = clampf(value, 0.0, 1.0)
	_apply_volume()
	_save()
	changed.emit()


func _apply_volume() -> void:
	var bus: int = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, master_volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.001)))
	for entry: Array in SOUND_GROUPS:
		var idx: int = AudioServer.get_bus_index(entry[0])
		var v: float = float(group_volume.get(entry[0], 1.0))
		AudioServer.set_bus_mute(idx, v <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


func _make_buses() -> void:
	for entry: Array in SOUND_GROUPS:
		if AudioServer.get_bus_index(entry[0]) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, entry[0])
			AudioServer.set_bus_send(idx, "Master")
		group_volume[entry[0]] = 1.0


## Każdy nowy odtwarzacz dźwięku trafia do swojej grupy (strumień bywa ustawiany zaraz po
## dodaniu do drzewa - dlatego sprawdzamy klatkę później). Ręcznie ustawiona szyna zostaje.
func _on_node_added(node: Node) -> void:
	if node is Label3D:
		node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # szyldy i tablice w świecie gry, jak plakaty, zostają po angielsku
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is AudioStreamPlayer2D:
		_assign_bus_id.call_deferred(node.get_instance_id())  # do końca klatki węzeł może zniknąć


## Odtwarzacze, które dostają dźwięk dopiero przy odtwarzaniu (np. kroki z losową wersją) -
## sprawdzane co pół sekundy, aż będzie wiadomo, do której grupy należą.
var _pending_bus: Array = []
var _pending_timer: float = 0.0


func _check_pending_buses(delta: float) -> void:
	if _pending_bus.is_empty():
		return
	_pending_timer -= delta
	if _pending_timer > 0.0:
		return
	_pending_timer = 0.5
	var still: Array = []
	for ref: WeakRef in _pending_bus:
		var node: Node = ref.get_ref()
		if node != null and node.get("stream") == null:
			still.append(ref)
		elif node != null:
			_assign_bus(node)
	_pending_bus = still


func _assign_bus_id(id: int) -> void:
	var node := instance_from_id(id) as Node
	if node != null:
		_assign_bus(node)


func _assign_bus(node: Node) -> void:
	if not is_instance_valid(node) or String(node.get("bus")) != "Master":
		return
	var stream: AudioStream = node.get("stream")
	if stream == null:
		_pending_bus.append(weakref(node))
		return
	var path: String = stream.resource_path
	var group: String = ""
	if path.begins_with("res://assets/audio/"):
		var folder: String = path.trim_prefix("res://assets/audio/").get_slice("/", 0)
		group = SOUND_FOLDERS.get(folder, "Effects")
	else:
		group = "Vehicles" if node is AudioStreamPlayer3D else "UI"
	node.set("bus", group)


func set_max_fps(value: int) -> void:
	max_fps = value if value in FPS_OPTIONS else 60
	_apply_fps()
	_save()
	changed.emit()


func _apply_fps() -> void:
	# Ekran o tej samej częstotliwości co limit: pilnuje jej synchronizacja pionowa. Dwa ograniczniki naraz rozjeżdżają się
	# o ułamki milisekund i co jakiś czas gubią klatkę.
	var screen: float = DisplayServer.screen_get_refresh_rate()
	var free: bool = beyond_screen(max_fps, screen)
	var waits: bool = DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED
	if free and waits:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_MAILBOX)     # nie czeka na ekran i nie rwie obrazu
		_check_free.call_deferred()
	elif not free and not waits:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var synced: bool = not free and screen > 0.0 and absf(screen - max_fps) < 2.5
	Engine.max_fps = 0 if synced else max_fps


## Limit wyższy niż częstotliwość ekranu (albo żaden) działa tylko bez synchronizacji pionowej: ta trzyma grę na częstotliwości ekranu,
## więc na 60 Hz "No limit" dawało 60 FPS.
static func beyond_screen(limit: int, screen: float) -> bool:
	return limit == 0 or screen > 0.0 and limit > screen + 2.5


## Karta bez trybu MAILBOX sama wraca do czekania na ekran (po założeniu buforów okna, stąd dwie klatki).
func _check_free() -> void:
	for i in 2:
		await get_tree().process_frame
	if beyond_screen(max_fps, DisplayServer.screen_get_refresh_rate()) and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


## Jakość grafiki: 0 automatyczna, 1 niska, 2 średnia, 3 wysoka. Automatyczna zaczyna od wysokiej i schodzi niżej, gdy karta mimo
## mniejszej rozdzielczości nie wyrabia (DynamicResolution).
const QUALITY_NAMES: Array[String] = ["Automatic", "Low", "Medium", "High"]
var quality: int = 0
var _auto_quality: int = 3
## Raz obniżona jakość automatyczna zostaje na stałe. Po dużym przyspieszeniu gry ten numer rośnie i każdy zaczyna znów od wysokiej.
const AUTO_QUALITY_REV: int = 2


func quality_level() -> int:
	return quality if quality > 0 else _auto_quality


func set_quality(value: int) -> void:
	quality = clampi(value, 0, QUALITY_NAMES.size() - 1)
	_auto_quality = 3
	apply_quality(get_tree().current_scene)
	_save()
	changed.emit()


func lower_auto_quality() -> bool:
	if quality != 0 or _auto_quality <= 1:
		return false
	_auto_quality -= 1
	apply_quality(get_tree().current_scene)
	_save()
	return true


## Wygładzanie krawędzi obrazu 3D. SMAA prawie nic nie kosztuje (0,1 ms na RTX 3050 w 1080p), a MSAA 2x dokłada około 1 ms i 60 MB, ale
## tylko ono uspokaja siatki, barierki i kable. Niezależne od jakości grafiki: ta sama wybiera, co się rysuje, a to - jak gładko.
const EDGE_NAMES: Array[String] = ["Off", "Smooth", "Smoothest"]
var edges: int = 1


func set_edges(value: int) -> void:
	edges = clampi(value, 0, EDGE_NAMES.size() - 1)
	_apply_edges()
	_save()
	changed.emit()


func _apply_edges() -> void:
	var view: Viewport = get_tree().root
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if edges >= 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	view.msaa_3d = Viewport.MSAA_2X if edges >= 2 else Viewport.MSAA_DISABLED


## Mgła w mieście: jak daleko widać [m] i jak szybko gęstnieje (0 = lekka, 0.5 = jak dawniej, 1 = mleko). Dalej = więcej rysowania.
const FOG_FAR_MIN: float = 100.0
const FOG_FAR_MAX: float = 300.0
var fog_far: float = 160.0
var fog_thick: float = 0.5


func set_fog(far: float, thick: float) -> void:
	fog_far = clampf(far, FOG_FAR_MIN, FOG_FAR_MAX)
	fog_thick = clampf(thick, 0.0, 1.0)
	RenderTuning.refresh_fog(get_tree().current_scene)
	_save()
	changed.emit()


## Ustawienia karty dla bieżącej jakości; `level` = scena, której środowisko i lampy zmieniamy.
func apply_quality(level: Node) -> void:
	var q: int = quality_level()
	var filter: int = [0, RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q]
	RenderingServer.positional_soft_shadow_filter_set_quality(filter)
	RenderingServer.directional_soft_shadow_filter_set_quality(filter)
	RenderingServer.directional_shadow_atlas_set_size([0, 2048, 2048, 4096][q], true)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW if q >= 3 else RenderingServer.ENV_SSAO_QUALITY_VERY_LOW,
			true, 0.5, 2 if q >= 3 else 1, 50.0, 90.0 if q < 3 else 300.0)
	if level == null:
		return
	for node: Node in level.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (node as WorldEnvironment).environment
		if env != null:
			env.ssao_enabled = q >= 2
			env.glow_enabled = q >= 2


func set_voice_mode(value: int) -> void:
	voice_mode = clampi(value, 0, VOICE_NAMES.size() - 1)
	_save()
	changed.emit()


func set_voice_device(value: String) -> void:
	if value != voice_device:
		voice_usual = 0.0
	voice_device = value
	_save()
	changed.emit()


func set_voice_usual(db: float) -> void:
	voice_usual = db
	_save()


func set_voice_sense(value: float) -> void:
	voice_sense = clampf(value, 0.0, 1.0)
	_save()
	changed.emit()


func set_language(code: String) -> void:
	language = code if code in Lang.LANGS else Lang.LANGS[0]
	Lang.use(language)
	_save()
	changed.emit()


func set_notebook_skin(value: int) -> void:
	notebook_skin = clampi(value, 0, NOTEBOOK_NAMES.size() - 1)
	_save()
	changed.emit()


func set_traffic_level(value: int) -> void:
	traffic_level = clampi(value, 0, TRAFFIC_OPTIONS.size() - 1)
	_save()
	changed.emit()


## Największa liczba aut w ruchu ulicznym naraz.
func traffic_cars() -> int:
	return TRAFFIC_OPTIONS[traffic_level]


func pedestrians() -> int:
	return PEDESTRIAN_OPTIONS[traffic_level]


func fps_text(value: int) -> String:
	return "No limit" if value == 0 else "%d FPS" % value


# --- Licznik wydajności (F3) ---------------------------------------------------------

var _perf_layer: CanvasLayer
var _perf_label: Label
const Meter := preload("res://scripts/core/speed_meter.gd")      ## wprost z pliku: po pobraniu zmian edytor może jeszcze nie znać nowej klasy
var _meter: Meter
var _best_loop: float = 0.0             ## SpeedMeter.best_ms z tego komputera (w wersji z edytora i wydanej silnik ma inną prędkość, patrz _loop_key)


func _build_perf_overlay() -> void:
	_perf_layer = CanvasLayer.new()
	_perf_layer.layer = 100
	_perf_layer.visible = false
	add_child(_perf_layer)
	_meter = Meter.new()
	_meter.name = "SpeedMeter"
	_meter.best_ms = _best_loop
	_meter.best_changed.connect(func(ms: float) -> void:
		_best_loop = ms
		_save())
	add_child(_meter)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = Vector2(16, 16)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_layer.add_child(panel)
	_perf_label = Label.new()
	_perf_label.add_theme_font_size_override("font_size", 16)
	_perf_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	_perf_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # patrz _in_parts
	panel.add_child(_perf_label)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		_perf_layer.visible = not _perf_layer.visible
		_meter.watching = _perf_layer.visible
	elif key != null and key.pressed and not key.echo and key.keycode == KEY_F2 and _perf_layer.visible and not has_node("SpeedReport"):
		_start_speed_test()


const TEST_HINT: String = "F2: speed test (30 s, the result goes to the clipboard)"
var _test_text: String = TEST_HINT


## Skrypt wczytany dopiero tutaj: zna pół gry, a Settings wstaje przed nią.
func _start_speed_test() -> void:
	var test: Node = (load("res://scripts/core/speed_report.gd") as GDScript).new()
	test.name = "SpeedReport"
	test.connect(&"said", func(text: String) -> void: _test_text = text)
	test.connect(&"done", test.queue_free)
	add_child(test)


## Licznik F3: kompilacje shaderów w ostatniej sekundzie i najgorsza klatka z ostatniej sekundy.
var _perf_timer: float = 0.0
var _perf_compiled: int = 0
var _perf_compiled_last: int = -1
var _perf_worst: float = 0.0
var _perf_worst_shown: float = 0.0
const PERF_EVERY: float = 0.2           ## co tyle nowe liczby [s]; co klatkę i tak nie da się ich przeczytać
var _perf_next: float = 0.0


func _process(delta: float) -> void:
	_check_pending_buses(delta)
	if _perf_layer == null or not _perf_layer.visible:
		return
	_perf_worst = maxf(_perf_worst, delta)
	_perf_timer += delta
	if _perf_timer >= 1.0:
		var total: int = ShaderWarmup.compilations()
		_perf_compiled = total - _perf_compiled_last if _perf_compiled_last >= 0 else 0
		_perf_compiled_last = total
		_perf_worst_shown = _perf_worst
		_perf_worst = 0.0
		_perf_timer = 0.0
	_perf_next -= delta
	if _perf_next > 0.0:
		return
	_perf_next = PERF_EVERY
	var fps: float = Engine.get_frames_per_second()
	var vp: RID = get_viewport().get_viewport_rid()
	var scene: Node = get_tree().current_scene
	var dyn := scene.get_node_or_null("DynamicResolution") as DynamicResolution if scene != null else null
	_perf_label.text = _in_parts(("FPS: %d   (%.1f ms, worst %.0f ms)   limit: %s\n" +
		"CPU: scripts %.1f ms (drawing %.1f), physics %.1f ms   GPU: %.1f ms   3D resolution: %d%%   quality: %s\n" +
		"Objects: %d   Draw calls: %d   Moving bodies: %d   Contact pairs: %d\nTriangles: %.0fk   Video memory: %d MB\n" +
		"Shader compiles: %d/s\n%s\n%s\n%s") % [
		fps, 1000.0 / maxf(fps, 1.0), _perf_worst_shown * 1000.0, fps_text(max_fps),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		roundi((dyn.scale if dyn != null else 1.0) * 100.0), QUALITY_NAMES[quality_level()].to_lower() + (" (auto)" if quality == 0 else ""),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		_perf_compiled, _hardware_text(), _meter.text(), _test_text])


## Tekst w języku gracza, tłumaczony po kawałku. Cały naraz szukał się w słowniku od nowa przy każdej zmianie liczby (40 ms na klatkę),
## a kawałek o tym samym kształcie Lang pamięta.
static func _in_parts(text: String) -> String:
	return "\n".join(Array(text.split("\n")).map(func(line: String) -> String:
		return "   ".join(Array(line.split("   ")).map(Lang.t))))


## Na czym gra faktycznie działa: laptop na baterii potrafi przełączyć się z karty RTX
## na zintegrowaną, a procesor zwolnić kilkukrotnie.
var _hardware: String = ""


func _hardware_text() -> String:
	if _hardware == "":
		var cores: int = OS.get_processor_count()
		_hardware = "Graphics card: %s (%s)\nCPU: %s, %d threads" % [RenderingServer.get_video_adapter_name(),
			RenderingServer.get_video_adapter_vendor(), OS.get_processor_name(), cores]
	return _hardware


func set_save_slot(value: int) -> void:
	if value != save_slot:
		save_slot = value
		_save()


func set_best_rank(value: int) -> void:
	if value > best_rank:
		best_rank = value
		_save()


func set_look(value: Dictionary) -> void:
	look = WorkerLook.clean(value)
	_save()


func set_pad(speed: float, invert: bool, shakes: bool) -> void:
	pad_speed = clampf(speed, 0.3, 2.5)
	pad_invert = invert
	pad_rumble = shakes
	_save()
	changed.emit()


func set_sensitivity(value: float) -> void:
	sensitivity_mult = clampf(value, 0.1, 3.0)
	_save()
	changed.emit()


## Przypisuje akcji nowy klawisz / przycisk myszy. Ten sam klawisz znika z innych akcji.
func rebind(action: String, event: InputEvent) -> void:
	var clean: InputEvent = _clean(event)
	if clean == null:
		return
	for entry: Array in ACTIONS:
		var other: String = entry[0]
		var apart: bool = (action in CAR_ACTIONS and other in HAND_ACTIONS) or (action in HAND_ACTIONS and other in CAR_ACTIONS)
		if other != action and not apart and InputMap.action_has_event(other, clean):
			InputMap.action_erase_event(other, clean)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, clean)
	_save()
	changed.emit()


func reset_defaults() -> void:
	for action: String in _defaults:
		InputMap.action_erase_events(action)
		for ev: InputEvent in _defaults[action]:
			InputMap.action_add_event(action, ev)
	sensitivity_mult = 1.0
	pad_speed = 1.0
	pad_invert = false
	pad_rumble = true
	master_volume = 1.0
	for entry: Array in SOUND_GROUPS:
		group_volume[entry[0]] = 1.0
	voice_sense = 0.5
	max_fps = 60
	quality = 0
	_auto_quality = 3
	edges = 1
	fog_far = RenderTuning.FOG_END
	fog_thick = 0.5
	RenderTuning.refresh_fog(get_tree().current_scene)
	_apply_volume()
	_apply_fps()
	_apply_edges()
	_save()
	changed.emit()


## Czym gracz robi daną akcję: znak przycisku, gdy gra padem, inaczej klawisz.
func event_text(action: String) -> String:
	var pad: Node = Couch.pad()
	return pad.text(action) if pad.active and InputMap.has_action(action) else key_text(action)


## Czytelna nazwa pierwszego klawisza przypisanego do akcji, np. "W", "LMB", "Spacja".
func key_text(action: String) -> String:
	if not InputMap.has_action(action):
		return "?"
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	if events.is_empty():
		return "—"
	return _event_name(events[0])


func _event_name(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var key := ev as InputEventKey
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		var text: String = OS.get_keycode_string(code)
		return KEY_NAMES.get(text, text)
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
			_:
				return "Mouse %d" % (ev as InputEventMouseButton).button_index
	return "?"


func _clean(ev: InputEvent) -> InputEvent:
	if ev is InputEventKey:
		var src := ev as InputEventKey
		var key := InputEventKey.new()
		key.physical_keycode = src.physical_keycode if src.physical_keycode != KEY_NONE else src.keycode
		return key
	if ev is InputEventMouseButton:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = (ev as InputEventMouseButton).button_index
		return mouse
	return null


# --- Zapis / odczyt ---------------------------------------------------------------------

static func _loop_key() -> String:
	return "cpu_loop_debug" if OS.is_debug_build() else "cpu_loop"


func _save() -> void:
	var was: int = Couch.who
	if was == Couch.TWO:
		_save_mate()
		Couch.who = Couch.ONE                 # reszta jest wspólna, a niżej zapisuje się pierwszy gracz
	_save_all()
	Couch.who = was


func _save_mate() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("pad", "speed", mate["pad_speed"])
	cfg.set_value("pad", "invert", mate["pad_invert"])
	cfg.set_value("pad", "rumble", mate["pad_rumble"])
	cfg.set_value("player", "look", mate["look"])
	SafeConfig.write(cfg, GUEST_PATH)


## Start podzielonego ekranu (Couch).
func load_mate() -> void:
	var cfg := SafeConfig.read(GUEST_PATH)
	if cfg == null:
		cfg = ConfigFile.new()
	mate["pad_speed"] = clampf(float(cfg.get_value("pad", "speed", pad_speed)), 0.3, 2.5)
	mate["pad_invert"] = bool(cfg.get_value("pad", "invert", pad_invert))
	mate["pad_rumble"] = bool(cfg.get_value("pad", "rumble", pad_rumble))
	mate["look"] = WorkerLook.clean(cfg.get_value("player", "look", SECOND_LOOK))
	mate["menu_open"] = false


func _save_all() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("mouse", "sensitivity", sensitivity_mult)
	cfg.set_value("pad", "speed", pad_speed)
	cfg.set_value("pad", "invert", pad_invert)
	cfg.set_value("pad", "rumble", pad_rumble)
	cfg.set_value("audio", "master_volume", master_volume)
	for g: String in group_volume:
		cfg.set_value("audio", "volume_" + g, group_volume[g])
	cfg.set_value("voice", "mode", voice_mode)
	cfg.set_value("voice", "device", voice_device)
	cfg.set_value("voice", "sense", voice_sense)
	cfg.set_value("voice", "usual", voice_usual)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "edges", edges)
	cfg.set_value("video", "fog_far", fog_far)
	cfg.set_value("video", "fog_thick", fog_thick)
	cfg.set_value("video", "auto_quality", _auto_quality)
	cfg.set_value("video", "auto_quality_rev", AUTO_QUALITY_REV)
	if _best_loop > 0.0:
		cfg.set_value("video", _loop_key(), _best_loop)
	cfg.set_value("game", "traffic_level", traffic_level)
	cfg.set_value("game", "notebook_skin", notebook_skin)
	cfg.set_value("game", "language", language)
	cfg.set_value("player", "look", look)
	cfg.set_value("player", "save_slot", save_slot)
	cfg.set_value("player", "best_rank", best_rank)
	cfg.set_value("input", "version", KEYS_VERSION)
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		var parts: PackedStringArray = []
		for ev: InputEvent in InputMap.action_get_events(action):
			var s: String = _serialize(ev)
			if s != "":
				parts.append(s)
		cfg.set_value("input", action, ",".join(parts))
	SafeConfig.write(cfg, PATH)


func _load() -> void:
	var cfg := SafeConfig.read(PATH)
	if cfg == null:
		return
	sensitivity_mult = clampf(float(cfg.get_value("mouse", "sensitivity", 1.0)), 0.1, 3.0)
	pad_speed = clampf(float(cfg.get_value("pad", "speed", 1.0)), 0.3, 2.5)
	pad_invert = bool(cfg.get_value("pad", "invert", false))
	pad_rumble = bool(cfg.get_value("pad", "rumble", true))
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	for entry: Array in SOUND_GROUPS:
		group_volume[entry[0]] = clampf(float(cfg.get_value("audio", "volume_" + entry[0], 1.0)), 0.0, 1.0)
	voice_mode = clampi(int(cfg.get_value("voice", "mode", 0)), 0, VOICE_NAMES.size() - 1)
	voice_device = str(cfg.get_value("voice", "device", "Default"))
	voice_sense = clampf(float(cfg.get_value("voice", "sense", 0.5)), 0.0, 1.0)
	voice_usual = clampf(float(cfg.get_value("voice", "usual", 0.0)), -80.0, 0.0)
	quality = clampi(int(cfg.get_value("video", "quality", 0)), 0, QUALITY_NAMES.size() - 1)
	edges = clampi(int(cfg.get_value("video", "edges", 1)), 0, EDGE_NAMES.size() - 1)
	fog_far = clampf(float(cfg.get_value("video", "fog_far", 160.0)), FOG_FAR_MIN, FOG_FAR_MAX)
	fog_thick = clampf(float(cfg.get_value("video", "fog_thick", 0.5)), 0.0, 1.0)
	_auto_quality = clampi(int(cfg.get_value("video", "auto_quality", 3)), 1, 3) if int(cfg.get_value("video", "auto_quality_rev", 0)) >= AUTO_QUALITY_REV else 3
	_best_loop = maxf(float(cfg.get_value("video", _loop_key(), 0.0)), 0.0)
	var fps: int = int(cfg.get_value("video", "max_fps", 60))
	max_fps = fps if fps in FPS_OPTIONS else 60
	traffic_level = clampi(int(cfg.get_value("game", "traffic_level", 2)), 0, TRAFFIC_OPTIONS.size() - 1)
	notebook_skin = clampi(int(cfg.get_value("game", "notebook_skin", 0)), 0, NOTEBOOK_NAMES.size() - 1)
	var code: String = str(cfg.get_value("game", "language", language))
	language = code if code in Lang.LANGS else language
	save_slot = int(cfg.get_value("player", "save_slot", 0))
	best_rank = clampi(int(cfg.get_value("player", "best_rank", 1)), 1, ProgressCatalog.MAX_RANK)
	look = WorkerLook.clean(cfg.get_value("player", "look", {}))
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		if not cfg.has_section_key("input", action):
			continue
		var moved: Array = MOVED_KEYS.get(action, ["", 0])
		if int(cfg.get_value("input", "version", 1)) < int(moved[1]) and str(cfg.get_value("input", action)) == moved[0]:
			continue
		var events: Array[InputEvent] = []
		for s: String in str(cfg.get_value("input", action)).split(",", false):
			var ev: InputEvent = _deserialize(s)
			if ev != null:
				events.append(ev)
		if events.is_empty():
			continue
		InputMap.action_erase_events(action)
		for ev: InputEvent in events:
			InputMap.action_add_event(action, ev)


func _serialize(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var key := ev as InputEventKey
		var code: int = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return "key:%d" % code
	if ev is InputEventMouseButton:
		return "mouse:%d" % (ev as InputEventMouseButton).button_index
	return ""


func _deserialize(s: String) -> InputEvent:
	var parts: PackedStringArray = s.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return null
	var n: int = parts[1].to_int()
	match parts[0]:
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = n as Key
			return key
		"mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = n as MouseButton
			return mouse
	return null
