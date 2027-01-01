class_name CasinoDecor
extends Node3D
## Wszystko, co w kasynie żyje, a nie jest grą: obracająca się Złota Kanapa, wentylatory, girlandy, mrugające żarówki i neony, licznik jackpota,
## tablica z grą wieczoru, goście i obsługa, szczur, kapiąca rura, klatka z przegranymi meblami, muzyka i gwar na każdym piętrze.
## Same ozdoby: każdy gracz liczy je u siebie, sieć nic o nich nie wie. Rzeczy nieruchome stawia tools/buildings/casino_decor.py (te same współrzędne).

const MODELS: String = "res://assets/models/meble/%s.glb"
const SOUNDS: String = "res://assets/audio/kasyno/%s.ogg"
const YB: float = -3.35
const CB: float = -0.15
const Y0: float = 0.15
const C0: float = 3.60
const Y1: float = 3.90
const C1: float = 7.10
const COUCH := Vector3(-3.65, 0.527, 0.50)
const FANS: Array[Vector3] = [Vector3(4.08, 3.20, 2.9), Vector3(-3.89, 3.20, 2.9), Vector3(-7.05, 3.20, -2.1)]
## Girlandy: [początek, koniec, zwis, żarówek].
const STRINGS: Array = [
	[Vector3(-5.35, 3.42, -3.55), Vector3(-2.35, 3.42, -0.7), 0.22, 13], [Vector3(-2.35, 3.42, -0.7), Vector3(-5.35, 3.42, 1.7), 0.24, 13], [Vector3(-5.35, 3.42, 1.7), Vector3(-2.35, 3.42, 4.1), 0.20, 12],
	[Vector3(2.35, 3.42, -0.7), Vector3(5.8, 3.42, 1.7), 0.24, 14], [Vector3(5.8, 3.42, 1.7), Vector3(2.35, 3.42, 4.1), 0.22, 14], [Vector3(-2.3, 3.42, 1.7), Vector3(2.3, 3.42, 1.7), 0.26, 15], [Vector3(-2.3, 3.45, -0.72), Vector3(2.3, 3.45, -0.72), 0.18, 15],
	[Vector3(-2.15, 6.92, -3.5), Vector3(2.15, 6.92, -1.0), 0.30, 16], [Vector3(2.15, 6.92, -3.5), Vector3(-2.15, 6.92, -1.0), 0.30, 16],
	[Vector3(-4.3, -0.32, -4.1), Vector3(-1.2, -0.62, -1.1), 0.22, 14], [Vector3(-1.2, -0.62, -1.1), Vector3(1.2, -0.30, -4.1), 0.22, 13], [Vector3(1.2, -0.30, -4.1), Vector3(4.4, -0.62, -1.1), 0.22, 14], [Vector3(4.4, -0.62, -1.1), Vector3(7.0, -0.32, -4.1), 0.20, 13],
	[Vector3(-4.3, -0.30, 0.2), Vector3(-1.4, -0.30, 4.1), 0.30, 17], [Vector3(-1.4, -0.30, 4.1), Vector3(1.2, -0.30, 0.2), 0.30, 17], [Vector3(1.2, -0.30, 0.2), Vector3(3.9, -0.30, 4.1), 0.30, 17], [Vector3(3.9, -0.30, 4.1), Vector3(7.0, -0.30, 0.6), 0.28, 16],
	[Vector3(-8.6, -0.30, -3.2), Vector3(-4.6, -0.30, -0.6), 0.26, 16], [Vector3(-4.6, -0.30, -0.6), Vector3(-8.6, -0.30, 2.0), 0.26, 16], [Vector3(-8.6, -0.30, 2.0), Vector3(-4.6, -0.30, 4.1), 0.26, 15],
]
## Neon -> [światło, siła, zasięg, jak często mrugnie: średnio co tyle sekund].
const NEONS: Dictionary = {
	"NeonKarty1": ["7fd8ff", 0.9, 2.6, 14.0], "NeonSiodemki1": ["ff5f8f", 0.9, 2.6, 20.0], "NeonKanapa1": ["ff5f9a", 1.1, 3.2, 9.0], "NeonStrzalka1": ["7fd8ff", 0.8, 2.4, 11.0], "NeonKosci1": ["ff5f9a", 1.0, 3.0, 6.0],
	"NeonPodkowa1": ["66d8ff", 1.0, 3.0, 17.0], "NeonPlomien1": ["ff6a6a", 1.0, 2.8, 8.0], "NeonDach1": ["ff6aa8", 2.2, 9.0, 12.0], "SzyldPion1": ["ffc46a", 1.4, 5.0, 25.0]}
## Rzeczy z żarówkami w dwóch kolorach: zapalają się na zmianę.
const BULBS: Array[String] = ["Markiza1", "SzyldNazwa1", "Podest1", "Klatka1", "TablicaJackpot1", "TablicaWieczoru1", "ObrazKanapa1"]
const EVENING_ART: Dictionary = {"bandyta": "bandyta_szyld", "kolo": "kolo", "ruletka": "ruletka_kolo", "gonitwa": "gonitwa_szyld", "zsyp": "zsyp_szyld", "winda": "winda_szyld", "kosci": "kosci_mur", "kubki": "kubki_szyld", "kartony": "kartony_szyld",
	"czwarte": "czwarte_szyld", "ulica": "ulica_szyld", "lotto": "lotto_szyld", "oczko": "oczko_sukno", "bakarat": "bakarat_sukno", "moneta": "moneta_szyld"}
