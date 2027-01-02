class_name HeistSession
extends Node
## Trwające włamanie ("World/Job"): noc, hałas, domownicy, zamki, sejf, policja i rozliczenie. Zastępuje JobSession, więc nic
## ze zwykłych zleceń (czas, kontury, klient) tu nie działa. Buduje go hq_level.gd, kończy JobComputer.
##
##   HAŁAS: każdy dźwięk (upuszczony mebel, bieg, łom, dzwon...) trafia do HeistSession.noise(). Słyszą go domownicy (HomeOwner) -
##   tym gorzej, im dalej stoją i im więcej ścian po drodze. Pasek w HUD-ie to czujność tego, kto słyszy najlepiej.
##   GŁOS: rozmowa graczy (Voice) to też hałas. Szept jest bezpieczny, zwykłe gadanie przy łóżku powoli budzi, krzyk budzi od razu.
##   PRZYKRYWKA: ekipa w kaskach wygląda jak tragarze. Zaskoczony domownik najpierw pyta - dobra wymówka odsyła go do łóżka.
##   POLICJA: po telefonie (HomeOwner) albo alarmie jedzie HeistPolice.
##   ŚWIT: od wejścia do środka leci czas. O świcie dzwoni budzik, domownicy wstają na dobre, a jeśli dalej stoicie pod domem,
##   dzwonią też sąsiedzi. Pod koniec nocy sen robi się lżejszy.
##   ULICA: przechodnie widzą, co wynosicie (HeistStreet).
##   ŁUP: liczy się wszystko, co na koniec stoi w Siedzibie, leży w busie albo w kieszeniach.

signal changed

const NOISE_NAMES_GAP: float = 0.25
const RUN_SPEED: float = 4.9          ## szybciej [m/s] = tupanie
const PLAYER_TICK: float = 0.25
const NEAR: float = 26.0              ## dalej od domu nikt nic nie słyszy
const TALK: float = 0.025             ## hałas zwykłej rozmowy (co pół sekundy mówienia): tyle, co skrzypnięcie
const TALK_GROWS: float = 11.0        ## [dB] o tyle głośniej = 10 razy większy hałas
const TALK_MAX: float = 0.35          ## krzyk na całe gardło: jak upuszczone krzesło
const MEGAPHONE: float = 0.7           ## każde pół sekundy mówienia przez megafon
const WHISPER: float = -6.0           ## [dB] ciszej od zwykłej rozmowy = szept, tego nikt nie słyszy
const YELL: float = 7.0               ## [dB] od tego na pasku jest "wasze krzyki"
const VOICE_GAP: float = 0.35         ## częściej od jednego gracza nie przyjmujemy [s]
const BAIL: int = 600                 ## kaucja za każdego skutego
const CREW_TIME: Array[float] = [1.25, 1.25, 1.0, 0.9]   ## ile dłużej trwa noc dla 1, 2 i 3 osób
const DAWN_FADE: float = 75.0         ## tyle przed świtem zaczyna się przejaśniać [s]
const NEIGHBOURS_AFTER: float = 40.0  ## tyle po świcie wstają sąsiedzi [s]
const NEIGHBOURS_SEE: float = 45.0

static var live: HeistSession

var job: Dictionary = {}
var house: JobHouse
var target: Dictionary = {}
var nav: HouseNav
var owners: Array[HomeOwner] = []
var spots: Array[HeistSpot] = []
var police: HeistPolice
var work: HeistWork:                     ## robota tego gracza, którego kod się wykonuje (na podzielonym ekranie są dwie)
	get:
		return _works[mini(Couch.slot(), _works.size() - 1)] if not _works.is_empty() else null
var _works: Array[HeistWork] = []
var street: HeistStreet

