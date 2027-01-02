class_name PlayToy
extends MiniGame
## Zabawka z placu zabaw: huśtawka, karuzela, kaczka na sprężynie, zjeżdżalnia. Stawia ją CityDecor.put (PlayToy.make).
##
## Kto na niej jedzie, ten liczy swój ruch i rozsyła go innym (_rpc_ride). Postać siedzi w ride() - u wszystkich dokładnie
## na zabawce, razem z przechyłem. Lot po zeskoku albo wypadnięciu (fling) też należy do gry: kamera leci za postacią, a SPACJA
## tuż przed ziemią ratuje lądowanie. Bez niej kończy się glebą.
##
## Podklasa nadpisuje: ride, sit (poza), step (ruch u jadącego), coast (ruch u reszty), pack / unpack, press, landed, push_text / pushed.

const TOYS: Array[String] = ["hustawka", "karuzela", "bujak", "zjezdzalnia"]
const SEND: float = 1.0 / 15.0
const GRAVITY: float = 11.0
const SAVE_TIME: float = 0.34         ## [s] SPACJA najwyżej tyle przed ziemią = lądowanie na nogach

class Rider:
	var peer: int = 0
	var base := Transform3D.IDENTITY  ## zwykłe położenie modelu względem gracza
	var fly: bool = false
	var v := Vector3.ZERO
	var from := Vector3.ZERO          ## skąd wyleciał
	var t: float = 0.0                ## czas lotu
	var ready_at: float = -9.0        ## kiedy wcisnął SPACJĘ w locie

var riders: Array[Rider] = []
var slot: int = -1                    ## numer w GardenProps (kaczka, karuzela), -1 = stoi na stałe
var props: GardenProps
var _send_t: float:
	set(v): own_set(&"_send_t", v)
	get: return own_get(&"_send_t", 0.0)
var _late: float = 0.0                ## ile zabawka jeszcze się rusza po zejściu


static func make(kind: String) -> PlayToy:
	match kind:
		"hustawka": return SwingToy.new()
		"karuzela": return SpinToy.new()
		"bujak": return DuckToy.new()
		"zjezdzalnia": return SlideToy.new()
	return null


func _init(count: int = 1) -> void:
	super(count)
	for i in count:
		riders.append(Rider.new())


# --- Do nadpisania ------------------------------------------------------------------------------------------------

## Postać na zabawce: stopy stojącej postaci, -Z = przód, z przechyłem (układ gry).
func ride(_seat: int) -> Transform3D:
	return Transform3D.IDENTITY


func sit(_m: WorkerMotion, _t: float, _seat: int) -> void:
	pass


## Ruch zabawki u jadącego, co klatkę.
func step(_delta: float) -> void:
	pass


## Ruch zabawki u każdego, co klatkę (także po zejściu, dopóki _late > 0).
func coast(_delta: float) -> void:
	pass


func pack(_seat: int) -> Array:
	return []


func unpack(_seat: int, _data: Array) -> void:
	pass


## Klawisz w czasie jazdy (już bez powtórzeń).
func press(_code: int) -> void:
	pass


## Mój lot się skończył. stood = na nogach.
func landed(_at: Vector3, _stood: bool) -> void:
	pass


## Jak daleko od środka zabawki stawia się tego, kto z niej schodzi [m].
func exit_r() -> float:
	return 0.0


## Co może zrobić kumpel, który stoi obok zajętego miejsca ("" = nic).
func push_text(_seat: int) -> String:
	return ""


func pushed(_seat: int, _dir: float) -> void:
	pass


# --- Wspólne ------------------------------------------------------------------------------------------------------

func gone() -> bool:
	return slot >= 0 and props != null and props.is_knocked(slot)


func flying(seat: int) -> bool:
	return riders[seat].fly


func spot(seat: int) -> Transform3D:
	return ride(seat)


func joined(seat: int, p: Player) -> void:
	var r: Rider = riders[seat]
	r.peer = seats[seat]
	r.base = p.get_model().transform
	r.fly = false
	_late = 0.0


func left(seat: int) -> void:
	var r: Rider = riders[seat]
	var p: Player = Net.get_player(r.peer) if r.peer != 0 else null
	if p != null:
		p.get_model().transform = r.base
	r.peer = 0
	r.fly = false
	_late = 12.0


func server_joined(seat: int) -> void:
	var peds: PedestrianManager = PedestrianManager.instance
	if peds != null and is_instance_valid(peds) and peds.social != null and randf() < 0.7:
		peds.social.on_emote(Net.get_player(seats[seat]), "plac_" + comment())


## Pod jakim kluczem PedLines przechodnie to komentują.
func comment() -> String:
	return "hustawka"


func join(seat: int) -> void:
	if gone():
		return
	if seat >= 0 and seats[seat] != 0 or seat < 0 and not seats.has(0):
		if push_text(maxi(seat, 0)) != "" and Time.get_ticks_msec() / 1000.0 - _asked > 0.35:
			_asked = Time.get_ticks_msec() / 1000.0
			var p: Player = Net.me(self)
			tell(&"_rpc_push", [maxi(seat, 0), signf(to_local(p.global_position).z)])
		return
	super(seat)