const CHAT: Array = ["Stand_and_Chat", "Talk_with_Hands_Open", "Listening_Gesture", "Talk_with_Left_Hand_on_Hip", "Agree_Gesture"]
const WATCH: Array = ["Idle_3", "Listening_Gesture", "Agree_Gesture", "Idle_3"]
## [nazwa, miejsce, obrót °, kto (Pedestrian.VARIANTS), gesty, siedzi?]
const PEOPLE: Array = [
	["Ochroniarz", Vector3(-1.62, 0.0, -4.32), 0.0, 1, ["Idle_3", "Idle_3", "Listening_Gesture"], false],
	["Kasjerka", Vector3(4.18, Y0 + 0.36, -2.98), 144.0, 5, ["Idle_3", "Talk_with_Hands_Open", "Agree_Gesture"], false],
	["Barman", Vector3(4.55, Y1 + 0.16, -2.86), 180.0, 9, ["Idle_3", "Agree_Gesture", "Talk_with_Hands_Open"], false],
	["Przy barze A", Vector3(4.15, Y1 + 0.80, -1.48), 8.0, 3, ["Talk_with_Hands_Open", "Listening_Gesture"], true], ["Przy barze B", Vector3(5.05, Y1 + 0.80, -1.48), -12.0, 6, ["Listening_Gesture", "Talk_with_Right_Hand_Open"], true],
	["Przy stoliku A", Vector3(-2.83, Y1 + 0.52, 0.75), 90.0, 4, CHAT, true], ["Przy stoliku B", Vector3(-4.27, Y1 + 0.52, 0.75), -90.0, 20, CHAT, true],
	["Karciarz A", Vector3(0.97, YB + 0.47, 0.06), 35.0, 7, CHAT, true], ["Karciarz B", Vector3(-0.17, YB + 0.47, -0.71), -103.0, 1, CHAT, true],
	["Sam przy beczce", Vector3(5.04, YB + 0.47, 0.42), 111.0, 3, ["Idle_3", "Listening_Gesture"], true],
]
## Spacerowicze: [nazwa, kto, gesty, miejsce na start (numer w SPOTS)].
const WALKERS: Array = [
	["Turysta", 8, ["Phone_Conversation", "Talk_with_Right_Hand_Open", "Idle_3"], 0], ["Brzuchaty", 3, WATCH, 1], ["Wazniak", 9, WATCH, 3], ["Ziomek", 0, ["Talk_Passionately", "Listening_Gesture", "Talk_with_Hands_Open"], 5],
	["Boss", 6, CHAT, 11], ["Tonya", 5, CHAT, 12], ["Pechowiec", 7, ["Phone_Conversation", "Angry_Stomp", "Talk_Passionately"], 13], ["Nerd", 4, WATCH, 14], ["Influ", 11, ["Phone_Conversation", "Talk_with_Hands_Open", "Idle_3"], 16],
	["Janusz", 10, ["Talk_Passionately", "Listening_Gesture", "Angry_Stomp"], 22], ["Babcia", 2, ["Stand_Talking_Angry", "Talk_Passionately", "Listening_Gesture"], 23], ["Kark", 1, WATCH, 25],
	["Pimp", 19, ["Talk_with_Hands_Open", "Listening_Gesture", "Talk_with_Right_Hand_Open"], 18],
]
## Gdzie przystają: [miejsce, na co patrzą]. Zawsze z boku gier, żeby nie zająć miejsca graczom.
const SPOTS: Array = [
	[Vector3(-1.55, Y0, 1.10), COUCH], [Vector3(-4.75, Y0, 2.45), COUCH], [Vector3(-5.35, Y0, -0.55), COUCH], [Vector3(2.35, Y0, 0.75), Vector3(4.15, Y0, 0.35)], [Vector3(6.05, Y0, -0.35), Vector3(4.15, Y0, 0.35)],
	[Vector3(-3.20, Y0, -1.60), Vector3(-5.6, Y0, -2.7)], [Vector3(1.75, Y0, 2.20), Vector3(0, Y0, 3.7)], [Vector3(3.35, Y0, 2.05), Vector3(4.0, Y0, 3.9)], [Vector3(5.45, Y0, 2.05), Vector3(5.0, Y0, 3.9)], [Vector3(-2.50, Y0, 2.70), Vector3(-3.9, Y0, 4.0)],
	[Vector3(3.50, Y0, -1.62), Vector3(4.18, Y0, -2.98)], [Vector3(0.85, Y0, -0.10), Vector3(1.85, Y0, 0.70)], [Vector3(1.85, Y0, 0.70), Vector3(0.85, Y0, -0.10)], [Vector3(6.60, Y0, 1.10), Vector3(8.6, Y0, 0.6)],
	[Vector3(-5.35, Y1, 1.90), Vector3(-8.0, Y1, 0.3)], [Vector3(1.35, Y1, -0.42), Vector3(0.3, Y1, -3.0)], [Vector3(-1.30, Y1, -0.42), Vector3(-0.3, Y1, -3.0)], [Vector3(1.40, Y1, 2.45), Vector3(-0.6, Y1, 2.6)], [Vector3(5.35, Y1, 2.45), Vector3(3.6, Y1, 2.6)],
	[Vector3(2.75, Y1, -1.05), Vector3(4.2, Y1, -2.9)], [Vector3(-2.45, Y1, 2.90), Vector3(-3.7, Y1, 3.9)], [Vector3(-2.75, Y1, -1.05), Vector3(-4.6, Y1, -2.4)],
	[Vector3(1.05, YB, 2.35), Vector3(-0.7, YB, 3.0)], [Vector3(-4.05, YB, -1.00), Vector3(-6.6, YB, -1.2)], [Vector3(-3.30, YB, 1.95), Vector3(-3.3, YB, 3.6)], [Vector3(3.95, YB, 2.55), Vector3(2.7, YB, 3.9)], [Vector3(0.75, YB, -2.55), Vector3(2.4, YB, -3.1)],
	[Vector3(-0.55, YB, -2.75), Vector3(-0.9, YB, -4.2)], [Vector3(5.40, YB, -2.75), Vector3(5.5, YB, -4.2)],
	[Vector3(5.37, Y0, 3.02), Vector3(5.35, Y0, 3.9)], [Vector3(4.57, Y0, 3.02), Vector3(4.55, Y0, 3.9)], [Vector3(3.77, Y0, 3.02), Vector3(3.75, Y0, 3.9)], [Vector3(2.97, Y0, 3.02), Vector3(2.95, Y0, 3.9)],
]
## Przy tych miejscach goście grają: numer w SPOTS -> gra (klucz z CasinoHouse.PLACES). Automaty zajmują, przy stołach stoją z boku i dorzucają żetony.
const PLAY_AT: Dictionary = {3: "ruletka", 4: "ruletka", 5: "gonitwa", 6: "kolo", 17: "bakarat", 22: "kosci", 29: "bandyta", 30: "bandyta2", 31: "bandyta3", 32: "bandyta4"}
const SLOTS_MOST: int = 2                ## tyle automatów naraz mogą zająć goście
const PLAY_CHANCE: float = 0.6           ## tak często idą zagrać, a nie popatrzeć
const HEAR: float = 7.5                  ## z tak daleka gracz słyszy, co mówią [m]
const CHATTER := Vector2(5.0, 11.0)      ## co ile sekund ktoś się odzywa sam z siebie
const STAIRS_CHANCE: float = 0.2        ## tak często spacerowicz wybiera inne piętro
const NAV: String = "res://scenes/casino/kasyno_nav.res"      ## siatka chodzenia: tools/preview/casino_nav_bake.gd (po każdej zmianie wystroju)
const PIANO := Vector3(-7.35, Y1, 3.12)
const PIANO_YAW: float = 128.0
## Klatka na przegrane: [model, miejsce w klatce, obrót °, skala]
const CAGE := Vector3(-3.32, YB, 3.60)
const CAGED: Array = [["fotel_uszak", Vector3(-0.72, 0, 0.05), 160.0, 0.92], ["lodowka_retro", Vector3(0.75, 0, 0.10), 190.0, 0.85], ["lampa_stojaca", Vector3(-0.18, 0, 0.26), 0.0, 0.95], ["gramofon", Vector3(0.12, 0, -0.18), 170.0, 1.0]]
const RAT_PATH: Array[Vector3] = [Vector3(6.9, YB, 3.95), Vector3(6.95, YB, 2.2), Vector3(4.2, YB, 1.2), Vector3(2.9, YB, 3.9), Vector3(1.2, YB, 1.4), Vector3(-1.9, YB, -0.2), Vector3(-4.2, YB, -2.4), Vector3(-3.0, YB, -3.9), Vector3(-0.9, YB, -2.2), Vector3(3.6, YB, -2.6), Vector3(5.2, YB, -3.95), Vector3(6.4, YB, -1.2)]
const DRIP := Vector3(2.2, -0.42, 1.6)
## Piętro -> [pętla muzyki, dB, pętla gwaru, dB, gdzie gra, od jakiej do jakiej wysokości ucha].
const FLOORS: Array = [
	["petla_piwnica", -11.0, "", 0.0, Vector3(2.0, -1.2, 0.0), -9.0, -0.6], ["petla_parter", -12.0, "gwar_parter", -15.0, Vector3(1.0, 2.6, 1.0), -0.6, 3.5], ["petla_salon", -9.0, "gwar_salon", -19.0, Vector3(-7.0, 5.0, 3.0), 3.5, 20.0]]