## Stan u wszystkich (rozsyła host).
var alert: float = 0.0                 ## czujność najlepiej słyszącego 0..1
var last_noise: String = ""
var noise_flash: float = 0.0
var has_key: bool = false
var unlocked: Dictionary = {}          ## nazwa drzwi -> true
var cuffed: Dictionary = {}            ## peer -> true
var prints: bool = false               ## ktoś macał rzeczy bez rękawiczek
var face_seen: bool = false            ## domownik widział was bez kominiarki
var phone_cut: bool = false
var haul_value: int = 0
var haul_count: int = 0
var prize_in: bool = false
var time: float = 0.0
var night: float = 0.0                 ## ile trwa ta noc [s]; 0 = jeszcze nikt nie wszedł
var left: float = 0.0                  ## ile zostało do świtu
var morning: float = -1.0              ## sekundy po świcie; -1 = jeszcze noc
## Host: co się działo (nagłówek w gazecie): nazwa -> liczba.
var events: Dictionary = {}

var _tick: float = 0.0
const CLOCK_EVERY: float = 4.0

var _count_t: float = 0.0
var _name_t: float = 0.0
var _pos: Dictionary = {}
var _was_down: Dictionary = {}
var _voices: Dictionary = {}           ## peer -> kiedy ostatnio było go słychać
var _entered: bool = false
var _clock_fix: float = 0.0
var _clock_t: float = 0.0
var _furn_t: float = 0.0
var _box := AABB()


func setup(job_data: Dictionary, pickup: JobHouse) -> void:
	job = job_data
	house = pickup
	target = HeistCatalog.target(job)


func _enter_tree() -> void:
	add_to_group("job")
	live = self


func _exit_tree() -> void:
	if live == self:
		live = null
	if nav != null:
		nav.free_rids()
	for peer: int in cuffed:
		var pl := Net.get_player(peer)
		if pl != null:
			pl.set_cuffed(false)


func _ready() -> void:
	_lock_doors()
	_build_spots()
	for i in (2 if Couch.split() else 1):
		var one := HeistWork.new()
		one.name = "Work" if i == 0 else "Work2"
		one.session = self
		one.seat = i + 1
		_works.append(one)
		add_child(one)
	police = HeistPolice.new()
	police.name = "Cops"
	police.session = self
	add_child(police)
	street = HeistStreet.new()
	street.name = "Street"
	street.session = self
	add_child(street)
	for i in (target["owners"] as Array).size():
		var o := HomeOwner.new()
		o.name = "Owner%d" % i
		o.session = self
		o.index = i
		o.info = (target["owners"][i] as Dictionary).duplicate()
		if int(o.info["variant"]) in Pedestrian.GRANNIES:
			o.info["variant"] = Pedestrian.granny(hash(job.get("id", "")))
		owners.append(o)
		add_child(o)
	Night.house_lights_off(house)
	Night.porch_light(house, target)
	_snap_spots()
	if multiplayer.is_server():
		Net.world_built.connect(_catch_up)
		_host_init()


## Skrzynka i panel wiszą na najbliższej ścianie za plecami (w katalogu są tylko z grubsza).
func _snap_spots() -> void:
	for i in 2:
		await get_tree().physics_frame
	for s: HeistSpot in spots:
		if not s.kind in ["telefon", "alarm"] or not is_instance_valid(s) or not s.is_inside_tree():
			continue
		var back: Vector3 = -s.global_basis.z
		var q := PhysicsRayQueryParameters3D.create(s.global_position, s.global_position + back * 2.0, 1)
		var hit: Dictionary = s.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			s.global_position = hit["position"] + (hit["normal"] as Vector3) * 0.004


## Siatka do chodzenia (z kawałkiem ulicy - dla policji), potem domownicy kładą się spać.
func _host_init() -> void:
	for i in 3:
		await get_tree().physics_frame
	while is_inside_tree() and (PedestrianManager.instance == null or not PedestrianManager.instance._graph_ready):
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	nav = HouseNav.new()
	nav.build(house, true)
	for i in 120:
		if nav.synced():
			break
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	nav.refresh_furniture()
	for o: HomeOwner in owners:
		o.host_start()


# --- Drzwi i miejsca -------------------------------------------------------------------------------

func _lock_doors() -> void:
	for door_name: String in target["doors"]:
		var door := house.find_child(door_name, true, false) as Door
		if door != null:
			door.lock = HeistLock.new()
			door.lock.name = "Lock"
			door.lock.session = self
			door.lock.door = door
			door.lock.padlock = door_name == String(target.get("padlock", ""))
			door.add_child(door.lock)


