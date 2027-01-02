class_name Pocketing
extends Node
## Lepkie ręce: chowanie drobnych łupów (LootCatalog, pocket = true) do kieszeni.
##
## WŁASNA POSTAĆ: patrzysz na gotówkę / zegarek / telefon i trzymasz E - postać przez
## LootCatalog.POCKET_TIME "liczy" banknoty, rozgląda się i wpycha rzecz do kieszeni (kamera
## zza pleców, jak przy emotkach - można się rozglądać myszą, czy klient nie patrzy).
## Przerywa: puszczenie E, ruch, skok, kucnięcie, chwyt, przewrócenie, ktoś złapał rzecz,
## klient przyłapał (LootTracker -> pocket_done). Host liczy czas i zabiera rzecz z gry.
##
## U WSZYSTKICH: animacja "pocket" (CharacterModel, przez Player.rpc_pocket_anim), a pod
## koniec ręka zabiera rzecz ze stołu - jej model znika (wraca, jeśli chowanie przerwano).

## Kiedy (s od początku) ręka odchodzi od stołu z rzeczą.
const T_TAKE: float = 2.2
## Kamera zza prawego ramienia.
const CAM_YAW: float = PI * 0.3
const CAM_PITCH: float = -0.45
## Kamera krąży wokół głowy (nie pasa) - przy stole kula kamery nie zahacza o blat.
const CAM_PIVOT: float = 1.3
## Odejście od miejsca startu, które przerywa chowanie [m].
const MOVE_LIMIT: float = 0.6
## Jak blisko rzeczy trzeba stać (poziomo, od środka postaci), żeby ręka sięgnęła blatu [m].
const REACH: float = 1.7

var player: Player

# U wszystkich: animacja i rzecz w ręku.
var _anim_item: Grabbable = null
var _anim_t: float = -1.0
var _hidden: bool = false

# Tylko własna postać.
var _target: Grabbable = null
var _busy: bool = false       ## trwa chowanie (rzecz mogła zniknąć z gry: zniszczona, koniec zlecenia)
var _t: float = 0.0
var _start: Vector3
var _sent_finish: bool = false
var _cooldown: float = 0.0


func _ready() -> void:
	process_priority = 90


## Postęp chowania 0..1 (HUD), -1 = nic nie chowamy.
func progress() -> float:
	return clampf(_t / LootCatalog.POCKET_TIME, 0.0, 1.0) if _target != null else -1.0


func is_active() -> bool:
	return _target != null


## Rzecz, na którą patrzymy, da się schować (podpowiedź w HUD) - jeszcze bez odległości.
func can_start_on(item: Grabbable) -> bool:
	return LootTracker.can_pocket(item) and LootTracker.of(get_tree()) != null


## Stoimy dość blisko, żeby sięgnąć ręką (`slack` - zapas w trakcie chowania).
func in_reach(item: Grabbable, slack: float = 0.0) -> bool:
	var d: Vector3 = item.global_position - player.global_position
	return Vector2(d.x, d.z).length() <= REACH + slack


# --- Własna postać (co klatkę fizyki z Player) ---------------------------------------------------

func local_update(delta: float, steady: bool) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _busy and not is_instance_valid(_target):
		_end(true)      # inaczej kamera zostałaby za plecami
	var holding: bool = Keys.is_action_pressed("interact") and not Settings.input_blocked()
	if _target == null:
		if not holding or _cooldown > 0.0 or not steady or not Keys.is_action_just_pressed("interact"):
			return
		var looked: Grabbable = player.grabber.looked_at
		if not can_start_on(looked) or not in_reach(looked) or not has_room() or player.grabber.is_holding() \
				or player.emotes.is_playing():
			return
		_begin(looked)
		return
	var stop: bool = not holding or not steady or not LootTracker.can_pocket(_target) \
			or player.grabber.is_holding() or player.global_position.distance_to(_start) > MOVE_LIMIT \
			or not in_reach(_target, 0.5)
	if stop:
		var zone: Vector2 = LootCatalog.quick_zone(String(_target.name)) if is_instance_valid(_target) else Vector2.ZERO
		var at: float = _t / LootCatalog.POCKET_TIME
		if not holding and steady and LootTracker.can_pocket(_target) and at >= zone.x and at <= zone.y and not _sent_finish:
			_finish()       # zręczne palce: puszczone w zielonym polu
		else:
			cancel()
		return
	_t += delta
	if _t >= LootCatalog.POCKET_TIME and not _sent_finish:
		_finish()


func _finish() -> void:
	_sent_finish = true
	var tracker: LootTracker = LootTracker.of(get_tree())
	if tracker != null:
		tracker.request_pocket(String(_target.name), 2)
	_end(false)