## Te lampy rzucają cień, reszta tylko doświetla. Każda lampa z cieniem rysuje całą okolicę sześć razy, gdy ktoś się w niej rusza.
const SHADOWS: Array[String] = ["LampaHol", "LampaParter1", "LampaParter3", "LampaSalon1", "LampaSalon3", "LampaPiwnica2", "LampaPiwnica4", "LampaPiwnica6"]
## Nieruchome modele gier: do cienia idą jako jedna uproszczona bryła. Żetony, karty i ruchome części cienia nie rzucają.
const STILL: Array[String] = ["bandyta", "kolo_stojak", "kolo_lada", "ruletka", "gonitwa", "zsyp", "winda", "ulica", "czwarte", "lotto_lada", "betoniarka", "kartony_stol", "kubki_stol", "stol_karciany", "scena", "kanapa_popekana", "tv_stary", "waga_stojak", "zaulek"]

var house: CasinoHouse
var guests: Array[CasinoGuest] = []

var _t: float = 0.0
var _couch: Node3D
var _blades: Array[Node3D] = []
var _bulb_mats: Array[StandardMaterial3D] = [null, null]
var _neons: Array = []                   ## [materiały, zapamiętane siły, lampa, siła lampy, co ile, do mrugnięcia, faza]
var _digits: Label3D
var _board: Node3D
var _rat: Node3D
var _rat_at: int = 0
var _rat_wait: float = 6.0
var _drop: MeshInstance3D
var _drop_t: float = 0.0
var _fire: OmniLight3D
var _bad_lamp: OmniLight3D
var _bad_energy: float = 0.0
var _players: Array = []                 ## [odtwarzacz, docelowe dB, od, do]
var _cheer_cd: float = 0.0
var _lost: int = 0
const AWAKE: float = 75.0                ## dalej od kasyna nic w nim nie żyje [m]
var _beams: Array[Node3D] = []
var _asleep: bool = false
var _watch_t: float = 0.0
var guests_play: bool = true             ## czy goście obstawiają (testy gier to wyłączają)
var _said: Dictionary = {}               ## host: która kwestia była ostatnio
var _script: Array = []                  ## host: zaplanowane kwestie rozmowy [za ile, kto, co]
var _chat_t: float = 6.0
var _bubbles: CanvasLayer
var _map: RID
var _region: RID


func _ready() -> void:
	house = get_parent()
	_bubbles = CanvasLayer.new()
	_bubbles.layer = 0               # pod HUD-em: dymek nie zasłania puli ani przycisków
	add_child(_bubbles)
	_couch = _model("rek_kas_kanapa", COUCH)
	_spot(Vector3(COUCH.x, 3.3, COUCH.z - 1.9), COUCH + Vector3(0, 0.3, 0), Color("ffd9a0"), 5.0)
	for at: Vector3 in FANS:
		_blades.append(_model("rek_kas_wentylator_lopaty", at))
	_garlands()
	_light_up()
	_jackpot()
	_people()
	_cage()
	_rat = _model("rek_kas_szczur", RAT_PATH[0])
	_drop = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.014
	ball.height = 0.036
	ball.radial_segments = 8
	ball.rings = 4
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.7, 0.8, 0.85)
	water.roughness = 0.1
	ball.material = water
	_drop.mesh = ball
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drop)
	_fire = _glow(Vector3(7.80, YB + 0.62, 3.05), Color("ff9a48"), 1.5, 3.0)
	for l: Node in house.find_children("LampaPiwnica2", "OmniLight3D", true, false):
		_bad_lamp = l
	for x: float in [-1.7, 0.0, 1.7]:              # elewacja: pod markizą, na szyld i na gabloty
		_glow(Vector3(x, 2.75, -4.75), Color("ffd59a"), 1.1, 3.4)
		_glow(Vector3(x * 1.1, 7.75, -5.05), Color("ffc890"), 1.0, 2.6)
	for x: float in [-3.95, 3.95]:
		_glow(Vector3(x, 2.45, -4.45), Color("ffe2b8"), 0.9, 2.4)
	_music()
	_thin_shadows()
	_sort_floors()
	for key: String in house.games:
		(house.games[key] as CasinoGame).npc_done.connect(_npc_done)
	house.bank.changed.connect(_evening)
	house.bank.moved.connect(_on_moved)
	house.bank.broken.connect(func() -> void:
		_all_cheer(9.0)
		_blackout())
	house.bank.changed.connect(func() -> void:
		if not house.bank.is_broken:
			_lights_back())
	house.bank.item_done.connect(_on_item)
	_evening()
	if house.city:
		_searchlights()


