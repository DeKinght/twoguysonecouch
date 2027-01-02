extends Node
## Autoload "Couch": granie lokalnie. Sam (bez Steama) albo we dwóch na podzielonym ekranie.
##
## Podzielony ekran to jedna gra i jeden świat. Pierwszy gracz siedzi tam, gdzie zawsze (korzeń drzewa), a drugi w osobnym widoku (view), który
## pokazuje ten sam świat: w nim stoi jego postać, kamera, HUD i jego ekrany. Dzięki temu świat, fizyka, przechodnie i obrazki liczą się raz,
## a karta rysuje dwie połówki zamiast jednego całego ekranu.
##
## Reszta gry zakłada, że na komputerze jest jeden gracz. Godzą to trzy rzeczy:
## - who: czyj kod się teraz wykonuje. Ustawiają to bramki (Gate): najpierw świat, potem pierwszy gracz, potem drugi.
## - CouchApi: udaje sieć. Pierwszy jest szefem, drugi dzwoni do niego przez RPC, tylko że wszystko zostaje w tym samym programie.
## - Keys: zamiast Input, bo drugi gracz ma wciśnięcia ze swojego pada (second).
## Rzeczy ze świata, które pytają o "mojego" gracza albo kamerę, biorą najbliższego (Net.me, eye). Przy jednym graczu to zawsze on.
##
## Menu, wczytywanie i podsumowania zajmują całą szerokość (wide), a dopiero gra dzieli ekran (_halve). Godot nie umie sam rysować kawałka okna
## z boku, więc oba obrazy przypina się do połówek ręcznie (_pin). Mysz pierwszego gracza jest wtedy schowana i porusza własnym kursorem
## (own_cursor, _follow_mouse), a drugi ma kursor w swoim widoku.

signal changed                     ## ktoś wziął pada, pad się podłączył albo odłączył

enum {NONE, SOLO, HOST}
enum {ANY, ONE, TWO, WORLD}        ## who: nie wiadomo (opóźnione wywołania), pierwszy, drugi, rzeczy ze świata

const TWICE: int = 250             ## ten sam przycisk na drugim urządzeniu w tym czasie = jeden pad widziany podwójnie (DS4Windows) [ms]
const HUD_SCALE: float = 1.25      ## HUD na połowie ekranu jest trochę większy; menu, komputer i minigierki potrzebują całej szerokości
const COPY: Array[StringName] = [&"msaa_3d", &"screen_space_aa", &"use_debanding", &"scaling_3d_mode", &"scaling_3d_scale", &"fsr_sharpness", &"texture_mipmap_bias",
		&"anisotropic_filtering_level", &"mesh_lod_threshold", &"use_occlusion_culling", &"positional_shadow_atlas_size", &"positional_shadow_atlas_16_bits",
		&"positional_shadow_atlas_quad_0", &"positional_shadow_atlas_quad_1", &"positional_shadow_atlas_quad_2", &"positional_shadow_atlas_quad_3", &"use_hdr_2d"]

var role: int = NONE
var who: int = ANY
var two_pads: bool = false         ## false: pierwszy gra na klawiaturze, drugi na padzie
var swapped: bool = false          ## pierwszy gracz po prawej
var host_pad: int = -1
var guest_pad: int = -1
var picking: bool = false          ## w menu: następny wciśnięty przycisk mówi, czyj to pad
var second: Node = null            ## pad drugiego gracza (pad.gd, seat = 2)
var view: SubViewport = null       ## widok drugiego gracza

var _sure: bool = false            ## drugi gracz wcisnął coś na swoim padzie (inaczej przydzieliliśmy mu go sami)
var _mouse: Array[int] = [Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_VISIBLE]
var _cursors: Array[TextureRect] = [null, null]
var _roomy: Array[bool] = [false, false]
var _ghosts: Array[int] = []       ## urządzenia, które są kopią innego pada
var _last_press: Dictionary = {}   ## przycisk -> kiedy wciśnięty na zajętym padzie [ms]
var _old: Dictionary = {}          ## okno i sieć sprzed podziału
var _halved: bool = false
var _gates: Array[Node] = []


## Tryb myszy. Na podzielonym ekranie każdy gracz ma swój.
var mouse_mode: Input.MouseMode:
	set(v):
		if not split():
			Input.mouse_mode = v
			return
		var i: int = slot()
		_mouse[i] = v
		if i == 0:
			_real_mouse()
		else:
			if v == Input.MOUSE_MODE_VISIBLE:
				second.center_pointer()
			_cursors[1].visible = v == Input.MOUSE_MODE_VISIBLE
	get:
		return _mouse[slot()] as Input.MouseMode if split() else Input.mouse_mode


