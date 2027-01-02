class_name MiniGame
extends Node3D
## Wspólna podstawa minigierek w Siedzibie (rzutki, zespół, automat, siłomierz, siłowanie na rękę).
##
## Miejsca (seats) rozdaje host: E przy MiniSeat -> prośba -> _rpc_seats u wszystkich. Kto gra, ma w Player.minigame tę grę
## i jego postacią rządzi ona: stoi w spot(), ma własną kamerę (view), a mysz i klawisze idą do mouse() i key().
## E kończy grę. Postać rusza się u wszystkich tak, jak każe pose() - to samo miejsce co emotki (WorkerEmotes "gra").
##
## Podklasa nadpisuje: seat_text, spot, view, pose, key, mouse, tick (gracz), joined / left (każdy), make_hud, state / set_state.
## Nieużywana gra nic nie liczy (set_process(false)).

const SOUNDS: String = "res://assets/audio/minigry/%s.ogg"
const MODELS: String = "res://assets/models/minigry/%s.glb"
const PAD_KEYS: Dictionary = {Pad.CROSS: "Space", "R2": "LMB", "L1": "A", "R1": "D", Pad.UP: "W", Pad.DOWN: "S", Pad.LEFT: "A", Pad.RIGHT: "D"}
const ENTER_TIME: float = 0.35     ## [s] tyle postać dochodzi na swoje miejsce

var seats: Array[int] = []         ## czyje jest miejsce (peer, 0 = wolne)
var hands: Array[EmoteFx] = []     ## rekwizyty w rękach gracza na danym miejscu
var _asked: float = 0.0
var _own: Array[Dictionary] = [{}, {}]      ## to, co każdy gracz przy tym ekranie ma w grze swoje (own_get); drugi tylko na podzielonym ekranie

var me: int:                       ## moje miejsce (-1 = nie gram)
	set(v): own_set(&"me", v)
	get: return own_get(&"me", -1)
var cam: Camera3D:                 ## kamera gry (null = oczy postaci)
	set(v): own_set(&"cam", v)
	get: return own_get(&"cam", null)
var _cam_back: float:
	set(v): own_set(&"_cam_back", v)
	get: return own_get(&"_cam_back", 0.0)
var _in_t: float:
	set(v): own_set(&"_in_t", v)
	get: return own_get(&"_in_t", 0.0)


func _init(count: int = 1) -> void:
	seats.resize(count)
	seats.fill(0)
	hands.resize(count)


func _ready() -> void:
	process_priority = 100   # po animacji, żeby rekwizyty szły za bieżącą pozą
	set_process(false)
	Net.peer_ready.connect(_on_peer_ready)
	Net.peer_left.connect(_on_peer_left)


## O którego gracza chodzi: tego, czyj kod się wykonuje (Couch.who), a w kodzie świata tego, kto gra (gdy obaj - pierwszego).
func own_slot() -> int:
	if not Couch.split() or Couch.who == Couch.ONE:
		return 0
	return 1 if Couch.who == Couch.TWO or int(_own[0].get(&"me", -1)) < 0 and int(_own[1].get(&"me", -1)) >= 0 else 0


func own_get(key: StringName, first: Variant) -> Variant:
	var mine_: Dictionary = _own[own_slot()]
	if not mine_.has(key):
		mine_[key] = first
	var v: Variant = mine_[key]
	if typeof(v) == TYPE_OBJECT and not is_instance_valid(v):      # HUD albo kamera już skasowane (wyjście do menu)
		v = null
		mine_[key] = null
	return v


func own_set(key: StringName, v: Variant) -> void:
	_own[own_slot()][key] = v


## Czy na tym miejscu siedzi gracz sprzed tego ekranu.
func local(seat: int) -> bool:
	return seat >= 0 and seat < seats.size() and seats[seat] != 0 and Net.mine(seats[seat])


## Dla każdego gracza przy tym ekranie, który teraz gra.
func each_me(what: Callable) -> void:
	Couch.each(func() -> void:
		if me >= 0:
			what.call())


func _exit_tree() -> void:
	for i in seats.size():
		var p: Player = Net.get_player(seats[i]) if seats[i] != 0 else null
		if p != null and p.minigame == self:
			Couch.as_owner(p, _free_player.bind(p))


# --- Do nadpisania ------------------------------------------------------------------------------------------------

func seat_text(_seat: int) -> String:
	return ""


## Gdzie stoi gracz (stopy, -Z = przód), w układzie gry. Musi tam być wolne miejsce: po grze postać zostaje, gdzie stała.
func spot(_seat: int) -> Transform3D:
	return Transform3D.IDENTITY