func _process(delta: float) -> void:
	_t += delta
	for i in _beams.size():
		_beams[i].rotation = Vector3(0.42 + 0.16 * sin(_t * 0.31 + i * 2.0), _t * (0.22 if i == 0 else -0.27) + i * 2.1, 0.0)
	_watch_t -= delta
	if _watch_t <= 0.0:
		_watch_t = 0.4
		_far_away()
	if _asleep:
		return
	_cull()
	_stroll(delta)
	_chatter(delta)
	_couch.rotation.y = wrapf(_couch.rotation.y + delta * 0.22, 0.0, TAU)
	for i in _blades.size():
		_blades[i].rotation.y = wrapf(_blades[i].rotation.y + delta * (1.9 + 0.35 * i), 0.0, TAU)
	var on: bool = fposmod(_t, 0.9) < 0.45
	for i in 2:
		if _bulb_mats[i] != null:
			_bulb_mats[i].emission_energy_multiplier = 2.6 if on == (i == 0) else 0.45
	_flicker(delta)
	if _digits != null:
		_digits.text = "$" + CasinoCatalog.money(1974000 + int(fmod(Time.get_unix_time_from_system() * 7.3, 8000000.0)))
	_run_rat(delta)
	_drip(delta)
	_fire.light_energy = 1.4 + 0.35 * sin(_t * 11.0) + 0.25 * sin(_t * 23.7)
	_mix(delta)
	_cheer_cd = maxf(_cheer_cd - delta, 0.0)


# --- Klocki ---------------------------------------------------------------------------------------------------------

func _model(id: String, at: Vector3, yaw: float = 0.0, k: float = 1.0, parent: Node3D = self) -> Node3D:
	var n: Node3D = (load(MODELS % id) as PackedScene).instantiate()
	parent.add_child(n)
	n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * k), at)
	return n


func _glow(at: Vector3, color: Color, energy: float, reach: float, parent: Node3D = self) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 28.0
	l.distance_fade_length = 6.0
	parent.add_child(l)
	l.global_position = house.to_global(at)
	return l


func _spot(from: Vector3, to: Vector3, color: Color, energy: float) -> void:
	var l := SpotLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.spot_range = 5.0
	l.spot_angle = 30.0
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 26.0
	add_child(l)
	l.look_at_from_position(house.to_global(from), house.to_global(to), Vector3.UP)


func _sound(id: String, at: Vector3, db: float, pitch: float = 1.0) -> void:
	GearFx.sound(get_tree(), SOUNDS % id, house.to_global(at), db, pitch, 14.0)


# --- Światełka ------------------------------------------------------------------------------------------------------

## Żarówki na kablach: jedna siatka na wszystkie, migotanie w shaderze.
func _garlands() -> void:
	var spots: PackedVector3Array = []
	var cable := SurfaceTool.new()
	cable.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in STRINGS:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var n: int = s[3]
		var last: Vector3 = a
		var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * 0.006
		for i in range(1, 25):
			var u: float = i / 24.0
			var p: Vector3 = a.lerp(b, u) + Vector3.DOWN * float(s[2]) * 4.0 * u * (1.0 - u)
			for w: Vector3 in [side, Vector3(0, 0.006, 0)]:
				for q: Vector3 in [last - w, last + w, p + w, last - w, p + w, p - w]:
					cable.add_vertex(q)
			last = p
		for i in n:
			var u: float = (i + 0.5) / n
			spots.append(a.lerp(b, u) + Vector3.DOWN * (float(s[2]) * 4.0 * u * (1.0 - u) + 0.045))
	var wire := MeshInstance3D.new()
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("1d1a1c")
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cable.set_material(black)
	wire.mesh = cable.commit()
	wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wire)
	var bulb := SphereMesh.new()
	bulb.radius = 0.030
	bulb.height = 0.078
	bulb.radial_segments = 12
	bulb.rings = 6
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/casino_bulbs.gdshader")
	bulb.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bulb
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Własne kopie świecących materiałów: żarówki mrugają na zmianę, neony od czasu do czasu przerywają.
func _light_up() -> void:
	for id: String in BULBS:
		for mi: MeshInstance3D in _meshes(id):
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if m == null:
					continue
				var which: int = ["swiatlo", "neon_zolty"].find(m.resource_name)
				if which >= 0:
					if _bulb_mats[which] == null:
						_bulb_mats[which] = _shining(m)
					mi.set_surface_override_material(s, _bulb_mats[which])
	for id: String in NEONS:
		var mats: Array = []
		for mi: MeshInstance3D in _meshes(id):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if m != null and m.resource_name.begins_with("neon"):
					var own: StandardMaterial3D = _shining(m)
					own.emission_energy_multiplier = 2.2
					mi.set_surface_override_material(s, own)
					mats.append(own)
		if mats.is_empty():
			continue
		var node: Node3D = house.get_node("Shell/" + id)
		var q: Array = NEONS[id]
		var lamp: OmniLight3D = _glow(Vector3.ZERO, Color(q[0]), q[1], q[2])
		lamp.global_position = node.to_global(Vector3(0.65, 0, 0) if id == "SzyldPion1" else Vector3(0, 0.9 if id == "NeonDach1" else 0.0, 0.40 if id != "NeonDach1" else 1.2))
		_neons.append([mats, 2.2, lamp, float(q[1]), float(q[3]), randf() * float(q[3]), 0.0])


func _meshes(id: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var node: Node = house.get_node_or_null("Shell/" + id)
	if node == null:
		push_warning("Casino: missing decoration " + id)
		return out
	out.assign(node.find_children("*", "MeshInstance3D", true, false))
	return out


func _shining(m: StandardMaterial3D) -> StandardMaterial3D:
	var own := m.duplicate() as StandardMaterial3D
	own.emission_enabled = true
	if own.emission.get_luminance() < 0.02:
		own.emission = own.albedo_color
	return own


func _flicker(delta: float) -> void:
	for n: Array in _neons:
		n[5] -= delta
		if n[5] <= 0.0:
			n[6] = randf_range(0.25, 0.7)
			n[5] = n[4] * randf_range(0.5, 1.5)
		n[6] = maxf(n[6] - delta, 0.0)
		var k: float = 1.0 if n[6] <= 0.0 or sin(n[6] * 61.0) + sin(n[6] * 37.0) > 0.0 else 0.12
		for m: StandardMaterial3D in n[0]:
			m.emission_energy_multiplier = n[1] * k
		(n[2] as OmniLight3D).light_energy = n[3] * k
	if _bad_lamp != null:                    # żarówka w piwnicy, która zaraz się przepali
		if _bad_energy == 0.0:
			_bad_energy = _bad_lamp.light_energy
		var w: float = fposmod(_t, 13.0)
		_bad_lamp.light_energy = _bad_energy * (0.25 if w < 1.1 and sin(w * 47.0) + sin(w * 29.0) < -0.2 else 1.0)


# --- Rozbity bank -------------------------------------------------------------------------------------------------------

var _dark: Array = []                    ## [lampa, jej siła] na czas ciemności


## Sejf pusty: światła gasną, zostają neony, a z sufitu leci konfetti.
func _blackout() -> void:
	if not _dark.is_empty():
		return
	var neon: Array = _neons.map(func(n: Array) -> Variant: return n[2])
	var tw: Tween = create_tween().set_parallel()
	for l: Node in house.find_children("*", "Light3D", true, false):
		if l in neon or l == _fire or l == _bad_lamp:
			continue
		_dark.append([l, (l as Light3D).light_energy])
		tw.tween_property(l, "light_energy", (l as Light3D).light_energy * 0.10, randf_range(0.5, 1.8))
	for i in 7:
		get_tree().create_timer(0.4 + i * 0.75, false).timeout.connect(_party.bind(i))


func _party(i: int) -> void:
	if is_inside_tree():
		GearFx.confetti(get_tree(), house.to_global(Vector3(-6.0 + (i * 5) % 13, 2.7, -1.6 + (i * 2) % 5)), Vector3.UP)


func _lights_back() -> void:
	for q: Array in _dark:
		if is_instance_valid(q[0]):
			(q[0] as Light3D).light_energy = q[1]
	_dark.clear()


## Dwa reflektory na dachu: widać je nad domami z drugiego końca miasta.
func _searchlights() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 5.6
	cone.bottom_radius = 0.22
	cone.height = 85.0
	cone.radial_segments = 28
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	for i in 2:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/casino_beam.gdshader")
		mat.set_shader_parameter("tint", Color("ffd79a") if i == 0 else Color("ff8fb4"))
		var pivot := Node3D.new()
		pivot.rotation_order = EULER_ORDER_YXZ
		pivot.position = Vector3(-6.5 if i == 0 else 6.5, 7.6, 1.2)
		add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = mat
		mi.position.y = 42.5
		mi.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)      # za zasięgiem kamery też ma być widoczny
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		_beams.append(pivot)