## Skala HUD-u: ten gracz ma teraz na ekranie coś, co potrzebuje całej szerokości (minigierka, komputer).
var roomy: bool:
	set(v):
		_roomy[slot()] = v
	get:
		return _roomy[slot()]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -110                # przed Padem
	process_physics_priority = -110
	set_physics_process(false)
	Input.joy_connection_changed.connect(_on_joy)
	get_tree().process_frame.connect(_forget)
	get_tree().physics_frame.connect(_forget)


## Zdarzenia z okna zostawiają who = ONE, a to, co czekało na następną klatkę, nie musi być jego.
func _forget() -> void:
	who = ANY


## Podzielony ekran.
func split() -> bool:
	return role == HOST


## Gra na jednym komputerze, bez Steama.
func local() -> bool:
	return role != NONE


## Każdy gracz ma własny kursor zamiast prawdziwej myszy.
func own_cursor() -> bool:
	return _halved


## Ekran jest teraz wspólny: menu, wczytywanie, podsumowanie zlecenia, kredyt, awans.
func wide() -> bool:
	return not Net.game_started or LoadingScreen.busy() or Net.input_locked


# --- Czyj to kod -----------------------------------------------------------------------------------------------------

func slot() -> int:
	return 1 if who == TWO else 0


## Do którego gracza należy ta kontrolka albo postać.
func whose(node: Node) -> int:
	return TWO if view != null and node.is_inside_tree() and node.get_viewport() == view else ONE


## Wykonuje coś w imieniu właściciela ekranu, np. po sygnale, który przyszedł ze świata.
func as_owner(node: Node, what: Callable) -> void:
	var was: int = who
	if split():
		who = whose(node)
	what.call()
	who = was


## Jak as_owner, ale na później: do tweenów i zegarów, które wołają już po kodzie gracza.
func owned(node: Node, what: Callable) -> Callable:
	return as_owner.bind(node, what)


## To samo w imieniu gracza o tym numerze (jeśli jest przy tym ekranie).
func as_peer(peer: int, what: Callable) -> void:
	var was: int = who
	if split() and peer in [1, 2]:
		who = TWO if peer == 2 else ONE
	what.call()
	who = was


## To samo po kolei w imieniu każdego gracza przy tym ekranie.
func each(what: Callable) -> void:
	if not split():
		what.call()
		return
	var was: int = who
	for one: int in [ONE, TWO]:
		who = one
		what.call()
	who = was


## Dokąd dokładać ekrany gracza.
func stage() -> Node:
	return view if who == TWO else get_tree().current_scene


## Pad gracza, do którego należy kontrolka (bez niej: tego, którego kod się wykonuje).
func pad(node: Node = null) -> Node:
	return second if split() and (who if node == null else whose(node)) == TWO else Pad


## Kamera gracza, a dla rzeczy ze świata ta bliższa.
func eye(at: Vector3) -> Camera3D:
	var cam: Camera3D = get_tree().root.get_camera_3d()
	if not split() or who == ONE:
		return cam
	var other: Camera3D = view.get_camera_3d()
	if who == TWO or cam == null:
		return other
	return cam if other == null or cam.global_position.distance_squared_to(at) <= other.global_position.distance_squared_to(at) else other


## Kamery wszystkich graczy przy tym ekranie.
func eyes() -> Array[Camera3D]:
	var out: Array[Camera3D] = []
	for v: Viewport in [get_tree().root, view]:
		if v != null and v.get_camera_3d() != null:
			out.append(v.get_camera_3d())
	return out


## Widoki, w których widać świat.
func views() -> Array[Viewport]:
	var out: Array[Viewport] = [get_tree().root]
	if _halved:
		out.append(view)
	return out


class Gate extends Node:
	var whose: int = 0

	func _init(one: int, order: int) -> void:
		whose = one
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_thread_group = Node.PROCESS_THREAD_GROUP_MAIN_THREAD
		process_thread_group_order = order

	func _process(_delta: float) -> void:
		Couch.who = whose

	func _physics_process(_delta: float) -> void:
		Couch.who = whose


## Kod gracza wykonuje się osobno, po świecie (order między bramkami).
static func _queue(node: Node, order: int) -> void:
	node.process_thread_group = Node.PROCESS_THREAD_GROUP_MAIN_THREAD
	node.process_thread_group_order = order