@rpc("any_peer", "call_local", "reliable")
func _rpc_push(seat: int, dir: float) -> void:
	if seat < 0 or seat >= seats.size() or seats[seat] == 0 or riders[seat].fly:
		return
	pushed(seat, clampf(dir, -1.0, 1.0))
	sound("odepchniecie", ride(seat).origin + Vector3.UP * 0.6, -4.0, randf_range(0.92, 1.1))


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	if riders[seat].fly:
		_flail(m, t)
	else:
		sit(m, t, seat)


## Lot: wiosłuje rękami i nogami.
func _flail(m: WorkerMotion, t: float) -> void:
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var a: float = t * 15.0 + PI * i
		m.hand(i, Vector3(s * (0.44 + 0.05 * sin(a)), 1.02 + 0.22 * sin(a), -0.10 + 0.24 * cos(a)), 1.0, 0.0, 0.0)
		m.elbow_out(i, 1.0)
		m.curl(i, 0.0)
		m.foot(i, Vector3(s * 0.07, 0.10 + 0.07 * sin(a), 0.17 * cos(a)), -18.0, 0.0, 1.0)
	m.chest(Vector3(-8.0, 0, 4.0 * sin(t * 9.0)))
	m.head(Vector3(10.0, 0, 0))


func drive(p: Player, delta: float) -> void:
	var r: Rider = riders[me]
	if gone() and not r.fly:
		fling(Vector3(randf_range(-2.0, 2.0), 3.6, randf_range(-2.0, 2.0)))
	if not r.fly:
		super(p, delta)
		if me >= 0 and _in_t >= ENTER_TIME:        # siedzi sztywno na zabawce, bez doganiania
			var at: Transform3D = global_transform * ride(me)
			p.global_position = at.origin
			p.rotation.y = atan2(at.basis.z.x, at.basis.z.z)
		return
	r.t += delta
	r.v.y -= GRAVITY * delta
	p.velocity = r.v
	p.collision_mask = 5 | Door.OPEN_LAYER | Pedestrian.LAYER | (GardenProps.PROP_LAYER if r.t > 0.35 else 0)      # wylatuje ze środka zabawki
	p.move_and_slide()
	var wall: bool = p.is_on_wall() and Vector2(r.v.x, r.v.z).length() > 3.0
	if r.t > 0.12 and (p.is_on_floor() or wall) or r.t > 6.0:
		_land(p, not wall and r.t - r.ready_at <= SAVE_TIME)


func _land(p: Player, stood: bool) -> void:
	var r: Rider = riders[me]
	var v: Vector3 = r.v
	var from: Vector3 = r.from
	var at: Vector3 = p.global_position
	leave()
	if stood:
		p.velocity = Vector3(v.x, 0.0, v.z) * 0.25
	else:
		p.velocity = Vector3(v.x, 0.0, v.z) * 0.8
		p.knock_down(Vector3(v.x, 0.0, v.z) * 0.25, 1.5, -1.0, true)
	GearFx.puff(get_tree(), at, Color(0.80, 0.70, 0.52), 14, 1.3, 0.06, 0.7, 1.2)
	_from = from
	landed(at, stood)


var _from := Vector3.ZERO             ## skąd był ostatni lot (dla landed)


## Wylatuję z zabawki z prędkością `v` (świat).
func fling(v: Vector3) -> void:
	if me < 0 or riders[me].fly:
		return
	var p: Player = Net.me(self)
	tell(&"_rpc_fly", [me])
	var r: Rider = riders[me]
	r.v = v
	r.from = p.global_position
	r.t = 0.0
	r.ready_at = -9.0
	p.rotation = Vector3(0, p.rotation.y, 0)
	p.global_position = _free_near(p, p.global_position, 0.0)


## Najbliższe wolne miejsce, żeby kapsuła nie utknęła w samej zabawce.
func _free_near(p: Player, at: Vector3, far: float) -> Vector3:
	if at.y < global_position.y + 0.05:
		at.y = global_position.y + 0.05
	var mid: Vector3 = at - global_position
	mid.y = 0.0
	mid = mid.normalized() if mid.length() > 0.05 else global_basis.z
	for r: float in [0.0, 0.35, 0.7, 1.05, 1.4]:
		for a: float in [0.0, 0.7, -0.7, 1.6, -1.6, PI]:
			var q: Vector3 = at + mid.rotated(Vector3.UP, a) * r
			if Vector2(q.x - global_position.x, q.z - global_position.z).length() >= far and p._space_free(q):
				return q
	return at


@rpc("any_peer", "call_local", "reliable")
func _rpc_fly(seat: int) -> void:
	if sender_seat() != seat or seat < 0:
		return
	var r: Rider = riders[seat]
	r.fly = true
	r.t = 0.0
	var p: Player = Net.get_player(r.peer)
	if p != null:
		p.get_model().transform = r.base
	sound("ziuu", to_local(p.global_position) if p != null else Vector3.UP, -5.0, randf_range(0.9, 1.15))