## Nikogo w okolicy: goście i ozdoby śpią. U każdego liczy się jego kamera, a host czuwa, dopóki jest tam ktokolwiek z ekipy.
func _far_away() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var near: bool = cam == null or cam.global_position.distance_to(house.global_position) < AWAKE
	if multiplayer.is_server():
		for id: int in Net.players:
			var p := Net.players[id] as Node3D
			near = near or (p != null and p.global_position.distance_to(house.global_position) < AWAKE)
	if near != _asleep:
		return
	_asleep = not near
	for g: CasinoGuest in guests:
		g.process_mode = Node.PROCESS_MODE_DISABLED if _asleep else Node.PROCESS_MODE_INHERIT
		g.visible = not _asleep and g.shown
	for q: Array in _players:
		(q[0] as AudioStreamPlayer3D).stream_paused = _asleep
	if _asleep:
		for f in 3:
			_seen[f] = false
			for n: Node3D in _floors[f]:
				n.visible = false


# --- Oszczędzanie karty -----------------------------------------------------------------------------------------------

var _floors: Array = [[], [], []]        ## piętro -> węzły, które na nim stoją
var _seen: Array[bool] = [true, true, true]


func _thin_shadows() -> void:
	for l: Node in house.get_node("Shell").find_children("*", "OmniLight3D", false, false):
		if not SHADOWS.has(String(l.name)):
			(l as OmniLight3D).shadow_enabled = false
			l.remove_from_group(LampGate.LAMPS)
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):       # to, co postawił ten skrypt; goście mają cień
		var p: Node = mi
		while p != self and not p is CasinoGuest:
			p = p.get_parent()
		if p == self:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var solid: Dictionary = {}
	for key: String in house.games:
		var parts: Array[MeshInstance3D] = []
		for mi: MeshInstance3D in house.games[key].find_children("*", "MeshInstance3D", true, false):
			var p: Node = mi
			while p != house.games[key] and p.scene_file_path == "" and not p is CasinoDealer:
				p = p.get_parent()
			if p is CasinoDealer or _in_dealer(p):
				continue
			if STILL.has(p.scene_file_path.get_file().get_basename()):
				parts.append(mi)
			else:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		solid[house.games[key]] = parts
	RenderTuning.merge_shadows(solid, 0.25)


func _in_dealer(n: Node) -> bool:
	while n != null and n != house:
		if n is CasinoDealer:
			return true
		n = n.get_parent()
	return false


static func _level(y: float) -> int:
	return 0 if y < -0.6 else (1 if y < 3.5 else 2)


## Rzeczy każdego piętra osobno: widać tylko to, na którym się stoi, i kawałek sąsiedniego przez schody albo hol.
func _sort_floors() -> void:
	for n: Node in house.get_node("Shell").get_children():
		if (n is StaticProp or n is OmniLight3D) and not String(n.name).begins_with("LampaHol") and not String(n.name).begins_with("ZyrandolHol"):
			var at: Vector3 = (n as Node3D).position
			if at.z > -3.95 or at.y < -0.6:           # ozdoby elewacji zostają zawsze
				_floors[_level(at.y - 0.05)].append(n)
	for key: String in house.games:
		_floors[_level(house.games[key].position.y)].append(house.games[key])
	for n: Node in get_children():
		if n is Node3D and not n is CasinoGuest and not n is AudioStreamPlayer3D and not n is MultiMeshInstance3D and (n as Node3D).position.z > -4.0 and (n as Node3D).position != Vector3.ZERO:
			_floors[_level((n as Node3D).position.y)].append(n)


func _cull() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var at: Vector3 = house.to_local(cam.global_position)
	var see: Array[bool] = seen_from(at)
	for f in 3:
		if see[f] != _seen[f]:
			_seen[f] = see[f]
			for n: Node3D in _floors[f]:
				n.visible = see[f]
	for g: CasinoGuest in guests:
		g.shown = _seen[_level(g.position.y)] and at.distance_to(g.position) < 30.0


## Które piętra widać z tego miejsca (układ kasyna). Kamera gry może cofnąć się za ścianę: pod ziemią to dalej piwnica.
static func seen_from(at: Vector3) -> Array[bool]:
	var see: Array[bool] = [false, true, true]
	if (absf(at.x) < 9.0 and at.z > -4.4 and at.z < 4.6 and at.y < 7.4) or _level(at.y) == 0:
		match _level(at.y):
			0: see = [true, at.x > 4.6, false]
			1: see = [at.x > 4.0, true, at.z < 1.2 or at.x > 4.0]
			2: see = [false, at.x > 4.6 or (absf(at.x) < 5.0 and at.z < 1.6), true]
	return see


# --- Tablice --------------------------------------------------------------------------------------------------------

func _jackpot() -> void:
	_digits = Label3D.new()
	_digits.font = load("res://assets/ui/fonts/terminal.ttf")
	_digits.font_size = 128
	_digits.pixel_size = 0.0021
	_digits.modulate = Color("ffcf5a")
	_digits.outline_size = 0
	_digits.shaded = false
	house.get_node("Shell/TablicaJackpot1").add_child(_digits)
	_digits.position = Vector3(0, 0.155, 0.096)