## Level stawia postacie: drugiej miejsce jest w drugim widoku.
func seat_player(p: Player, players: Node) -> void:
	if p.name != "2":
		_queue(p, 20)
		players.add_child(p)
		return
	clear_view()
	var was: int = who
	who = TWO
	view.add_child(p)
	who = was


## Poziom znika, a z nim drugi gracz i jego ekrany.
func clear_view() -> void:
	if view == null:
		return
	for kid: Node in view.get_children():
		if kid.name != &"Kursor":
			kid.free()
	_roomy = [false, false]


# --- Wybór w menu ----------------------------------------------------------------------------------------------------

func pick(on: bool) -> void:
	picking = on
	if on:
		_ghosts.clear()
		guest_pad = -1
		host_pad = Pad.device() if two_pads and Pad.active and Pad.device() in Input.get_connected_joypads() else -1
		_hand_over()
	changed.emit()


func set_two_pads(on: bool) -> void:
	two_pads = on
	pick(true)


func ready_to_play() -> bool:
	return guest_pad >= 0 and (host_pad >= 0 or not two_pads)


## Jeden gra na klawiaturze, więc podłączony pad może być tylko drugiego gracza: nie trzeba niczego wciskać.
func _hand_over() -> void:
	if guest_pad >= 0 or two_pads and host_pad < 0:
		return
	for id: int in Input.get_connected_joypads():
		if id != host_pad and not id in _ghosts:
			_sure = false
			_take(id)
			return


func _take(id: int) -> void:
	guest_pad = id
	if second != null:
		second.take_over(id)


## Pad woła to dla każdego zdarzenia z pada. true = to nie jest pad pierwszego gracza.
func takes(event: InputEvent) -> bool:
	if role != HOST and not picking:
		return false
	var button := event as InputEventJoypadButton
	var now: int = Time.get_ticks_msec()
	if event.device != host_pad and event.device != guest_pad:
		if button == null or not button.pressed or event.device in _ghosts or ready_to_play() and _sure:
			return true
		if now - int(_last_press.get(button.button_index, -9999)) < TWICE:
			_ghosts.append(event.device)
			return true
		if two_pads and host_pad < 0:
			host_pad = event.device
			_hand_over()
		else:
			_take(event.device)
			_sure = true
		changed.emit()
		_last_press[button.button_index] = now
		return event.device == guest_pad
	if button != null and button.pressed:
		_last_press[button.button_index] = now
	if event.device == host_pad:
		return false
	if button != null:
		_sure = true
	if second != null:
		second.feed(event)
	return true


func _on_joy(device: int, connected: bool) -> void:
	if connected:
		_ghosts.erase(device)
		if picking or split():
			_hand_over()
	elif device == guest_pad:
		guest_pad = -1
		if picking:
			_hand_over()
	elif device == host_pad:
		host_pad = -1
	changed.emit()


# --- Gra -------------------------------------------------------------------------------------------------------------

## Gra sam: gospodarz słucha tylko na tym komputerze, więc zapora Windows o nic nie pyta.
func start_solo() -> Error:
	var err: Error = Net.host_local(0)
	if err == OK:
		role = SOLO
	return err


## Dwóch graczy w jednej grze. Dalej jak zwykle: Net.start_game().
func start_split() -> Error:
	var tree: SceneTree = get_tree()
	var w: Window = get_window()
	picking = false
	role = HOST
	_old = {"aspect": w.content_scale_aspect, "base": w.content_scale_size, "api": tree.get_multiplayer()}
	_mouse = [Input.mouse_mode, Input.MOUSE_MODE_CAPTURED]
	_roomy = [false, false]
	view = SubViewport.new()
	view.name = "Widok"
	view.size = Vector2i(960, 1080)
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.audio_listener_enable_3d = true
	view.handle_input_locally = true
	view.canvas_item_default_texture_filter = w.canvas_item_default_texture_filter
	_queue(view, 40)
	add_child(view)
	view.notify_mouse_entered()
	_cursors = [_make_cursor(self), _make_cursor(view)]
	for g: Array in [[ONE, 10], [TWO, 30], [ANY, 50]]:
		_gates.append(Gate.new(g[0], g[1]))
		add_child(_gates.back())
	set_physics_process(true)
	CouchApi.clear()
	tree.set_multiplayer(CouchApi.new())
	var home: String = str(view.get_path())
	tree.set_multiplayer(CouchApi.new(CouchApi.SCREEN), home + "/2/HUD")       # najpierw dokładniejsze ścieżki: wygrywa pierwsza pasująca
	tree.set_multiplayer(CouchApi.new(CouchApi.BODY), home + "/2")
	tree.set_multiplayer(CouchApi.new(CouchApi.SCREEN), home)
	second = (load("res://scripts/core/pad.gd") as GDScript).new()
	second.name = "Pad2"
	second.seat = 2
	add_child(second)
	second.take_over(guest_pad)
	w.window_input.connect(_on_window_input)
	Settings.load_mate()
	Net.names = {1: Net.local_name, 2: "Player 2"}
	Net.looks = {1: Settings.look, 2: Settings.mate["look"]}
	Net.player_list_changed.emit()
	return OK