func _build_spots() -> void:
	var keys: Array = target["keys"]
	for i in keys.size():
		_spot(String(keys[i][0]), Vector3(keys[i][1], keys[i][2], keys[i][3]), 180.0 if float(keys[i][3]) < 0.0 else 0.0, i == int(job["key"]))
	if not (target["phone"] as Array).is_empty():
		var p: Array = target["phone"]
		_spot("telefon", Vector3(p[0], p[1], p[2]), p[3])
	if not (target.get("alarm", []) as Array).is_empty():
		var a: Array = target["alarm"]
		_spot("alarm", Vector3(a[0], a[1], a[2]), a[3])


func _spot(kind: String, at: Vector3, yaw: float, lucky: bool = false) -> void:
	var s := HeistSpot.new()
	s.name = "Spot%d" % spots.size()
	s.session = self
	s.kind = kind
	s.lucky = lucky
	spots.append(s)
	house.add_child(s)
	s.position = at
	s.rotation.y = deg_to_rad(yaw)


func spot_of(kind: String) -> HeistSpot:
	for s: HeistSpot in spots:
		if s.kind == kind:
			return s
	return null


func safe() -> HeistSafe:
	return house.get_node_or_null("Sejf") as HeistSafe


## Punkt w środku domu (bez ogródka).
func inside(p: Vector3) -> bool:
	if _box.size == Vector3.ZERO:
		_box = house.room_bounds().grow(0.15)
	return _box.has_point(house.to_local(p) + Vector3.UP * 0.6)


@rpc("authority", "call_local", "reliable")
func _rpc_face() -> void:
	face_seen = true      # ktoś widział twarze


# --- Hałas -----------------------------------------------------------------------------------------

## Wołane skądkolwiek (tylko host coś z tym robi). loud: 0.05 skrzypnięcie, 0.3 upuszczone krzesło, 1.0 dzwon nad uchem.
static func noise(at: Vector3, loud: float, why: String) -> void:
	if live != null and live.is_inside_tree() and live.multiplayer.is_server():
		live._hear(at, loud, why)


func _hear(at: Vector3, loud: float, why: String) -> void:
	if at.distance_to(house.global_position) > NEAR or loud <= 0.0:
		return
	var heard: float = 0.0
	for o: HomeOwner in owners:
		heard = maxf(heard, o.hear(at, loud, why))
	if heard > 0.02 and (_name_t <= 0.0 or heard > 0.15):
		_name_t = NOISE_NAMES_GAP
		_send("_rpc_noise", [why, heard])


@rpc("authority", "call_local", "unreliable")
func _rpc_noise(why: String, heard: float) -> void:
	last_noise = why
	noise_flash = maxf(noise_flash, clampf(heard * 3.0, 0.25, 1.0))


## Głos gracza (Voice), tylko host. db = o ile głośniej, niż ten gracz zwykle mówi. W zamkniętym busie można gadać do woli.
static func voice(peer: int, db: float) -> void:
	if live == null or not live.is_inside_tree() or not live.multiplayer.is_server():
		return
	var pl := Net.get_player(peer)
	if pl == null or not is_finite(db) or live.time - float(live._voices.get(peer, -VOICE_GAP)) < VOICE_GAP:
		return
	live._voices[peer] = live.time
	if Voice.megaphone(pl):          # przez megafon nawet szept niesie się po całym domu
		live._hear(VoiceSpeaker.mouth(pl), MEGAPHONE, "megafon")
	elif not VoiceSpeaker.behind_glass(pl):
		live._hear(VoiceSpeaker.mouth(pl), voice_noise(db), "your yelling" if db >= YELL else "your talking")


static func voice_noise(db: float) -> float:
	return 0.0 if db <= WHISPER else minf(TALK * pow(10.0, db / TALK_GROWS), TALK_MAX)


