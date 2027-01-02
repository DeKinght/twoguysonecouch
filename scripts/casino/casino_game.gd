class_name CasinoGame
extends MiniGame
## Wspólna podstawa gier kasyna (scripts/casino/games): kursor, stawki, przyciski na HUD-zie, losowanie u hosta i płacenie z puli (CasinoBank).
##
## Sterowanie wszędzie takie samo: mysz rusza kursorem, LPM klika w rzecz albo przycisk, 1-3 to stawka, 4 to WSZYSTKO, 5 to mebel klienta, spacja = główny przycisk.
## Rzeczy do klikania podaje targets(), przyciski buttons(). Kliknięcie idzie do click(id) u grającego, a stamtąd ask() do hosta.
##
##   ask(co, dane)  - prośba grającego; host sprawdza ją w server_ask i sam losuje wynik
##   push(co, dane) - host ogłasza wszystkim; on_push odgrywa to na stole. Kibice widzą to samo co grający.
##   later(s, co)   - za tyle sekund (animacja, wypłata). Dopóki coś czeka, gra działa, nawet jak wszyscy odejdą od stołu.

## Gość kasyna (numer ujemny) skończył rundę: ile postawił i ile wygrał. To jego pieniądze, pula ekipy o nich nie wie.
signal npc_done(who: int, amount: int, won: int)

const CASINO_SOUNDS: String = "res://assets/audio/kasyno/%s.ogg"
const CASINO_MODELS: String = "res://assets/models/kasyno/%s.glb"
const CASINO_ART: String = "res://assets/textures/kasyno/%s.png"
const CHIP_COLORS: Array[String] = ["zeton_a", "zeton_b", "zeton_c"]
const CHIP_H: float = 0.0105

var id: String = ""                    ## klucz w CasinoCatalog.GAMES
var level: int:   ## wybrany poziom stawki (tylko u mnie)
	set(v): own_set(&"level", v)
	get: return own_get(&"level", 1)
var cursor: Vector2:   ## kursor na ekranie [px HUD-u]
	set(v): own_set(&"cursor", v)
	get: return own_get(&"cursor", Vector2.ZERO)
var hover: Variant:   ## nad czym stoi kursor: id z targets() albo buttons()
	set(v): own_set(&"hover", v)
	get: return own_get(&"hover", null)
var hud: CasinoHud:
	set(v): own_set(&"hud", v)
	get: return own_get(&"hud", null)
var glow: CasinoGlow                   ## żarówki, lampa nad stołem, ramki na polach
var rng := RandomNumberGenerator.new() ## tylko host

var asking: Array = []                 ## host: prośba, którą gra właśnie rozpatruje [co, dane]
var _queue: Array = []                 ## [za ile sekund, co]


func _init(p_id: String) -> void:
	id = p_id
	super(int(CasinoCatalog.GAMES[id]["seats"]))
	rng.randomize()
	glow = CasinoGlow.new(self)
	add_child(glow)


# --- Do nadpisania ------------------------------------------------------------------------------------------------

## Rzeczy, w które można kliknąć: [[id, miejsce w układzie gry, promień na ekranie px]].
func targets() -> Array:
	return []


## Przyciski: [{id, text, color?, key?, off?}]; pierwszy włączony z key "Spacja" robi to samo co spacja.
func buttons() -> Array:
	return []


func click(_what: Variant) -> void:
	pass


## Prawy przycisk myszy.
func undo() -> void:
	pass


## Puszczony lewy przycisk myszy.
func release() -> void:
	pass


## Czy można teraz zmieniać stawkę (pokazuje żetony na HUD-zie).
func can_stake() -> bool:
	return true


## Host: prośba gracza z miejsca `seat`.
func server_ask(_seat: int, _what: StringName, _args: Array) -> void:
	pass


## U wszystkich: host coś ogłosił.
func on_push(_what: StringName, _args: Array) -> void:
	pass


## Host: gość kasyna `who` (< 0) stawia `amount` zł z własnej kieszeni. false = teraz się nie da.
func server_npc(_who: int, _amount: int) -> bool:
	return false


## Host: ten gracz odszedł od gry (albo wyszedł z serwera).
func server_gone(_peer: int, _seat: int) -> void:
	pass


## Wiersze karty na HUD-zie: [[co, ile, wyróżniony?]].
func rows() -> Array:
	return []


## Dopisek pod kursorem.
func hover_text(_what: Variant) -> String:
	return ""


## Gdzie świeci ramka, gdy kursor stoi na `what`: {at: Transform3D (przód +Z), size: Vector2, round: bool}; pusty = nigdzie.
func field(_what: Variant) -> Dictionary:
	return {}


## Jasność lampy nad grą (0 = bez lampy).
func lamp() -> float:
	return 1.0


## Dwa materiały modeli, które świecą na zmianę.
func bulbs() -> Array[String]:
	return ["neon_zolty", "swiatlo"]