## Kamera gracza w układzie gry; IDENTITY = jego własne oczy (wtedy ustawia je gra w tick).
func view(_seat: int) -> Transform3D:
	return Transform3D.IDENTITY


## Pole widzenia kamery gry [stopnie].
func view_fov(_seat: int) -> float:
	return 60.0


## Czy kamera gry widzi moją postać.
func shows_me() -> bool:
	return true


## Poza postaci na miejscu `seat` (klocki WorkerMotion), u każdego gracza co klatkę.
func pose(_m: WorkerMotion, _t: float, _seat: int) -> void:
	pass


## Klawisz albo przycisk myszy grającego. true = zużyty.
func key(_event: InputEvent) -> bool:
	return false


func mouse(_relative: Vector2, _sens: float) -> void:
	pass


## Który klawisz (Pad.KEYS, Pad.CLICKS) udaje przycisk pada. Kwadrat zawsze kończy grę, Options otwiera menu.
func pad_key(button: String) -> String:
	return PAD_KEYS.get(button, "")


## Czy lewa gałka też wodzi myszą (gry z kursorem).
func pad_cursor() -> bool:
	return false


## Co klatkę fizyki u grającego.
func tick(_delta: float) -> void:
	pass


## Co klatkę u grającego, przed frame().
func my_frame(_delta: float) -> void:
	pass


## Co klatkę u każdego, dopóki ktoś gra.
func frame(_delta: float) -> void:
	pass


func joined(_seat: int, _player: Player) -> void:
	pass


func left(_seat: int) -> void:
	pass


## true = gracz sam patrzy, dokąd chce (obrót ustawia gra w mouse / frame).
func free_look() -> bool:
	return false


## Kontrolka na HUD-zie grającego (HudMiniGame).
func make_hud() -> Control:
	return null


## Podpowiedź na dole ekranu: "[E]: zejdź".
func hint() -> String:
	return ""


## Host: stan dla kogoś, kto właśnie doszedł.
func state() -> Array:
	return []


func set_state(_s: Array) -> void:
	pass


# --- Siadanie i wstawanie -----------------------------------------------------------------------------------------

func playing() -> bool:
	return seats.any(func(p: int) -> bool: return p != 0)


func count() -> int:
	return seats.reduce(func(n: int, p: int) -> int: return n + int(p != 0), 0)


func seat_of(peer: int) -> int:
	return seats.find(peer) if peer != 0 else -1


func who(seat: int) -> String:
	return Net.get_player_name(seats[seat]) if seats[seat] != 0 else ""


## Moja postać wciska E przy grze.
func join(seat: int) -> void:
	var p: Player = Net.me(self)
	if p == null or p.minigame != null or Time.get_ticks_msec() / 1000.0 - _asked < 0.4:
		return
	if p.gear.in_hand() or p.grabber.is_holding():
		get_tree().call_group("hud", "tell", "Put down what you're holding first!", "CartoonRed")
		return
	_asked = Time.get_ticks_msec() / 1000.0
	if multiplayer.is_server():
		_server_join(multiplayer.get_unique_id(), seat)
	else:
		_rpc_ask_join.rpc_id(1, seat)


## Moja postać kończy (E, przewrócenie). U siebie od razu, host potwierdza resztę.
func leave() -> void:
	if me < 0:
		return
	var id: int = multiplayer.get_unique_id()
	var seat: int = me
	_asked = Time.get_ticks_msec() / 1000.0   # to samo E nie może od razu zacząć od nowa
	_empty(me)
	if multiplayer.is_server():
		_server_leave(id, seat)
	else:
		_rpc_ask_leave.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_join(seat: int) -> void:
	if multiplayer.is_server():
		_server_join(multiplayer.get_remote_sender_id(), seat)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_leave() -> void:
	if multiplayer.is_server():
		_server_leave(multiplayer.get_remote_sender_id())


func _server_join(peer: int, seat: int) -> void:
	var p: Player = Net.get_player(peer)
	if p == null or p.minigame != null or p.vehicle != null or p.is_down() or p.cuffed or p.global_position.distance_to(global_position) > 6.0:
		return
	if seat < 0:
		seat = seats.find(0)
	if seat < 0 or seat >= seats.size() or seats[seat] != 0:
		return
	var now: Array[int] = seats.duplicate()
	now[seat] = peer
	tell(&"_rpc_seats", [now])
	server_joined(seat)