## Host: tupanie, skoki i gleby graczy.
func _listen_to_players() -> void:
	for peer: int in Net.players:
		var pl := Net.get_player(peer)
		if pl == null or pl.vehicle != null:
			_pos.erase(peer)
			continue
		var p: Vector3 = pl.global_position
		var before: Vector3 = _pos.get(peer, p)
		_pos[peer] = p
		var v: Vector3 = (p - before) / PLAYER_TICK
		var speed: float = Vector2(v.x, v.z).length()
		var inside: bool = inside(p)
		var down: bool = pl.is_down()
		if down and not _was_down.get(peer, false):
			_hear(p, 0.30, "somebody falling over")
		elif speed > RUN_SPEED and speed < 12.0 and inside:
			_hear(p, 0.055, "tupanie")
		elif v.y < -5.5:
			_hear(p, 0.12, "skok")
		_was_down[peer] = down
		if inside and not _entered:
			_entered = true
			_send("_rpc_entered", [HeistCatalog.night_time(job) * CREW_TIME[clampi(Net.players.size(), 0, 3)]])


@rpc("authority", "call_local", "reliable")
func _rpc_entered(seconds: float) -> void:
	_entered = true
	night = seconds
	left = seconds
	get_tree().call_group("hud", "tell", "You're in. Crouch, don't run, and don't drop anything.%s %s until dawn." % [" Whisper!" if Voice.is_live() else "", clock(seconds)], "CartoonYellow")


static func clock(seconds: float) -> String:
	var s: int = ceili(maxf(seconds, 0.0))
	return "%d:%02d" % [s / 60, s % 60]


# --- Świt -------------------------------------------------------------------------------------------

## Jak późno: 0 przez większość nocy, 1 o świcie (sen domowników robi się lżejszy).
func late() -> float:
	return clampf(1.0 - left / (night * 0.35), 0.0, 1.0) if night > 0.0 else 0.0


func _tick_night(delta: float) -> void:
	if night <= 0.0:
		return
	if morning >= 0.0:
		var before: float = morning
		morning += delta
		if multiplayer.is_server() and floori(before) != floori(morning) and morning >= NEIGHBOURS_AFTER and not police.called and _at_house():
			alert_all("The neighbors are up, and they can see what you're carrying out. Somebody's already calling!", "CartoonRed")
			police.server_call()
		return
	var was: float = left
	left = maxf(0.0, left - delta + _clock_fix)
	_clock_fix = 0.0
	for mark: float in [120.0, 30.0]:
		if was > mark and left <= mark:
			get_tree().call_group("hud", "tell", "%s until dawn! Then the whole house wakes up." % clock(mark), "CartoonYellow" if mark > 60.0 else "CartoonRed")
	if left < DAWN_FADE and (floori(was) != floori(left) or left <= 0.0):
		Night.dawn(1.0 - left / DAWN_FADE)
	if left <= 0.0 and multiplayer.is_server():
		_send("_rpc_morning", [])
		note("dawn")
		for o: HomeOwner in owners:
			o.server_morning()


@rpc("authority", "call_local", "reliable")
func _rpc_morning() -> void:
	left = 0.0
	morning = 0.0
	Night.dawn(1.0)
	GearFx.sound(get_tree(), "res://assets/audio/items/budzik.wav", house.global_position + Vector3.UP, 6.0)
	get_tree().call_group("hud", "tell", "DAWN! The alarm clock's ringing, the house is waking up. Get to the van and go!", "CartoonRed")


## Ktoś z ekipy albo bus z łupem dalej stoi pod domem.
func _at_house() -> bool:
	for peer: int in Net.players:
		var pl := Net.get_player(peer)
		if pl != null and pl.global_position.distance_to(house.global_position) < NEIGHBOURS_SEE:
			return true
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		if node is Van and (node as Van).is_company_van() and (node as Van).global_position.distance_to(house.global_position) < NEIGHBOURS_SEE:
			return true
	return false


# --- Co klatkę --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	time += delta
	_tick_night(delta)
	noise_flash = maxf(0.0, noise_flash - delta * 0.8)
	_name_t -= delta
	_count_t -= delta
	if _count_t <= 0.0:
		_count_t = 0.5
		_count_haul()
	if not multiplayer.is_server():
		return
	_clock_t -= delta
	if _clock_t <= 0.0 and night > 0.0 and morning < 0.0:
		_clock_t = CLOCK_EVERY
		WorldGenerator.tell_crew(self, &"_rpc_clock", [night, left, _entered], false)
	_furn_t -= delta
	if _furn_t <= 0.0 and nav != null:
		_furn_t = 2.0
		nav.refresh_furniture()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = PLAYER_TICK
	_listen_to_players()
	_watch_falls()
	_watch_hands()
	var top: float = 0.0
	for o: HomeOwner in owners:
		top = maxf(top, o.shown_alert())
	if absf(top - alert) > 0.004:
		alert = top
		if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			_rpc_alert.rpc(top)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_alert(a: float) -> void:
	alert = a