## Zielone pole kółka dla HUD-a.
func zone() -> Vector2:
	return LootCatalog.quick_zone(String(_target.name)) if is_instance_valid(_target) else Vector2.ZERO


func has_room() -> bool:
	var tracker: LootTracker = LootTracker.of(get_tree())
	return tracker != null and tracker.count_of(player.get_multiplayer_authority()) < LootTracker.room_of(player.get_multiplayer_authority())


## Kumpel na celowniku, któremu można podać fant z kieszeni.
func mate() -> Player:
	var tracker: LootTracker = LootTracker.of(get_tree())
	if tracker == null or tracker.count_of(player.get_multiplayer_authority()) == 0:
		return null
	var from: Vector3 = player.camera.global_position
	var dir: Vector3 = -player.camera.global_basis.z
	for id: int in Net.players:
		var pl: Player = Net.get_player(id)
		if pl == null or pl == player or pl.vehicle != null:
			continue
		var to: Vector3 = pl.global_position + Vector3.UP * 1.0 - from
		var along: float = to.dot(dir)
		var off: Vector3 = to - dir * along
		if along > 0.0 and along < 2.4 and Vector2(off.x, off.z).length() < 0.45 and absf(off.y) < 0.9:
			return pl
	return null


func try_pass() -> bool:
	var pl: Player = mate()
	if pl == null:
		return false
	LootTracker.of(get_tree()).request_pass(pl.get_multiplayer_authority())
	return true


func _begin(item: Grabbable) -> void:
	var tracker: LootTracker = LootTracker.of(get_tree())
	if tracker == null:
		return
	if not tracker.pocket_done.is_connected(_on_done):
		tracker.pocket_done.connect(_on_done)
	_target = item
	_busy = true
	_t = 0.0
	_start = player.global_position
	_sent_finish = false
	tracker.request_pocket(String(item.name), 0)
	player.request_pocket_anim(item.get_path())
	player.emotes.begin_side_camera(CAM_YAW, CAM_PITCH, CAM_PIVOT)


## Przerwane (puszczony klawisz, ruch, klient przyłapał...).
func cancel() -> void:
	if _target == null:
		return
	var tracker: LootTracker = LootTracker.of(get_tree())
	if tracker != null and is_instance_valid(_target):
		tracker.request_pocket(String(_target.name), 1)
	_end(true)


func _end(cancelled: bool) -> void:
	_target = null
	_busy = false
	_t = 0.0
	_cooldown = 0.4
	player.request_pocket_anim(NodePath() if cancelled else NodePath("."))
	player.emotes.end_side_camera()


func _on_done(ok: bool, text: String) -> void:
	if Couch.split() and Couch.who != Couch.whose(self):
		return
	if not ok:
		cancel()
	get_tree().call_group("hud", "tell", text, "CartoonGreen" if ok else "CartoonRed")


# --- U wszystkich: animacja ------------------------------------------------------------------------

## Player.rpc_pocket_anim: ścieżka rzeczy = zaczyna, pusta = przerwane (rzecz wraca na stół),
## "." = skończone (rzecz zostaje schowana - i tak zaraz zniknie).
func apply_anim(item_path: NodePath) -> void:
	var model: CharacterModel = player.get_model()
	if item_path.is_empty() or item_path == NodePath("."):
		if item_path.is_empty():
			_show_item(true)
		elif _anim_item != null:
			# Schowane: host zaraz zabierze rzecz z gry. Gdyby jednak odmówił (np. przyłapany
			# w ostatniej chwili), rzecz wraca na stół.
			var ref: WeakRef = weakref(_anim_item)  # zwykle zaraz zniknie - nie trzymamy go w lambdzie
			get_tree().create_timer(1.2).timeout.connect(func() -> void:
				var item := ref.get_ref() as Grabbable
				if item != null and not item._destroyed:
					var visual := item.get_node_or_null("Model") as Node3D
					if visual != null:
						visual.visible = true)
		_anim_item = null
		_anim_t = -1.0
		_hidden = false
		if model != null and model.emote == "pocket":
			model.stop_emote()
		return
	_anim_item = get_node_or_null(item_path) as Grabbable
	_anim_t = 0.0
	_hidden = false
	if model != null and model.has_emote("pocket"):
		model.play_emote("pocket")


func _process(delta: float) -> void:
	if _anim_t < 0.0:
		return
	_anim_t += delta
	if not _hidden and _anim_t >= T_TAKE:
		_hidden = true
		_show_item(false)
	if _anim_t > LootCatalog.POCKET_TIME + 1.5:
		apply_anim(NodePath("."))  # zgubione zakończenie - sprzątamy