func _evening() -> void:
	var id: String = house.bank.evening
	var on: bool = house.bank.evening_left() > 0          # premie jeszcze są
	var stand: Node3D = house.get_node_or_null("Shell/TablicaWieczoru1")
	if stand == null or (_board != null and _board.get_meta("id") == [id, on]):
		return
	if _board != null:
		_board.queue_free()
	_board = Node3D.new()
	_board.set_meta("id", [id, on])
	stand.add_child(_board)
	_board.position = Vector3(0, 1.02, 0.056)
	if not CasinoCatalog.GAMES.has(id):
		return
	if EVENING_ART.has(id):
		var tex: Texture2D = load("res://assets/textures/kasyno/%s.png" % EVENING_ART[id])
		var k: float = minf(0.60 / tex.get_width(), 0.36 / tex.get_height())
		var q := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = Vector2(tex.get_width(), tex.get_height()) * k
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mesh.material = mat
		q.mesh = mesh
		q.position.y = 0.11
		_board.add_child(q)
	for line: Array in [[CasinoCatalog.GAMES[id]["name"], -0.155, 52, "f6e6c4"], ["+10%" if on else "BONUSES GONE", -0.245, 74 if on else 44, "ffcf5a"]]:
		var l := Label3D.new()
		l.text = line[0]
		l.font_size = line[2]
		l.pixel_size = 0.0013
		l.modulate = Color(line[3])
		l.outline_size = 0
		l.width = 440.0
		l.position = Vector3(0, line[1], 0.004)
		_board.add_child(l)


# --- Ludzie ---------------------------------------------------------------------------------------------------------

func _people() -> void:
	for p: Array in PEOPLE:
		guests.append(CasinoGuest.make(self, p[0], p[1], p[2], p[3], p[4], p[5]))
	for w: Array in WALKERS:
		var g: CasinoGuest = CasinoGuest.make(self, w[0], SPOTS[w[3]][0], 0.0, w[1], w[2])
		var to: Vector3 = SPOTS[w[3]][1] - g.position
		g.rotation.y = atan2(-to.x, -to.z)
		g.walks = true
		g.spot = w[3]
		g.rest = randf_range(3.0, 16.0)
		guests.append(g)
	if ResourceLoader.exists(NAV):
		_map = NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(_map, 0.1)
		NavigationServer3D.map_set_cell_height(_map, 0.05)
		NavigationServer3D.map_set_active(_map, true)
		_region = NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(_region, _map)
		NavigationServer3D.region_set_navigation_mesh(_region, load(NAV))
	var f := Vector3(sin(deg_to_rad(PIANO_YAW)), 0, cos(deg_to_rad(PIANO_YAW)))      # pianista siedzi przed klawiaturą, twarzą do fortepianu
	_model("rek_kas_hoker", PIANO + f * 1.02, 0.0, 0.62)
	guests.append(CasinoGuest.make(self, "Pianista", PIANO + f * 1.02 + Vector3(0, 0.50, 0), PIANO_YAW, 4, ["Talk_with_Hands_Open", "Talk_Passionately"], true, 9.0))


func _exit_tree() -> void:
	if _map.is_valid():
		NavigationServer3D.free_rid(_region)
		NavigationServer3D.free_rid(_map)
		_map = RID()


## Host prowadzi spacerowiczów: przy grze parę razy obstawiają, potem idą dalej. Trasę każdy liczy u siebie.
func _stroll(delta: float) -> void:
	if not multiplayer.is_server() or not _map.is_valid():
		return
	for i in guests.size():
		var g: CasinoGuest = guests[i]
		if not g.walks or g.walking():
			continue
		var game: CasinoGame = house.games.get(PLAY_AT.get(g.spot, ""))
		if game is SlotGame and game.playing():          # ktoś z ekipy chce ten automat
			_say(g, CasinoLines.YIELD.pick_random())
			_move_on(i)
			continue
		g.rest -= delta
		if g.rest > 0.0:
			continue
		if game != null and g.rounds > 0 and guests_play:
			g.rest = randf_range(1.0, 2.0)
			if game.server_npc(-(i + 1), [20, 20, 50, 100].pick_random()):
				g.rounds -= 1
				g.rest = randf_range(7.0, 12.0)
				if randf() < 0.45:
					_say(g, (CasinoLines.BET[game.id] as Array).pick_random())
			elif g.patience <= 0.0:
				_move_on(i)
			else:
				g.patience -= 1.5
			continue
		_move_on(i)


func _move_on(i: int) -> void:
	var g: CasinoGuest = guests[i]
	g.rest = randf_range(6.0, 16.0)
	var level: int = _level(g.position.y)
	if randf() < STAIRS_CHANCE:
		level = clampi(level + (1 if randf() < 0.5 else -1), 0, 2)
	var slots: int = 0
	for o: CasinoGuest in guests:
		slots += int(o != g and String(PLAY_AT.get(o.spot, "")).begins_with("bandyta"))
	var free: Array[int] = []
	var games: Array[int] = []
	for k in SPOTS.size():
		if _level(SPOTS[k][0].y) != level or guests.any(func(o: CasinoGuest) -> bool: return o.spot == k):
			continue
		var key: String = PLAY_AT.get(k, "")
		if key.begins_with("bandyta") and (slots >= SLOTS_MOST or house.games[key].playing() or not guests_play):
			continue
		(games if key != "" else free).append(k)
	var pool: Array[int] = games if free.is_empty() or (not games.is_empty() and guests_play and randf() < PLAY_CHANCE) else free
	if pool.is_empty():
		return
	var to: int = pool.pick_random()
	g.rounds = randi_range(2, 5) if PLAY_AT.has(to) else 0
	g.patience = 24.0
	if g.rounds > 0:
		g.rest = randf_range(0.8, 2.0)
	_send_guest.rpc(i, to)


@rpc("authority", "call_local", "reliable")
func _send_guest(i: int, k: int) -> void:
	if i >= guests.size() or k >= SPOTS.size() or not _map.is_valid():
		return
	var g: CasinoGuest = guests[i]
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_map, g.position, SPOTS[k][0], true)
	if path.size() < 2 or Vector2(path[-1].x - SPOTS[k][0].x, path[-1].z - SPOTS[k][0].z).length() > 0.5:
		return
	for n in path.size():
		path[n] = _on_floor(path[n])
	g.spot = k
	g.go(path, SPOTS[k][1])


# --- Rozmowy --------------------------------------------------------------------------------------------------------

## Gracz wcisnął E przy gościu.
func talk(g: CasinoGuest) -> void:
	_ask_talk.rpc_id(1, guests.find(g))