## Skuty i leżący: kieszenie wysypuje LootTracker, tu tylko pilnujemy, żeby wszyscy skuci = wpadka.
func _watch_falls() -> void:
	if cuffed.is_empty():
		return
	for peer: int in Net.players:
		if not cuffed.has(peer):
			return
	bust()


## Rzeczy (meble, sprzęt, drobiazgi), które na koniec będą wasze.
func haul() -> Array[Grabbable]:
	var out: Array[Grabbable] = []
	if house == null or not is_instance_valid(house):
		return out
	for entry: Variant in house.items:
		if not is_instance_valid(entry) or (entry as Grabbable)._destroyed:
			continue
		var it := entry as Grabbable
		if it.pocket_of != 0 or _is_ours(it.global_position):
			out.append(it)
	return out


func _is_ours(p: Vector3) -> bool:
	if WorldGenerator.HQ_RECT.grow(1.0).has_point(Vector2(p.x, p.z)):
		return true
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		if node is Van and (node as Van).is_in_cargo(p):
			return true
	return false


static func price_of(it: Grabbable) -> int:
	if it.loot != "":
		return LootCatalog.fence_price(it.loot, roundi(it.value))
	return HeistCatalog.sale_price(String(it.get_meta("kind", "")), roundi(it.value))


func _count_haul() -> void:
	haul_value = 0
	haul_count = 0
	prize_in = false
	for it: Grabbable in haul():
		haul_value += price_of(it)
		haul_count += 1
		if String(it.name) == String((job["prize"] as Dictionary).get("node", "")):
			prize_in = true
			haul_value += int(job["prize"]["pay"])
	if multiplayer.is_server() and not events.has("kidnapped"):
		for o: HomeOwner in owners:
			if o.sleeping() and o.bed != null and is_instance_valid(o.bed) and _is_ours(o.bed.global_position):
				note("kidnapped")
				alert_all("%s is still asleep. In your van." % o.info["name"], "CartoonGreen")
	changed.emit()


## Rzeczy w busie (PoliceWatch patrzy, czy coś wieziecie).
func live_items() -> Array[Grabbable]:
	return haul()


func fine_base() -> int:
	return maxi(haul_value * 2, 2000)


func note(event: String, amount: int = 1) -> void:
	events[event] = int(events.get(event, 0)) + amount


func alert_all(text: String, style: String = "CartoonYellow") -> void:
	_send("_rpc_alert_text", [text, style])


@rpc("authority", "call_local", "reliable")
func _rpc_alert_text(text: String, style: String) -> void:
	get_tree().call_group("hud", "tell", text, style)


func _send(method: String, args: Array) -> void:
	send_all(self, method, args)


## Host: metoda RPC węzła `node` u wszystkich (i u siebie).
func send_all(node: Node, method: String, args: Array) -> void:
	WorldGenerator.tell_crew(node, method, args)


## Host: gość dopiero teraz ma u siebie miasto - dostaje godzinę i to, co robią domownicy.
func _catch_up(peer: int) -> void:
	_rpc_clock.rpc_id(peer, night, left, _entered)
	for o: HomeOwner in owners:
		o.catch_up(peer)


## Godzina od hosta (co kilka sekund): zegar na wolniejszym komputerze zostawałby w tyle.
@rpc("authority", "call_remote", "reliable")
func _rpc_clock(seconds: float, now: float, entered: bool) -> void:
	night = seconds
	_entered = entered
	if morning < 0.0 and absf(now - left) > 0.4:
		_clock_fix = now - left   # poprawia _tick_night, żeby nie przeskoczyć ostrzeżeń przed świtem


# --- Prośby graczy (HeistWork) -> host -----------------------------------------------------------------