## Koniec podzielonego ekranu (wyjście do menu głównego).
func stop() -> void:
	if role == HOST:
		_halve(false)
		role = NONE
		clear_view()
		var tree: SceneTree = get_tree()
		for sync: Node in tree.root.find_children("*", "MultiplayerSynchronizer", true, false):
			(sync as MultiplayerSynchronizer).root_path = NodePath()          # prawdziwa sieć ich nie zna: krzyczałaby przy sprzątaniu poziomu
		var home: String = str(view.get_path())
		for path: String in ["/2/HUD", "/2", ""]:
			tree.set_multiplayer(null, home + path)
		tree.set_multiplayer(_old["api"])
		CouchApi.clear()
		for n: Node in _gates + [view, second, _cursors[0].get_parent()]:
			n.queue_free()
		_gates.clear()
		view = null
		second = null
		_cursors = [null, null]
		set_physics_process(false)
		who = ANY
		var w: Window = get_window()
		w.window_input.disconnect(_on_window_input)
		w.content_scale_factor = 1.0
		Input.mouse_mode = _mouse[0] as Input.MouseMode
	role = NONE


## Zdarzenie z pada drugiego gracza trafia do jego widoku. near: pozycja już we współrzędnych widoku.
func play(ev: InputEvent, near: bool = false) -> void:
	var was: int = who
	who = TWO
	view.push_input(ev, near)
	if view != null and not view.is_input_handled():
		get_tree().call_group("horns", "honk_key", ev)
	who = was


func _process(_delta: float) -> void:
	if not split():
		return
	who = WORLD
	_halve(not wide())
	if not _halved:
		return
	_fit()
	_pin()
	if _mouse[0] == Input.MOUSE_MODE_VISIBLE:
		_follow_mouse()
	for i in 2:
		_draw_cursor(i)


func _physics_process(_delta: float) -> void:
	who = WORLD


# --- Dwa obrazy w jednym oknie ---------------------------------------------------------------------------------------

## Połowa ekranu gracza (0 albo 1) [piksele okna].
func half(i: int) -> Rect2i:
	var all: Vector2i = get_window().size
	var left: int = all.x / 2
	return Rect2i(0, 0, left, all.y) if (i == 1) == swapped else Rect2i(left, 0, all.x - left, all.y)


## Cała szerokość (menu, wczytywanie, podsumowanie) albo dwie połówki (gra).
func _halve(on: bool) -> void:
	if on == _halved:
		return
	_halved = on
	var w: Window = get_window()
	if on:
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_fit()
		Pad.center_pointer()
		second.center_pointer()
	else:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		RenderingServer.viewport_attach_to_screen(view.get_viewport_rid(), Rect2(), DisplayServer.INVALID_WINDOW_ID)
		w.content_scale_aspect = _old["aspect"]
		w.content_scale_size = _old["base"]
		w.content_scale_factor = 1.0
	_real_mouse()


## Rozmiar obu obrazów: taki, jaki miałoby okno wielkości połowy ekranu.
func _fit() -> void:
	var w: Window = get_window()
	var base := Vector2(_old["base"])
	for i in 2:
		var px := Vector2(half(i).size)
		var k: float = minf(px.x / base.x, px.y / base.y)
		var big: float = HUD_SCALE if _mouse[i] == Input.MOUSE_MODE_CAPTURED and not _roomy[i] else 1.0
		var inside := Vector2i((px / k).round())
		if i == 0:
			if w.content_scale_size != inside or w.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_KEEP:
				w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
				w.content_scale_size = inside
			if w.content_scale_factor != big:
				w.content_scale_factor = big
		else:
			if view.size != Vector2i(px):
				view.size = Vector2i(px)
			var room := Vector2i((px / (k * big)).round())
			if view.size_2d_override != room:
				view.size_2d_override = room
	for what: StringName in COPY:
		if view.get(what) != w.get(what):
			view.set(what, w.get(what))