## seat: miejsce, które host już u siebie zwolnił (-1 = szukaj po graczu).
func _server_leave(peer: int, seat: int = -1) -> void:
	var now: Array[int] = seats.duplicate()
	if seat < 0:
		seat = now.find(peer)
	if seat >= 0:
		now[seat] = 0
	tell(&"_rpc_seats", [now])
	server_left(seat)


## Host, po tym jak wszyscy dostali nową listę miejsc (seat = -1: ten gracz tu nie siedział).
func server_joined(_seat: int) -> void:
	pass


func server_left(_seat: int) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func _rpc_seats(list: Array) -> void:
	for i in seats.size():
		if seats[i] != 0 and seats[i] != int(list[i]):
			_empty(i)
	for i in seats.size():
		if seats[i] != int(list[i]):
			seats[i] = int(list[i])
			if Net.mine(seats[i]):
				Couch.as_peer(seats[i], func() -> void: _in_t = 0.0)
	_seat_players()
	set_process(playing() or _going_back())


## Postacie mogą dojść później niż lista (ktoś wczytuje poziom) - dlatego sprawdzamy to też co klatkę.
func _seat_players() -> void:
	for i in seats.size():
		var p: Player = Net.get_player(seats[i]) if seats[i] != 0 else null
		if p == null or p.minigame == self:
			continue
		p.minigame = self
		p.velocity = Vector3.ZERO
		p.flying = false
		if p.emotes.is_playing():
			p.emotes.stop(true)
		var model: CharacterModel = p.get_model()
		if model.motion != null:
			model.motion.live_pose = pose.bind(i)
		model.play_emote("gra")
		var fx := EmoteFx.new()
		fx.model = model
		add_child(fx)
		hands[i] = fx
		if p.is_local:
			Couch.as_owner(p, func() -> void:
				me = i
				_in_t = 0.0
				Couch.roomy = true
				p.grabber.release()
				p.emotes.local_input(false)   # zamyka koło emotek
				joined(i, p))
		else:
			joined(i, p)


func _empty(seat: int) -> void:
	var p: Player = Net.get_player(seats[seat])
	seats[seat] = 0
	if p != null and p.minigame == self:
		Couch.as_owner(p, _free_player.bind(p))
	if hands[seat] != null:
		hands[seat].queue_free()
		hands[seat] = null
	left(seat)


func _free_player(p: Player) -> void:
	p.minigame = null
	var model: CharacterModel = p.get_model()
	model.stop_emote()
	if not p.is_local:
		return
	me = -1
	Couch.roomy = false
	p.velocity = Vector3.ZERO
	p.reset_view()
	if cam != null and is_inside_tree() and cam.is_inside_tree():
		_cam_back = 0.25


func _on_peer_left(peer: int) -> void:
	if multiplayer.is_server() and seat_of(peer) >= 0:
		_server_leave(peer)


func _on_peer_ready(peer: int) -> void:
	if multiplayer.is_server() and peer != multiplayer.get_unique_id():
		_rpc_all.rpc_id(peer, seats, state())


@rpc("authority", "call_remote", "reliable")
func _rpc_all(list: Array, s: Array) -> void:
	_rpc_seats(list)
	if not s.is_empty():
		set_state(s)