func request(what: String, node_path: NodePath, args: Array = []) -> void:
	if multiplayer.is_server():
		_serve(multiplayer.get_unique_id(), what, node_path, args)
	else:
		_rpc_request.rpc_id(1, what, node_path, args)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request(what: String, node_path: NodePath, args: Array) -> void:
	if multiplayer.is_server():
		_serve(multiplayer.get_remote_sender_id(), what, node_path, args)


func _serve(peer: int, what: String, node_path: NodePath, args: Array) -> void:
	var who := Net.get_player(peer)
	if who == null or cuffed.has(peer):
		return
	var node: Node = get_node_or_null(node_path)
	if node is Node3D and who.global_position.distance_to((node as Node3D).global_position) > 5.0:
		return
	_touch(who)
	match what:
		"unlock":       # [czym]
			if node is HeistLock:
				(node as HeistLock).server_open(String(args[0]))
		"fumble":       # wytrych się omsknął
			_hear(who.global_position + Vector3.UP, 0.07, "scraping lockpick")
		"spot":
			if node is HeistSpot:
				(node as HeistSpot).server_use(who, String(args[0]))
		"safe":
			if node is HeistSafe:
				(node as HeistSafe).server_use(who, String(args[0]))
		"free":
			server_free(int(args[0]))


## Klucz znaleziony: otwiera wszystkie drzwi na dwór.
func server_got_key(who: Player) -> void:
	_send("_rpc_key", [])
	alert_all("%s has a key! It opens every door, quietly." % Net.get_player_name(who.get_multiplayer_authority()), "CartoonGreen")


@rpc("authority", "call_local", "reliable")
func _rpc_key() -> void:
	has_key = true


func server_phone_cut() -> void:
	_send("_rpc_phone_cut", [])


@rpc("authority", "call_local", "reliable")
func _rpc_phone_cut() -> void:
	phone_cut = true


# --- Kajdanki --------------------------------------------------------------------------------------------

func server_cuff(peer: int) -> void:
	if cuffed.has(peer):
		return
	note("cuffed")
	var tracker := LootTracker.of(get_tree())
	if tracker != null and tracker.count_of(peer) > 0:
		tracker.server_spill(peer)
	_send("_rpc_cuff", [peer, true])
	alert_all("%s is in handcuffs! A buddy can get them off (hold %s)." % [Net.get_player_name(peer), Settings.event_text("interact")], "CartoonRed")


func server_free(peer: int) -> void:
	if cuffed.has(peer):
		_send("_rpc_cuff", [peer, false])
		alert_all("%s is free again!" % Net.get_player_name(peer), "CartoonGreen")


@rpc("authority", "call_local", "reliable")
func _rpc_cuff(peer: int, on: bool) -> void:
	if on:
		cuffed[peer] = true
	else:
		cuffed.erase(peer)
	var pl := Net.get_player(peer)
	if pl != null:
		pl.set_cuffed(on)


var _busted: bool = false


## Wszyscy skuci: koniec roboty, noc na komisariacie.
func bust() -> void:
	if _busted:
		return
	_busted = true
	alert_all("EVERYBODY'S IN HANDCUFFS! You're spending the night at the station.", "CartoonRed")
	await get_tree().create_timer(3.0).timeout
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer if is_inside_tree() else null
	if pc != null:
		pc.server_heist_over(true)


# --- Rozliczenie (host) --------------------------------------------------------------------------------------