## Godot kładzie węższy obraz na środku okna - przesuwamy go na połowę gracza. Okno samo wraca na środek przy każdej zmianie rozmiaru i skali.
func _pin() -> void:
	var w: Window = get_window()
	RenderingServer.viewport_attach_to_screen(w.get_viewport_rid(), Rect2(half(0)), w.get_window_id())
	RenderingServer.viewport_attach_to_screen(view.get_viewport_rid(), Rect2(half(1)), w.get_window_id())


func _real_mouse() -> void:
	if _halved:
		var on: bool = _mouse[0] == Input.MOUSE_MODE_VISIBLE
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if on else Input.MOUSE_MODE_CAPTURED
		_cursors[0].visible = on
		if on:
			Pad.center_pointer()
			DisplayServer.warp_mouse(half(0).get_center())
	else:
		Input.mouse_mode = _mouse[0] as Input.MouseMode
		if _cursors[0] != null:
			_cursors[0].visible = false


## Menu na połowie ekranu: prawdziwa mysz jest schowana i co klatkę wraca na środek połowy, a o ile się ruszyła, o tyle jedzie nasz kursor.
## (Złapana by nie działała: Godot nie podaje wtedy myszy przyciskom.)
func _follow_mouse() -> void:
	if not get_window().has_focus() or DisplayServer.get_name() == "headless":
		return
	var rest: Vector2i = half(0).get_center()
	var by: Vector2i = DisplayServer.mouse_get_position() - get_window().position - rest
	if by != Vector2i.ZERO:
		DisplayServer.warp_mouse(rest)
		_glide(Vector2(by))


## Ruch myszy o tyle pikseli ekranu.
func _glide(by: Vector2) -> void:
	var w: Window = get_window()
	var xf: Transform2D = w.get_final_transform()
	Pad.move_pointer(xf.affine_inverse().basis_xform(by))
	var ev := InputEventMouseMotion.new()
	ev.position = xf * Pad.pointer()
	ev.global_position = ev.position
	ev.relative = by
	ev.screen_relative = by
	ev.button_mask = Input.get_mouse_button_mask()
	w.push_input(ev)


## Prawdziwe zdarzenia należą do pierwszego gracza. W menu na połowie ekranu mysz stoi gdzie indziej niż nasz kursor: zanim okno rozda jej
## zdarzenie, dostaje ono miejsce kursora (ten sam obiekt idzie dalej), więc przyciski działają jak zawsze.
func _on_window_input(event: InputEvent) -> void:
	who = ONE
	if not _halved or _mouse[0] != Input.MOUSE_MODE_VISIBLE or not event is InputEventMouse or event.device == Pad.DEVICE:
		return
	event.position = get_window().get_final_transform() * Pad.pointer()
	event.global_position = event.position
	if event is InputEventMouseMotion:
		event.relative = Vector2.ZERO          # ruch liczy _follow_mouse
		event.screen_relative = Vector2.ZERO


func _make_cursor(into: Node) -> TextureRect:
	var top := CanvasLayer.new()
	top.name = "Kursor"
	top.layer = 125
	into.add_child(top)
	var c := TextureRect.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	top.add_child(c)
	return c


## Te same obrazki co prawdziwy kursor (ComputerScreen.set_cursor).
func _draw_cursor(i: int) -> void:
	var c: TextureRect = _cursors[i]
	if not c.visible:
		return
	var v: Viewport = view if i == 1 else get_tree().root
	var p: Node = second if i == 1 else Pad
	var under: Control = v.gui_get_hovered_control()
	var hand: bool = under != null and under.get_cursor_shape(under.get_local_mouse_position()) == Control.CURSOR_POINTING_HAND
	var down: bool = second.clicking(MOUSE_BUTTON_LEFT) if i == 1 else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	c.texture = load(ComputerScreen.CURSOR % (("raczka" if hand else "strzalka") + ("_klik" if down else "")))
	var k: float = 1.0 / maxf(v.get_final_transform().get_scale().x, 0.1)
	c.scale = Vector2(k, k)
	c.position = p.pointer() - (Vector2(21, 5) if hand else Vector2(9, 6)) * k