func _show_item(shown: bool) -> void:
	if _anim_item != null and is_instance_valid(_anim_item):
		var visual := _anim_item.get_node_or_null("Model") as Node3D
		if visual != null:
			visual.visible = shown


# --- Animacja (CharacterModel._emote_animations) ---------------------------------------------------

## Sięga na blat, "przelicza" banknoty i rozgląda się na boki, zgarnia, przyciska do brzucha
## i wpycha do kieszeni spodni, na koniec niewinnie gapi się w sufit.
static func build_animation(m: CharacterModel) -> Animation:
	var L: float = LootCatalog.POCKET_TIME
	var base: Dictionary = {
		"UpperArm.L": Vector3(0, 0, -6), "UpperArm.R": Vector3(0, 0, 6),
		"LowerArm.L": Vector3(12, 0, 0), "LowerArm.R": Vector3(12, 0, 0),
		"Hand.R": Vector3.ZERO, "Hand.L": Vector3.ZERO,
		"Head": Vector3.ZERO, "Neck": Vector3.ZERO, "Chest": Vector3.ZERO, "Spine": Vector3.ZERO,
	}
	var l_rest: Array = [Vector3(-0.32, -0.94, 0.05), Vector3(-0.2, -0.93, -0.3), Vector3.ZERO]
	var lean: Dictionary = {"Spine": Vector3(-14, 0, 0), "Chest": Vector3(-8, 0, 0), "Head": Vector3(-14, 0, 0)}
	var r_reach: Array = [Vector3(0.3, -0.62, -0.72), Vector3(0.08, -0.55, -0.83), Vector3(-10, 0, 0)]
	var r_count: Array = [Vector3(0.3, -0.6, -0.74), Vector3(0.02, -0.5, -0.86), Vector3(20, 0, 0)]
	var r_belly: Array = [Vector3(0.5, -0.82, -0.27), Vector3(-0.55, -0.2, -0.81), Vector3(10, 0, 0)]
	var r_pocket: Array = [Vector3(0.42, -0.9, 0.1), Vector3(0.18, -0.95, -0.25), Vector3(10, 0, 0)]
	var r_deep: Array = [Vector3(0.4, -0.92, 0.12), Vector3(0.1, -0.99, -0.08), Vector3(25, 0, 0)]

	var reach: Dictionary = EmoteSmoke._pose(lean, r_reach, l_rest)
	var count: Dictionary = EmoteSmoke._pose(lean, r_count, l_rest)
	var peek_l: Dictionary = EmoteSmoke._with(EmoteSmoke._pose(lean, r_reach, l_rest),
			{"Head": Vector3(-4, 38, 0), "Neck": Vector3(0, 12, 0)})
	var peek_r: Dictionary = EmoteSmoke._with(EmoteSmoke._pose(lean, r_count, l_rest),
			{"Head": Vector3(-4, -38, 0), "Neck": Vector3(0, -12, 0)})
	var belly: Dictionary = EmoteSmoke._pose({"Spine": Vector3(-4, 0, 0), "Head": Vector3(-6, 20, 0)}, r_belly, l_rest)
	var pocket: Dictionary = EmoteSmoke._pose({"Head": Vector3(-10, -15, 0)}, r_pocket, l_rest)
	var deep: Dictionary = EmoteSmoke._pose({"Head": Vector3(-12, -10, 0), "Spine": Vector3(-3, 0, 0)}, r_deep, l_rest)
	var innocent: Dictionary = {"Head": Vector3(14, 8, 0), "Chest": Vector3(3, 0, 0)}

	var keys: Array = [
		[0.0, {}],
		[0.45, reach],
		[0.75, count],
		[1.0, reach],
		[1.25, peek_l],
		[1.55, peek_l],
		[1.8, peek_r],
		[2.05, count],
		[T_TAKE, reach],
		[2.4, belly],
		[2.55, pocket],
		[2.7, deep],
		[2.82, pocket],
		[L, innocent],
	]
	var rots: Dictionary = {}
	for bone: String in base:
		var track: Array = []
		for k: Array in keys:
			track.append([k[0], (k[1] as Dictionary).get(bone, base[bone])])
		rots[bone] = track
	var hips: Array = [[0.0, Vector3.ZERO], [0.45, Vector3(0, -0.03, 0.02)], [T_TAKE, Vector3(0, -0.03, 0.02)],
			[2.55, Vector3.ZERO], [L, Vector3.ZERO]]
	return m._make(L, rots, hips, false)