## busted: wszyscy złapani - łup przepada. Zwraca dane dla SummaryScreen i dopisuje wszystko do firmy.
func server_settle(busted: bool) -> Dictionary:
	var lines: Array = []
	var cash: int = 0
	var hideout: Array = []
	var prize_name: String = String((job["prize"] as Dictionary).get("node", ""))
	var got_prize: bool = false
	var rows: Dictionary = {}
	var taken: Array[Grabbable] = []
	if not busted:
		taken = haul()
	for it: Grabbable in taken:
		if String(it.name) == prize_name:
			got_prize = true
			continue
		if it.loot != "" and LootCatalog.is_cash(it.loot):
			cash += roundi(it.value)
			continue
		var price: int = price_of(it)
		var cat: String = String(LootCatalog.info(it.loot).get("fence", "Furniture")) if it.loot != "" else HeistCatalog.category(String(it.get_meta("kind", "")))
		hideout.append({"name": it.item_name, "kind": it.loot, "value": roundi(it.value), "price": price})
		rows[cat] = [int((rows.get(cat, [0, 0]) as Array)[0]) + 1, int((rows.get(cat, [0, 0]) as Array)[1]) + price]
	if cash > 0:
		lines.append(["Cash", cash])
	var pay: int = 0
	if got_prize:
		pay = int(job["prize"]["pay"])
		lines.append(["Client: %s" % job["prize"]["text"], pay])
	for cat: String in rows:
		lines.append(["To the fence: %s (%d items)" % [cat.to_lower(), rows[cat][0]], rows[cat][1]])
	var bail: int = 0
	for peer: int in cuffed:
		bail += BAIL
	if bail > 0:
		lines.append(["Bail (%d people)" % cuffed.size(), -bail])
	var fined: int = police.fined
	if fined > 0:
		lines.append(["Bribe for the traffic cop", -fined])
	if street.bribes > 0:
		lines.append(["Ice cream for the witnesses", -street.bribes])
	if lines.is_empty():
		lines.append(["Empty hands", 0])
	if prints:
		lines.append(["Fingerprints on everything (the police will be sniffing around)", 0])
	fined += street.bribes
	var total: int = cash + pay - bail - fined
	for h: Dictionary in hideout:
		total += int(h["price"])
	Company.server_heist_result({"cash": cash + pay, "hideout": hideout, "bail": bail + fined, "ok": not busted and (got_prize or taken.size() >= 3), "prize": got_prize,
			"heat": (1 if police.called else 0) + (1 if face_seen else 0) + (1 if busted else 0) + (1 if prints else 0)})
	return {"heist": true, "title": "Busted!" if busted else ("Heist of the Century" if got_prize and events.is_empty() else "Job Done"), "headline": _headline(busted, got_prize, taken),
			"lines": lines, "total_pay": total, "prize": got_prize, "count": taken.size(), "delivered": taken.size(), "total": taken.size(), "placed": 0}


## Odciski palców: kto bez rękawiczek nosi rzeczy z domu albo grzebie przy zamkach.
func _watch_hands() -> void:
	if prints:
		return
	for it: Grabbable in live_items():
		for peer: int in it.holders:
			_touch(Net.get_player(peer))


func _touch(who: Player) -> void:
	if prints or who == null or who.gear.wears("gloves") or who.gear.wears("rekawice"):
		return
	prints = true
	var gear := GearWorld.of(get_tree())
	if gear != null:
		gear._alert(who, "You're leaving fingerprints! Gloves would've helped.")


## Nagłówek porannej gazety.
func _headline(busted: bool, got_prize: bool, taken: Array[Grabbable]) -> String:
	var who: String = String((target["owners"][0] as Dictionary)["name"])
	var bed: bool = taken.any(func(it: Grabbable) -> bool: return String(it.get_meta("kind", "")).begins_with("m_lozko"))
	if busted:
		return "MOVERS ARRESTED. \"We were only carrying a couch\""
	if int(events.get("kidnapped", 0)) > 0 and bed:
		return "BED STOLEN. OWNER STILL IN IT. \"Best sleep I've had in years\""
	if int(events.get("bluffed", 0)) > 0:
		return "%s: \"THEY SAID THEY WERE MOVERS. VERY NICE BOYS\"" % who.to_upper()
	if int(events.get("cuffed", 0)) > 0:
		return "THIEVES ESCAPE POLICE. ONE KEPT THE HANDCUFFS"
	if events.has("dawn") and not taken.is_empty():
		return "PACKED UP BEFORE BREAKFAST. Neighbors: \"We thought it was the milkman\""
	if police.called:
		return "CAR CHASE WITH A VAN FULL OF FURNITURE. Refrigerator still at large"
	if taken.size() >= 12:
		return "HOUSE VANISHES OVERNIGHT. Only walls and a gnome remain"
	if got_prize:
		return "THE PERFECT BREAK-IN. %s only noticed at breakfast" % who
	if taken.is_empty():
		return "A QUIET NIGHT. Too quiet"
	return "MYSTERIOUS SHORTAGES IN THE NEIGHBORHOOD. Police seek people in hard hats"