## Do wszystkich (razem ze mną); bez sieci po prostu wywołanie.
func tell(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


## Kto przysłał RPC "any_peer, call_local": jego miejsce (-1 = nie gra, więc nie ma nic do gadania).
func sender_seat() -> int:
	var id: int = multiplayer.get_remote_sender_id()
	return seat_of(id if id != 0 else multiplayer.get_unique_id())


# --- Moja postać --------------------------------------------------------------------------------------------------

## Woła Player zamiast zwykłego chodzenia.
func drive(p: Player, delta: float) -> void:
	_in_t += delta
	var goal: Transform3D = global_transform * spot(me)
	var k: float = clampf(delta / maxf(ENTER_TIME - _in_t, delta), 0.0, 1.0) if _in_t < ENTER_TIME else 1.0 - exp(-9.0 * delta)
	p.global_position = p.global_position.lerp(goal.origin, k)
	if not free_look():
		p.rotation.y = lerp_angle(p.rotation.y, atan2(goal.basis.z.x, goal.basis.z.z), k)
	if Keys.is_action_just_pressed("interact") and not Settings.input_blocked() and _in_t > 0.25:
		leave()
		return
	tick(delta)


func _process(delta: float) -> void:
	_seat_players()
	each_me(my_frame.bind(delta))
	if playing():
		frame(delta)
	Couch.each(_move_camera.bind(delta))
	if not playing() and not _going_back():
		set_process(false)


## Czyjaś kamera jeszcze wraca do oczu.
func _going_back() -> bool:
	return _own.any(func(mine_: Dictionary) -> bool: return float(mine_.get(&"_cam_back", 0.0)) > 0.0)


func _move_camera(delta: float) -> void:
	if me < 0:
		if _cam_back > 0.0:   # powrót do oczu
			_cam_back -= delta
			var p: Player = Net.me(self)
			if p == null:
				return
			cam.global_transform = cam.global_transform.interpolate_with(p.camera.global_transform, 1.0 - exp(-16.0 * delta))
			if (_cam_back <= 0.0 or p.is_down() or p.vehicle != null or p.minigame != null) and cam.current:
				_cam_back = 0.0
				p.camera.make_current()
		return
	var v: Transform3D = view(me)
	if v == Transform3D.IDENTITY:
		return
	v = global_transform * v
	var pl: Player = Net.me(self)
	if pl == null:       # właśnie wychodzi z gry
		return
	var eyes: Camera3D = pl.camera
	if cam == null:
		cam = Camera3D.new()
		cam.top_level = true
		cam.near = 0.03
		cam.far = eyes.far
		if not shows_me():
			cam.cull_mask &= ~pl.own_layer()
		pl.add_child(cam)          # u drugiego gracza musi być w jego widoku
	if not cam.current:
		cam.global_transform = eyes.global_transform
		cam.fov = eyes.fov
		cam.make_current()
	var k: float = 1.0 - exp(-8.0 * delta)
	cam.global_transform = cam.global_transform.interpolate_with(v, k)
	cam.fov = lerpf(cam.fov, view_fov(me), k)


## Kamera krążąca wokół punktu (układ gry): yaw 0 = od strony +Z. Nie wchodzi w ściany.
func orbit(pivot: Vector3, yaw: float, pitch: float, dist: float) -> Transform3D:
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var from: Vector3 = to_global(pivot)
	var q := PhysicsRayQueryParameters3D.create(from, to_global(pivot + dir * (dist + 0.2)), 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		dist = maxf(from.distance_to(hit["position"]) - 0.2, 0.5)
	return Transform3D(Basis.IDENTITY, pivot + dir * dist).looking_at(pivot, Vector3.UP)


# --- Klocki dla gier ----------------------------------------------------------------------------------------------

func sound(id: String, at: Vector3, db: float = 0.0, pitch: float = 1.0) -> void:
	GearFx.sound(get_tree(), SOUNDS % id, to_global(at), db, pitch, 26.0)


func model(id: String, parent: Node = self) -> Node3D:
	var n: Node3D = (load(MODELS % id) as PackedScene).instantiate()
	parent.add_child(n)
	return n


## Rekwizyt w ręku: u siebie widać go tylko kamerą gry, nie własnymi oczami (tak jak całą postać).
func prop(seat: int, id: String) -> Node3D:
	var n: Node3D = model(id, hands[seat])
	var p: Player = Net.get_player(seats[seat])
	if p != null and p.is_local:
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).layers = p.own_layer()
	LampGate.split(n, LampGate.LAYER)
	return n


## Płaski obrazek z assets/textures/minigry (przodem w stronę +Z); glow = świeci sam.
func sheet(id: String, size: Vector2, at: Transform3D, glow: float = 0.0, cut: bool = false) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/minigry/%s.png" % id)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.75
	if cut:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	if glow > 0.0:
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = glow
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.transform = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func label(at: Transform3D, size: int, color: Color, outline: int = 0) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.hud_font(800)
	l.font_size = size
	l.pixel_size = 0.001
	l.outline_size = outline
	l.outline_modulate = UITheme.INK
	l.modulate = color
	l.transform = at
	add_child(l)
	return l


func say(text: String, style: String = "CartoonYellow") -> void:
	get_tree().call_group("hud", "tell", text, style)


## Napis i konfetti nad grą, gdy padł rekord.
func cheer(at: Vector3) -> void:
	GearFx.word(get_tree(), "RECORD!", to_global(at), UITheme.HUD_YELLOW)
	GearFx.confetti(get_tree(), to_global(at), Vector3.UP)


## "Pati 180 pkt" albo "" gdy jeszcze nikt nie grał.
static func record_text(id: String, unit: String) -> String:
	var r: Dictionary = Company.records.get(id, {})
	return "" if r.is_empty() else "%s  %d%s" % [r["name"], int(r["score"]), unit]