@rpc("any_peer", "call_local", "reliable")
func _ask_talk(i: int) -> void:
	if not multiplayer.is_server() or i < 0 or i >= guests.size() or guests[i].chat_rest > _t:
		return
	var peer: int = maxi(multiplayer.get_remote_sender_id(), 1)
	var p: Player = Net.get_player(peer)
	if p == null or p.global_position.distance_to(guests[i].global_position) > 4.5:
		return
	var id: String = guests[i].name
	var all: Array = CasinoLines.PEOPLE[id][2] if CasinoLines.PEOPLE.has(id) else CasinoLines.WATCHING
	var n: int = int(_said.get(id, randi() % all.size()))        # po kolei, więc się nie powtarza
	_said[id] = n + 1
	_say(guests[i], all[n % all.size()], "normal", peer)
	guests[i].chat_rest = _t + 1.2


## Host: gość mówi u wszystkich. `to` = do którego gracza się odwraca.
func _say(g: CasinoGuest, text: String, tone: String = "normal", to: int = 0, more: Dictionary = {}) -> void:
	var who: String = Net.get_player_name(to) if to != 0 else "pal"
	more.merge({"kto": who, "wieczor": CasinoCatalog.GAMES.get(house.bank.evening, {}).get("name", "a surprise")})
	g.chat_rest = _t + 5.0
	_rpc_say.rpc(guests.find(g), text.format(more), tone, to)


@rpc("authority", "call_local", "reliable")
func _rpc_say(i: int, text: String, tone: String, to: int) -> void:
	if i < 0 or i >= guests.size():
		return
	var g: CasinoGuest = guests[i]
	if g.chat == null:
		g.chat = ClientBubble.new()
		g.chat.ped = g
		g.chat.far = 11.0
		g.chat.who = CasinoLines.who(String(g.name))
		g.chat.tint = CasinoLines.tint(String(g.name))
		_bubbles.add_child(g.chat)
	g.chat.mood = {"happy": 96.0, "angry": 18.0}.get(tone, 66.0)
	g.chat.say(text, tone)
	if to != 0 and Net.get_player(to) != null:
		g.listen_to(Net.get_player(to), 4.0)
	if g.shown:
		var woman: bool = g.kinds[0] in [2, 5, 11]
		_sound("gadka_%s" % ("k" if woman else "m"), g.position + Vector3(0, 1.3, 0), -11.0, (0.86 if g.kinds[0] in [1, 3, 6] else 1.0) * randf_range(0.95, 1.08))


## Czy jakiś gracz jest na tyle blisko, żeby to usłyszeć (host).
func _heard(g: CasinoGuest) -> bool:
	for id: int in Net.players:
		var p := Net.players[id] as Node3D
		if p != null and absf(p.global_position.y - g.global_position.y) < 1.8 and p.global_position.distance_to(g.global_position) < HEAR:
			return true
	return false


## Host: co jakiś czas ktoś w pobliżu graczy rzuca uwagę albo dwoje zamienia parę słów.
func _chatter(delta: float) -> void:
	if not multiplayer.is_server():
		return
	for q: Array in _script.duplicate():
		q[0] -= delta
		if q[0] <= 0.0:
			_script.erase(q)
			_say(q[1], q[2])
	_chat_t -= delta
	if _chat_t > 0.0:
		return
	_chat_t = randf_range(CHATTER.x, CHATTER.y)
	var near: Array = guests.filter(func(g: CasinoGuest) -> bool: return g.chat_rest < _t and _heard(g))
	if near.is_empty() or not _script.is_empty():
		return
	var pairs: Array = CasinoLines.TALKS.filter(func(q: Array) -> bool: return near.any(func(g: CasinoGuest) -> bool: return g.name == q[0]) and near.any(func(g: CasinoGuest) -> bool: return g.name == q[1]))
	if not pairs.is_empty() and randf() < 0.6:
		var q: Array = pairs.pick_random()
		for n in q[2].size():
			_script.append([0.1 + 3.1 * n, _by_name(q[n % 2]), q[2][n]])
		_chat_t += 3.1 * q[2].size()
		return
	var g: CasinoGuest = near.pick_random()
	if g.walking():
		if randf() < 0.4:
			_say(g, CasinoLines.EXCUSE.pick_random())
	elif g.walks and randf() < 0.35:
		_say(g, CasinoLines.WATCHING.pick_random())
	else:
		_say(g, (CasinoLines.PEOPLE[String(g.name)][2] as Array).pick_random())


## Ktoś z ekipy próbuje przejść przez sznur.
func ask_bouncer(_floor: int) -> void:
	_bouncer.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _bouncer() -> void:
	if multiplayer.is_server() and _by_name("Kasjerka").chat_rest < _t:
		_say(_by_name("Kasjerka"), CasinoLines.BOUNCER.pick_random(), "normal", maxi(multiplayer.get_remote_sender_id(), 1))


## Host: ochroniarz sprzed drzwi.
func bouncer_says(lines: Array, to: int) -> void:
	_say(_by_name("Ochroniarz"), lines.pick_random(), "happy", to)


## Host: kasjerka komentuje wagę (CasinoScale).
func cashier(lines: Array, more: Dictionary, to: int = 0) -> void:
	if multiplayer.is_server():
		_say(_by_name("Kasjerka"), lines.pick_random(), "normal", to, more)


func _by_name(id: String) -> CasinoGuest:
	for g: CasinoGuest in guests:
		if g.name == id:
			return g
	return null


## Gość skończył rundę za swoje: cieszy się albo klnie pod nosem (u wszystkich), a host czasem dodaje kwestię.
func _npc_done(who: int, amount: int, won: int) -> void:
	var i: int = -who - 1
	if i < 0 or i >= guests.size():
		return
	var g: CasinoGuest = guests[i]
	if not g.walking():
		g.cue(("laugh" if randf() < 0.5 else "clap") if won > amount else ("cry" if randf() < 0.3 else "gasp"))
	if multiplayer.is_server() and _heard(g) and randf() < 0.65:
		var sum := {"kwota": CasinoCatalog.money(won)}
		if won >= amount * 8:
			_say(g, CasinoLines.WIN_BIG.pick_random(), "happy", 0, sum)
		elif won > amount:
			_say(g, CasinoLines.WIN.pick_random(), "happy", 0, sum)
		elif won == 0:
			_say(g, CasinoLines.LOSE.pick_random(), "angry")


func on_mesh(at: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_map, at)


## Siatka wisi parę centymetrów nad podłogą; na piętrach stopy mają stać dokładnie na niej, na schodach zostaje wysokość rampy.
static func _on_floor(p: Vector3) -> Vector3:
	p.y -= 0.08
	for y: float in [YB, Y0, Y1]:
		if absf(p.y - y) < 0.09:
			p.y = y
	return p