## Dodatkowe rysowanie na HUD-zie.
func paint(_h: CasinoHud) -> void:
	pass


# --- Wspólne ------------------------------------------------------------------------------------------------------

func info() -> Dictionary:
	return CasinoCatalog.GAMES[id]


func bank() -> CasinoBank:
	return CasinoBank.of(get_tree())


func seat_text(_seat: int) -> String:
	if count() >= seats.size():
		return "Taken: %s" % who(0) if seats.size() == 1 else "%s: no room left" % info()["name"]
	return "Play: %s" % info()["name"]


func hint() -> String:
	return "[mouse]: cursor   [LMB]: choose   [1]-[4]: bet   [E]: walk away"


func make_hud() -> Control:
	hud = CasinoHud.new(self)
	return hud


func joined(seat: int, _p: Player) -> void:
	if seat == me and _p.is_local:
		cursor = _p.get_viewport().get_visible_rect().size * Vector2(0.5, 0.55)
		hover = null
		glow.enter()


func _free_player(p: Player) -> void:
	super(p)
	if _own.all(func(mine_: Dictionary) -> bool: return int(mine_.get(&"me", -1)) < 0):
		glow.exit()


func ask(what: StringName, args: Array = []) -> void:
	if multiplayer.is_server():
		serve(me, what, args)
	else:
		_rpc_ask.rpc_id(1, what, args)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask(what: StringName, args: Array) -> void:
	var seat: int = sender_seat()
	if multiplayer.is_server() and seat >= 0:
		serve(seat, what, args)


## Host: prośba gracza do gry. Duża stawka może poczekać na kumpla (CasinoEvening.server_hold) i wtedy ta sama prośba przychodzi drugi raz.
func serve(seat: int, what: StringName, args: Array) -> void:
	asking = [what, args]
	server_ask(seat, what, args)
	asking = []


func push(what: StringName, args: Array = []) -> void:
	tell(&"_rpc_push", [what, args])


@rpc("authority", "call_local", "reliable")
func _rpc_push(what: StringName, args: Array) -> void:
	on_push(what, args)
	set_process(true)


func _server_leave(peer: int, seat: int = -1) -> void:
	if seat < 0:
		seat = seat_of(peer)
	super(peer, seat)
	server_gone(peer, seat)


func later(sec: float, what: Callable) -> void:
	_queue.append([sec, what])
	set_process(true)


## Czy coś się jeszcze dzieje, choć nikt już nie gra.
func running() -> bool:
	return not _queue.is_empty()


func _process(delta: float) -> void:
	super(delta)
	if not playing() and running():
		frame(delta)
	for q: Array in _queue.duplicate():
		q[0] -= delta
		if q[0] <= 0.0:
			_queue.erase(q)
			(q[1] as Callable).call()
	if running():
		set_process(true)


## Stawka gracza z puli (host); 0 = nie ma z czego.
func server_stake(seat: int, p_level: int) -> int:
	var ev: CasinoEvening = CasinoEvening.of(get_tree())
	p_level = clampi(p_level, 0, CasinoCatalog.ITEM)
	if ev != null and ev.server_hold(self, seat, p_level):
		return 0
	var amount: int = bank().server_take(seats[seat], p_level, id)
	if amount > 0 and ev != null:
		ev.server_took()
	return amount


## Ile dostanę ze stawki `amount` przy mnożniku, razem z premią gry wieczoru.
func worth(amount: int, mult: float) -> int:
	return roundi(amount * mult * bank().bonus(id, mult))


# --- Sterowanie ---------------------------------------------------------------------------------------------------

func mouse(relative: Vector2, sens: float) -> void:
	cursor = (cursor + relative * sens * 440.0).clamp(Vector2.ZERO, Net.me().get_viewport().get_visible_rect().size)


func pad_cursor() -> bool:
	return true


## Lewo i prawo na krzyżaku: stawka niżej, wyżej.
func pad_key(button: String) -> String:
	match button:
		Pad.CROSS, "R2":
			return "LMB"
		Pad.TRIANGLE:
			return "Space"
		Pad.CIRCLE:
			return "RMB"
		Pad.LEFT:
			return str(level) if level > 0 else ""
		Pad.RIGHT:
			return str(level + 2) if level < 4 else ""
	return super(button)


func tick(_delta: float) -> void:
	hover = _under_cursor()


func _under_cursor() -> Variant:
	if hud != null and is_instance_valid(hud):
		var b: Variant = hud.button_at(cursor)
		if b != null:
			return b
	var c: Camera3D = Couch.eye(global_position)
	var best: Variant = null
	var near: float = INF
	for t: Array in targets():
		var at: Vector3 = to_global(t[1])
		if c.is_position_behind(at):
			continue
		var d: float = c.unproject_position(at).distance_to(cursor) / float(t[2])
		if d < 1.0 and d < near:
			near = d
			best = t[0]
	return best