## Zejście bez lotu: kapsuła obok zabawki, a nie w niej.
func _free_player(p: Player) -> void:
	if p.is_local and me >= 0 and not riders[me].fly:
		p.rotation = Vector3(0, p.rotation.y, 0)
		p.global_position = _free_near(p, p.global_position, exit_r())
	super(p)


func key(event: InputEvent) -> bool:
	var k := event as InputEventKey
	var click := event as InputEventMouseButton
	var code: int = k.physical_keycode if k != null and k.pressed and not k.echo else 0
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		code = KEY_SPACE
	if code == 0 or me < 0:
		return false
	if riders[me].fly:
		if code == KEY_SPACE and riders[me].ready_at < 0.0:       # jedna próba na lot
			riders[me].ready_at = riders[me].t
		return code == KEY_SPACE
	if not code in [KEY_SPACE, KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		return false
	press({KEY_UP: KEY_W, KEY_DOWN: KEY_S, KEY_LEFT: KEY_A, KEY_RIGHT: KEY_D}.get(code, code))
	return true


## Trzymane klawisze: x = prawo, y = przód. Najpierw te z podpowiedzi (W, S, A, D i strzałki), a jak żaden, to klawisze chodzenia
## z ustawień - gracz mógł je zmienić, a podpowiedź i tak pisze W i S.
func held() -> Vector2:
	if Settings.input_blocked():
		return Vector2.ZERO
	var out := Vector2(_down(KEY_D, KEY_RIGHT) - _down(KEY_A, KEY_LEFT), _down(KEY_W, KEY_UP) - _down(KEY_S, KEY_DOWN))
	if out != Vector2.ZERO:
		return out
	return Vector2(Keys.get_axis("move_left", "move_right"), Keys.get_axis("move_back", "move_forward"))


func _process(delta: float) -> void:
	super(delta)
	if not playing() and _late > 0.0:
		_late -= delta
		coast(delta)
		set_process(true)
		if _late <= 0.0:
			set_process(false)


func my_frame(delta: float) -> void:
	if not riders[me].fly and _in_t > ENTER_TIME:
		step(delta)
		_send_t -= delta
		if _send_t <= 0.0 and me >= 0 and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			_send_t = SEND
			_rpc_ride.rpc(pack(me))


func frame(delta: float) -> void:
	coast(delta)
	for i in seats.size():
		var p: Player = Net.get_player(seats[i]) if seats[i] != 0 else null
		if p == null or p.minigame != self or riders[i].fly or p.is_local and _in_time(p) < ENTER_TIME:
			continue
		var at: Transform3D = global_transform * ride(i)
		p.get_model().global_transform = at * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * Player.MODEL_SCALE), Vector3.ZERO)


## Ile już siedzi ten gracz sprzed tego ekranu.
func _in_time(p: Player) -> float:
	return float(_own[1 if Couch.whose(p) == Couch.TWO else 0].get(&"_in_t", 0.0))


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_ride(data: Array) -> void:
	var seat: int = sender_seat()
	if seat >= 0 and not riders[seat].fly:
		unpack(seat, data)


static func _down(a: Key, b: Key) -> float:
	return 1.0 if Keys.is_physical_key_pressed(a) or Keys.is_physical_key_pressed(b) else 0.0


## Kamera za lecącym.
func chase(back: Vector3) -> Transform3D:
	var p: Player = Net.me(self)
	var at: Vector3 = to_local(p.global_position) + Vector3.UP * 0.8
	return Transform3D(Basis.IDENTITY, at + back).looking_at(at, Vector3.UP)


## Punkt ze świata (metry) na układ postaci dla WorkerMotion.
static func body(p: Vector3) -> Vector3:
	return p / Player.MODEL_SCALE


## Rekord u hosta; score w setnych / dziesiątych, tekst robi gra.
func report(id: String, score: int, lower: bool = false) -> void:
	if multiplayer.is_server():
		_server_report(multiplayer.get_unique_id(), id, score, lower)
	else:
		_rpc_report.rpc_id(1, id, score, lower)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_report(id: String, score: int, lower: bool) -> void:
	if multiplayer.is_server():
		_server_report(multiplayer.get_remote_sender_id(), id, score, lower)


func _server_report(peer: int, id: String, score: int, lower: bool) -> void:
	if not id in ["hustawka", "karuzela", "kaczka", "zjezdzalnia"] or score <= 0 or Net.get_player(peer) == null:
		return
	if Company.server_record(id, Net.get_player_name(peer), score, lower):
		tell(&"_rpc_best", [])


@rpc("authority", "call_local", "reliable")
func _rpc_best() -> void:
	cheer(Vector3(0, 2.0, 0))
	sound("brawa", Vector3(0, 1, 0), -6.0)


static func best(id: String, unit: String, div: float, places: int) -> String:
	var r: Dictionary = Company.records.get(id, {})
	return "" if r.is_empty() else "Record: %s  %s %s" % [r["name"], number(int(r["score"]) / div, places), unit]


static func number(x: float, places: int) -> String:
	return String.num(x, places).pad_decimals(places)