func _on_moved(_peer: int, amount: int, game: String) -> void:
	if amount == 0 or house.bank.limit <= 0:
		return
	var size: float = amount / float(house.bank.limit)
	if absf(size) < 0.35 or _cheer_cd > 0.0:
		return
	var at: Vector3 = house.global_position
	for key: String in house.games:
		if house.games[key].id == game:
			at = (house.games[key] as Node3D).global_position
			break
	_cheer_cd = 3.0
	if multiplayer.is_server() and randf() < 0.75:
		var near: Array = guests.filter(func(g: CasinoGuest) -> bool: return not g.walking() and absf(g.global_position.y - at.y) < 1.5 and g.global_position.distance_to(at) < 5.5)
		if not near.is_empty():
			_say(near.pick_random(), (CasinoLines.CHEER if size > 0.0 else CasinoLines.PITY).pick_random(), "happy" if size > 0.0 else "normal", _peer)
	for g: CasinoGuest in guests:
		g.watch(at, size)
	if size >= 1.0:
		GearFx.sound(get_tree(), SOUNDS % "brawo", at + Vector3(0, 1.5, 0), -6.0 if size < 3.0 else -1.0, 1.0, 18.0)
	elif size <= -0.9:
		GearFx.sound(get_tree(), SOUNDS % "ojej", at + Vector3(0, 1.5, 0), -6.0, 1.0, 14.0)


func _all_cheer(size: float) -> void:
	for g: CasinoGuest in guests:
		g.watch(g.global_position, size)
	_sound("brawo", Vector3(0, 2.0, 0), 2.0)


# --- Piwnica --------------------------------------------------------------------------------------------------------

func _cage() -> void:
	var box := Node3D.new()
	box.name = "Fanty"
	add_child(box)
	box.position = CAGE
	for c: Array in CAGED:
		_model(c[0], c[1], c[2], c[3], box)


## Przegrany mebel ląduje w klatce na stosie (najwyżej kilka ostatnich).
func _on_item(what: Dictionary, kept: bool) -> void:
	if multiplayer.is_server():
		var near: Array = guests.filter(func(g: CasinoGuest) -> bool: return _heard(g) and not g.walking())
		if not near.is_empty():
			_say(near.pick_random(), (CasinoLines.FURNITURE_WON if kept else CasinoLines.FURNITURE_LOST).pick_random(), "happy" if kept else "normal")
	if kept or CasinoBank.item_model(what) == null:
		return
	await get_tree().create_timer(1.6).timeout          # najpierw spada przez zapadnię
	if not is_inside_tree():
		return
	var n: Node3D = CasinoBank.item_model(what).instantiate()
	$Fanty.add_child(n)
	var box: AABB = ItemCatalog.mesh_bounds(n, n)
	var k: float = minf(0.95 / maxf(box.get_longest_axis_size(), 0.1), 0.8)
	n.scale = Vector3.ONE * k
	n.rotation_degrees = Vector3(0, 180.0 + randf_range(-25, 25), 0)
	n.position = Vector3(-0.55 + 0.55 * (_lost % 3), 1.02, 0.05) - n.basis * Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var old: Node = $Fanty.get_node_or_null("Fant%d" % (_lost % 3))
	if old != null:
		old.free()
	n.name = "Fant%d" % (_lost % 3)
	_lost += 1


## Szczur biega od kąta do kąta, staje, węszy; gdy ktoś jest blisko, ucieka dalej.
func _run_rat(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or house.to_local(cam.global_position).y > 0.4:
		return
	var goal: Vector3 = RAT_PATH[_rat_at]
	var gap: Vector3 = goal - _rat.position
	if gap.length() < 0.06:
		_rat_wait -= delta
		_rat.position.y = YB + 0.004 * absf(sin(_t * 17.0))
		_rat.rotation.y += sin(_t * 2.3) * delta * 0.5
		if _rat.position.distance_to(house.to_local(cam.global_position) - Vector3(0, 1.4, 0)) < 1.3 and _rat_wait > 0.3:
			_rat_wait = 0.0
			_sound("szczur", _rat.position, -8.0, randf_range(0.9, 1.15))
		if _rat_wait <= 0.0:
			_rat_wait = randf_range(2.0, 7.0)
			_rat_at = (_rat_at + 1) % RAT_PATH.size()
		return
	_rat.rotation.y = lerp_angle(_rat.rotation.y, atan2(gap.x, gap.z) + 0.18 * sin(_t * 19.0), clampf(delta * 12.0, 0.0, 1.0))
	_rat.position = _rat.position.move_toward(goal, delta * 2.1)
	_rat.position.y = YB + 0.012 * absf(sin(_t * 26.0))


func _drip(delta: float) -> void:
	_drop_t += delta
	var fall: float = _drop_t - 1.9                      # najpierw kropla rośnie na rurze
	if fall < 0.0:
		_drop.position = DRIP
		_drop.scale = Vector3.ONE * clampf(_drop_t / 1.7, 0.05, 1.0)
		return
	_drop.position.y = DRIP.y - 4.9 * fall * fall
	if _drop.position.y < YB:
		_drop_t = randf_range(-0.6, 0.4)
		_sound("kap", Vector3(DRIP.x, YB, DRIP.z), -10.0, randf_range(0.85, 1.2))


# --- Muzyka ---------------------------------------------------------------------------------------------------------

func _music() -> void:
	for f: Array in FLOORS:
		for i in [0, 2]:
			if f[i] == "":
				continue
			var s: AudioStreamOggVorbis = (load(SOUNDS % f[i]) as AudioStreamOggVorbis).duplicate()
			s.loop = true
			var p := AudioStreamPlayer3D.new()
			p.stream = s
			p.unit_size = 9.0
			p.max_distance = 34.0
			p.attenuation_filter_cutoff_hz = 9000.0
			p.volume_db = -60.0
			add_child(p)
			p.position = f[4]
			p.play()
			_players.append([p, float(f[i + 1]), float(f[5]), float(f[6])])


## Słychać piętro, na którym się stoi; sąsiednie tylko głucho, przez strop.
func _mix(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var at: Vector3 = house.to_local(cam.global_position)
	var inside: bool = absf(at.x) < 8.9 and at.z > -4.0 and at.z < 4.5
	for q: Array in _players:
		var p: AudioStreamPlayer3D = q[0]
		var off: float = 0.0 if at.y >= q[2] and at.y < q[3] else minf(absf(at.y - q[2]), absf(at.y - q[3]))
		var here: bool = off == 0.0 and inside
		var want: float = q[1] if here else q[1] - (9.0 if inside else 6.0) - 5.0 * off
		p.volume_db = lerpf(p.volume_db, want, clampf(delta * 3.0, 0.0, 1.0))
		p.attenuation_filter_cutoff_hz = lerpf(p.attenuation_filter_cutoff_hz, 9000.0 if here else 700.0, clampf(delta * 3.0, 0.0, 1.0))