func key(event: InputEvent) -> bool:
	var b := event as InputEventMouseButton
	if b != null:
		match b.button_index:
			MOUSE_BUTTON_LEFT:
				if b.pressed:
					_clicked(_under_cursor())
				else:
					release()
				return true
			MOUSE_BUTTON_RIGHT:
				if b.pressed:
					undo()
				return true
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if b.pressed:
					_level(clampi(level + (1 if b.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 0, 2))
				return true
		return false
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return false
	if k.physical_keycode == KEY_SPACE:
		for q: Dictionary in buttons():
			if q.get("key", "") == "Space" and not q.get("off", false):
				_clicked(q["id"])
				break
		return true
	if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_5:
		_level(k.physical_keycode - KEY_1)
		return true
	return false


func _clicked(what: Variant) -> void:
	if what == null:
		return
	if what is String and (what as String).begins_with("stake"):
		_level(int((what as String).right(1)))
		return
	click(what)


func _level(to: int) -> void:
	if not can_stake():
		return
	if to == CasinoCatalog.ALL_IN and bank().all_in_used:
		say("You already went ALL IN today. Once is enough.", "CartoonRed")
		return
	if to == CasinoCatalog.ITEM and bank().blocker(to) != "":
		say(bank().blocker(to), "CartoonRed")
		return
	if to != level:
		level = to
		play("zeton", Vector3(0, 1, 0), -10.0, 0.9 + 0.12 * to)


## Czy stać mnie na wybraną stawkę; jak nie, mówi dlaczego.
func can_pay() -> bool:
	var why: String = bank().blocker(level)
	if why != "":
		say(why, "CartoonRed")
	return why == ""


## Leżące pole o środku `mid` i wymiarach `size` (x, z).
static func flat(mid: Vector3, size: Vector2, round_: bool = false) -> Dictionary:
	return {"at": Transform3D(Basis(Vector3.RIGHT, -PI / 2), mid + Vector3.UP * 0.0025), "size": size, "round": round_}


# --- Klocki -------------------------------------------------------------------------------------------------------

func play(sound_id: String, at: Vector3, db: float = 0.0, pitch: float = 1.0) -> void:
	GearFx.sound(get_tree(), CASINO_SOUNDS % sound_id, to_global(at), db, pitch, 22.0)


func thing(model_id: String, parent: Node = self) -> Node3D:
	var n: Node3D = (load(CASINO_MODELS % model_id) as PackedScene).instantiate()
	parent.add_child(n)
	return n


## Płaski obrazek z assets/textures/kasyno, przodem w stronę +Z.
func art(art_id: String, size: Vector2, at: Transform3D, glow: float = 0.0, cut: bool = false, parent: Node = self) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	q.material = paper(art_id, glow, cut)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.transform = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func paper(art_id: String, glow: float = 0.0, cut: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(CASINO_ART % art_id)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.8
	if cut:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	if glow > 0.0:
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = glow
	return m


## Stosik żetonów w kolorze miejsca; im wyższa stawka, tym wyższy.
func chips(seat: int, amount: int, at: Vector3, parent: Node = self) -> Node3D:
	var stack := Node3D.new()
	parent.add_child(stack)
	stack.position = at
	var n: int = 1
	for k in 3:
		n += 2 * int(amount > bank().stake(k))
	for i in clampi(n, 1, 8):
		var c: Node3D = thing(CHIP_COLORS[posmod(seat, 3)], stack)
		c.position = Vector3(randf_range(-1, 1) * 0.0018, i * CHIP_H, randf_range(-1, 1) * 0.0018)
		c.rotation.y = randf() * TAU
	return stack


## Bryła do kolizji gracza (pudełko: środek, wymiary).
func solid(boxes: Array) -> void:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	for b: Array in boxes:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = b[1]
		cs.shape = shape
		cs.position = b[0]
		body.add_child(cs)
	add_child(body)


## Wygrana: napis na HUD-zie grającego, a duża ma konfetti i brawa na sali.
func celebrate(peer: int, amount: int, won: int, at: Vector3) -> void:
	var big: bool = amount > 0 and won >= amount * 5
	if Net.mine(peer):
		Couch.as_peer(peer, func() -> void:
			if hud == null or not is_instance_valid(hud):
				return
			if won > amount:
				hud.pop("+$%s" % CasinoCatalog.money(won), UITheme.HUD_GREEN if not big else UITheme.HUD_YELLOW)
			elif won > 0:
				hud.pop("$%s" % CasinoCatalog.money(won), Color("d8d2e2")))
	if won > amount:
		glow.win(at, big)
		play("wygrana_duza" if big else "wygrana", at, -4.0)
		if big:
			GearFx.confetti(get_tree(), to_global(at), Vector3.UP)
