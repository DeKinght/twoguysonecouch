extends "res://scripts/levels/level.gd"
## Siedziba firmy (baza między zleceniami): budynek z modelu 3D (siedziba_v6.blend), na razie pusty.
##
## WYSTRÓJ DO EDYCJI RĘCZNEJ: wszystko, co stoi w siedzibie, jest w scenie
## scenes/levels/hq_layout.tscn (węzeł "Layout" w hq.tscn) - otwórz ją w edytorze i dokładaj meble.
## Kod robi tylko to, co musi działać w grze:
##   - kolizję budynku z jego siatki (rampy zamiast stopni schodów - postać nie wchodzi na stopnie),
##   - otwierane drzwi i bramę z modelu (E; brama rolowana chowa się w ścianę, ma przełączniki
##     przy otworze w środku i na zewnątrz),
##   - światła pod lampami z modelu (i ich mruganie),
##   - komputer ze zleceniami w węźle "PCMonitor" (jeśli jest w scenie Layout), miasto po zleceniu.
##
## Model: assets/models/hq/hq_building.glb, eksport skryptem tools/blender/export_hq_building.py
## (źródło: assets/models/hq/source/siedziba_v6.blend).
##
## Rzut (x w prawo = wschód, z w dół = południe), metry:
##
##   z=4,3  ┌───────────── HALA (sufit 9 m) ──────────┐
##   BRAMA  │ pas dla busa           │ pod antresolą  ├──────── MAGAZYN ─────┐ z=5,1
##   (x=0,  │                        │ (strop 4 m,     drzwi                  │
##   z 5,5- │                        │  na górze biuro)│   (sufit 6 m)        │
##   9,7)   │ schody na antresolę    │                 ├──────────────────────┤ z=12,3
##          │                        │                 │  POKÓJ               │
##   z=14,1 └──────────┬──── drzwi ──┴─────────────────┘                      │
##                     │ ZAPLECZE (sufit 5 m)     drzwi                       │
##                     │                          ├───────────────────────────┘ z=17,3
##   z=20,5            └──────────────────────────┘
##                   x=2,5                      x=9,3     x=9,8           x=14

const BUILDING_MODEL: String = "res://assets/models/hq/hq_building.glb"

## Pomieszczenia (wnętrze, w układzie poziomu): hala, magazyn + pokój, zaplecze.
const ROOMS: Array[AABB] = [
	AABB(Vector3(0.4, -1.0, 4.68), Vector3(9.0, 11.0, 9.4)),
	AABB(Vector3(9.4, -1.0, 5.48), Vector3(4.2, 8.0, 11.4)),
	AABB(Vector3(2.95, -1.0, 14.08), Vector3(5.9, 7.0, 6.0)),
]

## Drzwi w modelu: nazwa węzła -> strona, na którą się otwierają (oś grubości skrzydła).
const DOORS: Dictionary = {
	"Drzwi_hala_polnoc": Vector3(0, 0, 1),       # z hali na zaplecze
	"Drzwi_hala_zachod": Vector3(1, 0, 0),       # z hali do magazynu
	"Drzwi_zaplecze_zachod": Vector3(1, 0, 0),   # z zaplecza do pokoju
	"Drzwi_biuro_front": Vector3(-1, 0, 0),      # wejście do biura z podwórka (na zewnątrz)
}
const DOOR_SWING: float = 1.745  ## 100°
const DOOR_SOUND_OPEN: String = "res://assets/audio/doors/metal_open.wav"
const DOOR_SOUND_CLOSE: String = "res://assets/audio/doors/metal_close.wav"
## Brama garażowa: rolowana, wjeżdża w ścianę nad otworem.
const GATE_NODE: String = "Brama_garazowa"
const GATE_LIFT: float = 4.0
const GATE_SOUND: String = "res://assets/audio/gate/garage_door.wav"
## Brama otwiera się dopiero po przyjęciu zlecenia - wtedy wokół Siedziby powstaje miasto.
const DOOR_LOCKED_TEXT: String = "Locked. Take a job at the computer first"
const GATE_LOCKED_TEXT: String = "Gate's locked. Take a job at the computer first"

## Schody: stopnie z modelu tylko widać, chodzi się po rampach [od, do, szerokość w poprzek].
const STAIRS: Array = [
	["Schody_bieg_1", Vector3(1.15, 0.0, 9.5), Vector3(1.15, 2.2, 12.58), 1.5],
	["Schody_bieg_2", Vector3(1.62, 2.2, 13.33), Vector3(4.7, 4.4, 13.33), 1.5],
	# Schody pożarowe (tools/blender/hq_v13_stairs.py): z podwórka na dach biura i dalej na dach hali.
	["Pozarowe_A1", Vector3(1.475, 0.0, 16.08), Vector3(1.475, 2.885, 19.88), 0.85],
	["Pozarowe_L1", Vector3(1.05, 2.885, 20.68), Vector3(1.05, 2.885, 19.88), 1.7],
	["Pozarowe_A2", Vector3(0.625, 2.885, 19.88), Vector3(0.625, 5.77, 16.08), 0.85],
	["Pozarowe_L2", Vector3(0.2, 5.77, 15.68), Vector3(2.9, 5.77, 15.68), 0.8],
	["Pozarowe_S", Vector3(2.9, 5.77, 15.68), Vector3(3.9, 5.25, 15.68), 0.6],
	["Pozarowe_B", Vector3(4.3, 5.25, 15.48), Vector3(9.3, 9.15, 15.48), 0.8],
	["Pozarowe_LB", Vector3(9.7, 9.15, 15.88), Vector3(9.7, 9.15, 14.68), 0.8],
]
## Biegi pełne aż do podłogi: pod rampą jest twardy klin (nie da się wejść "w schody").
const SOLID_STAIRS: Array[String] = ["Schody_bieg_1", "Schody_bieg_2"]
const STAIR_PARTS: Array[String] = ["Schody_bieg_1", "Schody_bieg_2", "Schody_nosy_bhp"]
## Schody pożarowe: stopnie, policzki i ramy podestów bez kolizji - chodzi się po rampach z STAIRS,
## (też płaskie na podestach), a twarde zostają tylko poręcze (żeby nie spaść).
const STAIR_PREFIX: String = "Schody_pozarowe_"
const STAIR_NO_COLLISION: Array[String] = ["_stopnie", "_policzki", "_rama", "_blacha"]
## Lampy i instalacje: drobiazgi (druciane kosze, przewody, żarówki, obejmy, śruby) bez kolizji.
const DETAIL_PREFIXES: Array[String] = ["Lampa_", "Instalacja_", "Plac_"]
const DETAIL_NO_COLLISION: Array[String] = ["_wnetrze", "_osprzet", "_oprawka", "_zarowka", "_metal", "_brass", "_dark", "_green", "_orange",
		"_zinc", "_farba_zolta", "_trawnik"]


## Czy siatka budynku o tej nazwie jest twarda (schody mają rampy, drobiazgi nic).
static func has_collision(part: String) -> bool:
	if part in STAIR_PARTS:
		return false
	if part.begins_with(STAIR_PREFIX) and STAIR_NO_COLLISION.any(func(suffix: String) -> bool: return part.ends_with(suffix)):
		return false
	return not (DETAIL_PREFIXES.any(func(prefix: String) -> bool: return part.begins_with(prefix))
			and DETAIL_NO_COLLISION.any(func(suffix: String) -> bool: return part.ends_with(suffix)))


## Śruby, klamki, obejmy, druciane kosze lamp i rzeczy płasko na ziemi: ich cienia nie widać, a każda taka
## siatka była rysowana jeszcze raz w obu warstwach cienia słońca i po razie na każdą stronę lampy z cieniem.
const NO_SHADOW: Array[String] = ["_sruby", "_detale", "_klamki", "_mocowania", "_laczenia", "_uszczelki", "_noski_stopnie"]
const NO_SHADOW_PARTS: Array[String] = ["Sruby_", "Listwy_", "Pasy_", "Progi", "Podloga_", "Podjazd_", "Plac_Nawierzchnia_"]


static func casts_shadow(part: String) -> bool:
	if NO_SHADOW.any(func(suffix: String) -> bool: return part.ends_with(suffix)) \
			or NO_SHADOW_PARTS.any(func(prefix: String) -> bool: return part.begins_with(prefix)):
		return false
	return part.begins_with("Plac_") or not (DETAIL_PREFIXES.any(func(prefix: String) -> bool: return part.begins_with(prefix))
			and DETAIL_NO_COLLISION.any(func(suffix: String) -> bool: return part.ends_with(suffix)))


## Oprócz ścian ("..._sciana_...") te siatki też zasłaniają to, co za nimi (Occluders).
const OCCLUDING: Array[String] = ["Antresola_strop", "Dach_hala_L", "Dach_hala_P", "Dach_magazyn", "Dach_zaplecze"]

## Lampy z modelu: świecąca część nazywa się "<prefiks>..._zarowka" i pod nią wisi światło.
## range / energy: zasięg i moc, glow: jak mocno świeci sama żarówka albo szkło,
## spot: kierunek i kąt stożka (klosz na wysięgniku) - bez niego lampa świeci dookoła, shadow: cienie.
const LAMPS: Dictionary = {
	"Lampa_hala_": {"range": 15.0, "energy": 3.2, "glow": 3.0, "shadow": true},
	"Lampa_antresola_": {"range": 8.0, "energy": 1.5, "glow": 3.0},
	"Lampa_podstrop_": {"range": 6.5, "energy": 1.1, "glow": 1.8},
	"Lampa_magazyn_": {"range": 9.0, "energy": 1.7, "glow": 3.0},
	"Lampa_pokoj_": {"range": 9.0, "energy": 1.6, "glow": 3.0},
	"Lampa_biuro_1": {"range": 9.0, "energy": 1.7, "glow": 1.5},
	"Lampa_biuro_": {"glow": 1.5},  # mniejsze kule tylko się świecą, światło daje największa
	"Lampa_wysiegnik_": {"range": 9.0, "energy": 5.0, "glow": 3.0, "spot": Vector3(0.12, -1, 0), "angle": 62.0, "shadow": true},
	"Lampa_maszt_": {"range": 4.0, "energy": 1.3, "glow": 3.0, "spot": Vector3(0.6, -1, 0), "angle": 55.0},
	"Lampa_plac_": {"range": 9.0, "energy": 4.5, "glow": 3.0, "spot": Vector3(0.25, -1, -0.15), "angle": 62.0},
	"Lampa_zewn_": {"range": 4.5, "energy": 1.0, "glow": 1.8},
}
## Żółte, ciepłe światło lamp (jak stare żarówki sodowe/żarowe) i kolor świecącej oprawy.
const LAMP_COLOR: Color = Color(1.0, 0.74, 0.34)
const LAMP_GLOW: Color = Color(1.0, 0.8, 0.42)
const FLICKER_MIN: float = 3.0
const FLICKER_MAX: float = 7.0
const FLICKER_OFF: float = 0.5

## Lampy: [światło, świecąca siatka] - do mrugania.
var _lamps: Array = []
var _off_material: StandardMaterial3D
var world: WorldGenerator
var _gate: Door
var _front_door: Door   ## z biura na podwórko
## Dźwięki otoczenia (wiatr, ptaki, liście, miasto, świetlówki, trzaski hali) - Ambience.
var ambience: Ambience


func _ready() -> void:
	var layout := get_node_or_null("Layout") as Node3D
	if layout == null:
		layout = Node3D.new()
		layout.name = "Layout"
		add_child(layout)
	_setup_runtime(layout)
	_tune_rendering()
	# Przed super(): sam host zgłasza gotowość już tam. Odroczone, bo sprzęt powstaje w super().
	Net.all_ready.connect(func() -> void:
		_restore_kit.call_deferred()
		Company.server_late_promotion.call_deferred(), CONNECT_ONE_SHOT)
	if not multiplayer.is_server():
		Company.bankrupt = false  # stan poprzedniej firmy; aktualny zaraz przyśle host
	Company.changed.connect(_check_bankrupt)  # też stan z zapisu i od hosta
	Company.day_started.connect(func(paid: int) -> void: _loan_screen("night", paid))
	Company.loan_paid_off.connect(func() -> void: _loan_screen("won"))
	Company.ranked_up.connect(_on_ranked_up)
	Company.deed_done.connect(_on_deed)
	super()
	_check_bankrupt.call_deferred()
	var gear: GearWorld = GearWorld.of(get_tree())
	gear.home = ShopRoom.OURS
	gear.at_home = _at_hq
	BuildWorld.of(get_tree()).at_home = _at_hq
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_restore_kit.call_deferred()
		Company.server_late_promotion.call_deferred()
	if multiplayer.is_server():
		_schedule_flicker()


func _check_bankrupt() -> void:
	if Company.bankrupt and is_inside_tree() and get_tree().get_first_node_in_group("loan_screen") == null:
		_loan_screen("bankrupt")


## Awans: kartka od szefa, ale dopiero gdy gracz zamknie podsumowanie i pisma. Kolejny awans w tym czasie dokłada się do niej.
var _promotion: Array = []


func _on_ranked_up(from: int, to: int, bonus: int) -> void:
	var waiting: bool = not _promotion.is_empty()
	_promotion = [mini(from, _promotion[0]), to, bonus + int(_promotion[2])] if waiting else [from, to, bonus]
	if not waiting:
		_show_cards()


## Wyczyn: osobna kartka, po awansie.
var _deeds: Array[String] = []


func _on_deed(id: String) -> void:
	_deeds.append(id)
	if _deeds.size() == 1:
		_show_cards()


## Gracz ma coś otwartego albo gra w minigierkę - kartka od szefa poczeka.
func _busy() -> bool:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	return Settings.menu_open or (me != null and me.minigame != null) \
			or ["summary", "loan_screen", "rank_screen"].any(func(g: String) -> bool: return get_tree().get_first_node_in_group(g) != null)


func _show_cards() -> void:
	while is_inside_tree() and _busy():
		await get_tree().create_timer(0.3).timeout
	if not is_inside_tree() or (_promotion.is_empty() and _deeds.is_empty()):
		return
	var screen := RankScreen.new()
	if _promotion.is_empty():
		screen.deeds = _deeds.duplicate()
		_deeds.clear()
	else:
		screen.from = _promotion[0]
		screen.to = _promotion[1]
		screen.bonus = _promotion[2]
		_promotion = []
	add_child(screen)


func _loan_screen(kind: String, paid: int = 0) -> void:
	var pc := get_node_or_null("Computer") as JobComputer
	if pc != null:
		pc.close_screen()
	var screen := LoanScreen.new()
	screen.kind = kind
	screen.paid = paid
	add_child(screen)


## Host: kupiony sprzęt z zapisu firmy i meble z trybu kreatywnego wracają do Siedziby.
func _restore_kit() -> void:
	if multiplayer.is_server():
		BuildWorld.of(get_tree()).server_restore(Company.furniture)
		GearWorld.of(get_tree()).server_restore(Company.kit)


## To, co w scenie zapisać się nie da: drzwi, kolizja budynku z siatki, światła, komputer.
func _setup_runtime(layout: Node3D) -> void:
	var building := layout.find_child("HQBuilding", true, false) as Node3D
	if building == null:
		building = (load(BUILDING_MODEL) as PackedScene).instantiate()
		building.name = "HQBuilding"
		layout.add_child(building)
	var gate: Door = null
	var doors := Node3D.new()
	doors.name = "Doors"  # stałe nazwy - ta sama ścieżka RPC u wszystkich
	layout.add_child(doors)
	for door_name: String in DOORS:
		var wing := building.find_child(door_name, true, false) as Node3D
		if wing != null:
			var made: Door = _make_door(doors, wing, DOORS[door_name])
			if door_name == "Drzwi_biuro_front":
				_dress_front_door(made, wing)
	var gate_wing := building.find_child(GATE_NODE, true, false) as Node3D
	if gate_wing != null:
		gate = _make_gate(doors, gate_wing)
		gate.locked_reason = GATE_LOCKED_TEXT
	_gate = gate
	_front_door = doors.get_node_or_null("BiuroFront") as Door
	if _front_door != null:
		_front_door.locked_reason = DOOR_LOCKED_TEXT

	# Kolizja = siatka budynku (drzwi są już osobnymi skrzydłami), schody jako rampy.
	for node: Node in building.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		# Szyby i bryły modelu mają ścianki tylko z zewnątrz - cień z obu stron, żeby słońce
		# nie przebijało do środka.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if casts_shadow(mi.name) \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if has_collision(mi.name):
			ItemShapes.collide_hq(mi)
	var walls: Array[MeshInstance3D] = []
	for node: Node in building.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).contains("_sciana_") or String(node.name) in OCCLUDING:
			walls.append(node as MeshInstance3D)
	Occluders.add_meshes(building as Node3D, walls)
	_build_stair_ramps(layout)
	_build_lamps(layout, building)
	_build_ambience()

	var monitor := layout.find_child("PCMonitor", true, false) as Node3D
	if monitor != null:
		# Komputer ze zleceniami w monitorze (E = usiądź). Stała nazwa = ta sama ścieżka RPC u wszystkich.
		var pc := JobComputer.new()
		pc.name = "Computer"
		add_child(pc)
		pc.global_transform = monitor.global_transform
		if monitor.has_meta("screen_size"):
			# Ekran zmierzony na modelu (np. zestaw PC z klawiaturą - ekran nie jest środkiem obrysu).
			pc.setup(monitor.get_meta("screen_size"), monitor.get_meta("screen_center"))
		else:
			var m: Vector3 = monitor.get_meta("size", Vector3.ZERO)
			if m == Vector3.ZERO:
				m = _mesh_aabb(monitor, monitor).size
			pc.setup(Vector2(m.x * 0.86, m.y * 0.56), Vector3(0.0, m.y * 0.6, m.z * 0.5 - 0.035))
		pc.gate = gate
		pc.front_door = _front_door
		pc.inside_check = _is_inside_hq
		# Po przyjęciu zlecenia wokół Siedziby powstaje losowe miasto (to samo u wszystkich).
		pc.state_changed.connect(func() -> void: _on_job_state(pc))

	_setup_workbench(layout)
	_setup_forklift(layout)
	var shop := ShopRoom.new()  # pokój z bojlerem: meble i dekoracje sklepu
	shop.name = "ShopRoom"
	add_child(shop)
	var staff := StaffRoom.new()  # piętro: szatnia, aneks, sypialnia ekipy
	staff.name = "StaffRoom"  # stała nazwa: są w nim drzwi (RPC)
	add_child(staff)
	_company_signs(building as Node3D)
	for room: Array in [[OfficeRoom.new(), "OfficeRoom"], [BathRoom.new(), "BathRoom"], [GarageRoom.new(), "GarageRoom"]]:
		(room[0] as Node).name = room[1]  # stałe nazwy: są w nich rzeczy do noszenia i na E (RPC)
		add_child(room[0])
	if multiplayer.is_server():
		var rest := Timer.new()
		rest.wait_time = 2.0
		rest.autostart = true
		rest.timeout.connect(func() -> void: RoomDecor.calm(get_tree()))
		add_child(rest)
	var rack := GearRack.new()  # i towar na nich
	rack.name = "GearRack"
	add_child(rack)
	add_child(HQFence.new())  # murek wokół działki - stoi też wtedy, gdy nie ma miasta


## Wózek widłowy: w makiecie (Layout/Yard/Forklift) stoi nieruchomy model - tu zamieniamy go
## na jeżdżący wózek w tym samym miejscu i skali. Makieta zostaje w scenie, żeby w edytorze
## dało się przestawić miejsce postoju. Stała nazwa = ta sama ścieżka RPC u wszystkich.
func _setup_forklift(layout: Node3D) -> void:
	var stand := layout.find_child("Forklift", true, false) as Node3D
	if stand == null:
		return
	var model := stand.get_node_or_null("Model") as Node3D
	var xf: Transform3D = stand.global_transform
	stand.get_parent().remove_child(stand)  # od razu bez kolizji makiety
	stand.queue_free()
	var fk := Forklift.new()
	fk.name = "Forklift"
	if model != null:
		fk.model_scale = model.scale.x
	# Model w makiecie ma widły w stronę -X, wózek - w stronę +Z.
	var park := Transform3D(xf.basis.orthonormalized() * Basis(Vector3.UP, -PI * 0.5), xf.origin + Vector3.UP * 0.05)
	fk.transform = global_transform.affine_inverse() * park
	add_child(fk)


## Podjazd przed halą (przodem do hali), gdyby w scenie zabrakło węzła VanDriveway - np. gdy
## edytor nadpisze hq.tscn starszą wersją.
const VAN_DRIVEWAY: Transform3D = Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)),
		Vector3(-4.2, 0.3, 7.455))


## Koniec zlecenia: auto i wózek zostawione w mieście wracają przed Siedzibę (host; pozycję
## dostaną klienci). Van staje na podjeździe (węzeł VanDriveway) z zamkniętą paką, wózek na
## swoim miejscu z makiety.
func _park_vehicles() -> void:
	if not multiplayer.is_server():
		return
	var van := get_node_or_null("Van") as Van
	if van != null and not _at_hq(van.global_position):
		var spot := get_node_or_null("VanDriveway") as Node3D
		var gear: GearWorld = GearWorld.of(get_tree())
		var aboard: Dictionary = {}  # sprzęt i meble z listy na pace wracają razem z autem
		for n: Node in gear.get_children() + BuildWorld.of(get_tree()).get_children():
			if n is Grabbable and (n as Grabbable)._cargo_van == van and (n as Grabbable).holder_count == 0:
				aboard[n] = van.global_transform.affine_inverse() * (n as Grabbable).global_transform
		van.server_park(spot.global_transform if spot != null else global_transform * VAN_DRIVEWAY)
		for it: Grabbable in aboard:
			it.global_transform = van.global_transform * (aboard[it] as Transform3D)
			it.linear_velocity = Vector3.ZERO
			it.angular_velocity = Vector3.ZERO
	var fk := get_node_or_null("Forklift") as Forklift
	if fk != null and not _at_hq(fk.global_position):
		fk.server_park(fk._start_transform)


## Na działce Siedziby (hala, podjazd, plac) - nie w mieście.
func _at_hq(p: Vector3) -> bool:
	return WorldGenerator.HQ_RECT.grow(1.0).has_point(Vector2(p.x, p.z))
## Stół warsztatowy (węzeł "Workbench" w scenie Layout): E = ulepszanie auta.
## Działa tylko między zleceniami i gdy auto stoi w Siedzibie.
func _setup_workbench(layout: Node3D) -> void:
	var table := layout.find_child("Workbench", true, false) as Node3D
	var van := get_node_or_null("Van") as Van
	if table == null or van == null:
		return
	var shape := table.find_child("Shape", false, false) as CollisionShape3D
	var use_box := AABB(Vector3(-0.8, 0.0, -0.5), Vector3(1.6, 1.0, 1.0))
	if shape != null and shape.shape is BoxShape3D:
		var size: Vector3 = (shape.shape as BoxShape3D).size + Vector3.ONE * 0.12  # promień E trafia najpierw w strefę
		use_box = AABB(shape.position - size * 0.5, size)
	var bench := Workbench.new()
	bench.name = "Workbench"  # stała nazwa = ta sama ścieżka RPC u wszystkich
	add_child(bench)
	bench.global_transform = table.global_transform
	bench.van = van
	var pc := get_node_or_null("Computer") as JobComputer
	bench.blocker_check = func() -> String:
		if pc != null and pc.accepted_job != "":
			return "closed while you're out driving" if pc.is_free_roam() else "closed during a job"
		if not _at_hq(van.global_position):
			return "drive a car up to HQ"
		return ""
	bench.setup(use_box)


# --- Drzwi i brama -----------------------------------------------------------------------

## Drzwi z modelu: zawias na krawędzi skrzydła dalej od klamki, otwierają się w stronę `swing_to`.
func _make_door(parent: Node3D, wing: Node3D, swing_to: Vector3) -> Door:
	var box: AABB = _mesh_aabb(wing, self)
	var along_x: bool = box.size.x > box.size.z
	var handle := wing.find_child("*klamki*", false, false) as Node3D
	var handle_c: Vector3 = _mesh_aabb(handle, self).get_center() if handle != null else box.get_center()
	var hinge: Vector3 = box.get_center()
	hinge.y = box.position.y
	var axis: int = 0 if along_x else 2
	# Zawias na końcu skrzydła przeciwnym do klamki.
	hinge[axis] = box.end[axis] if handle_c[axis] < box.get_center()[axis] else box.position[axis]
	var door := Door.new()
	door.name = String(wing.name).trim_prefix("Drzwi_").to_pascal_case()
	door.position = hinge
	# Kierunek skrzydła od zawiasu, po obrocie o +90° wokół Y: (x, z) -> (z, -x).
	var d := Vector3.ZERO
	d[axis] = signf(box.get_center()[axis] - hinge[axis])
	var turned := Vector3(d.z, 0.0, -d.x)
	door.open_rotation = Vector3(0.0, DOOR_SWING * signf(turned.dot(swing_to)), 0.0)
	door.sound_open = load(DOOR_SOUND_OPEN) as AudioStream
	door.sound_close = load(DOOR_SOUND_CLOSE) as AudioStream
	parent.add_child(door)
	door.adopt_wing(wing)
	return door


## Brama rolowana: skrzydło wjeżdża w ścianę nad otworem. Otwartej nie da się dosięgnąć,
## więc przy otworze są przełączniki (w środku i na zewnątrz).
func _make_gate(parent: Node3D, wing: Node3D) -> Door:
	var box: AABB = _mesh_aabb(wing, self)
	var gate := Door.new()
	gate.name = "GarageDoor"
	gate.position = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	gate.open_rotation = Vector3.ZERO
	gate.open_offset = Vector3(0.0, GATE_LIFT, 0.0)
	# Ruch zgrany z dźwiękiem: równy turkot ~1,15 s, potem stuknięcie zatrzymania (szczyt ~1,25 s).
	gate.duration = 1.25
	gate.transition = Tween.TRANS_SINE
	gate.sound = load(GATE_SOUND) as AudioStream
	gate.sound_offset = Vector3(0.0, box.size.y * 0.5, 0.0)
	gate.label_closed = "Open the gate"
	gate.label_open = "Close the gate"
	parent.add_child(gate)
	gate.adopt_wing(wing)
	# Przełączniki: na ścianie obok otworu, od środka hali i od podjazdu.
	var switch_z: float = box.position.z - 0.45
	_gate_switch(parent, gate, "GateSwitchInside", Vector3(0.4, 1.35, switch_z), 1.0)
	_gate_switch(parent, gate, "GateSwitchOutside", Vector3(0.0, 1.35, switch_z), -1.0)
	return gate


## wall_point: środek kasety na licu ściany, facing: +1 = przodem w głąb hali (+X), -1 = na podjazd.
func _gate_switch(parent: Node3D, gate: Door, switch_name: String, wall_point: Vector3, facing: float) -> void:
	var sw := DoorSwitch.new()
	sw.name = switch_name
	sw.door = gate
	sw.position = wall_point
	sw.rotation.y = facing * PI * 0.5
	parent.add_child(sw)


# --- Schody --------------------------------------------------------------------------------

## Niewidoczne rampy wzdłuż biegów schodów (nosy stopni) - po stopniach postać by nie weszła.
func _build_stair_ramps(layout: Node3D) -> void:
	var ramps := StaticBody3D.new()
	ramps.name = "StairRamps"
	ramps.collision_layer = 1
	ramps.collision_mask = 0
	ramps.add_to_group(Player.STAIRS_GROUP)
	layout.add_child(ramps)
	for stair: Array in STAIRS:
		var a: Vector3 = stair[1]
		var b: Vector3 = stair[2]
		var run: Vector3 = b - a
		var shape := CollisionShape3D.new()
		shape.name = String(stair[0])
		var box := BoxShape3D.new()
		var thick: float = 0.1
		box.size = Vector3(stair[3], thick, run.length())
		shape.shape = box
		# Lokalna oś Z wzdłuż biegu, Y prostopadle do rampy (w górę).
		var forward: Vector3 = run.normalized()
		var side: Vector3 = Vector3.UP.cross(forward).normalized()
		var up: Vector3 = forward.cross(side).normalized()
		shape.transform = Transform3D(Basis(side, up, forward), (a + b) * 0.5 - up * thick * 0.5)
		ramps.add_child(shape)
		if stair[0] in SOLID_STAIRS:
			# Klin od podłogi do rampy, 5 cm pod jej powierzchnią, żeby stopa nie zahaczała o łączenie.
			var points := PackedVector3Array()
			for s: float in [-0.5, 0.5]:
				var edge: Vector3 = side * s * float(stair[3])
				for p: Vector3 in [a, b]:
					points.append(Vector3(p.x, 0.0, p.z) + edge)
					points.append(Vector3(p.x, maxf(p.y - 0.05, 0.0), p.z) + edge)
			var wedge := CollisionShape3D.new()
			wedge.name = String(stair[0]) + "_klin"
			var hull := ConvexPolygonShape3D.new()
			hull.points = points
			wedge.shape = hull
			ramps.add_child(wedge)


# --- Światła -------------------------------------------------------------------------------

## Pod żarówką każdej lampy z modelu wisi światło (opis lamp: LAMPS).
func _build_lamps(layout: Node3D, building: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Lamps"
	layout.add_child(root)
	_lamps.clear()
	for node: Node in building.find_children("Lampa_*_zarowka", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var lamp_name := String(mi.name)
		for prefix: String in LAMPS:
			if not lamp_name.begins_with(prefix):
				continue
			var spec: Dictionary = LAMPS[prefix]
			mi.material_override = _lamp_glow_material(spec["glow"])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # żarówka nie zasłania własnego światła
			if spec.has("energy"):
				var light: Light3D = _make_lamp_light(spec)
				var box: AABB = _mesh_aabb(mi, self)
				light.name = lamp_name.trim_prefix("Lampa_").trim_suffix("_zarowka").to_pascal_case()
				light.position = Vector3(box.get_center().x, box.position.y - (0.05 if spec.has("spot") else 0.3), box.get_center().z)
				root.add_child(light)
				_lamps.append([light, mi])
			break


func _build_ambience() -> void:
	ambience = Ambience.new()
	ambience.name = "Ambience"
	ambience.indoor_check = _is_inside_hq
	var buzzing: Array[Vector3] = []
	for entry: Array in _lamps:
		var at: Vector3 = (entry[0] as Node3D).global_position
		if _is_inside_hq(at):  # świetlówki w środku brzęczą, latarnie na dworze nie
			buzzing.append(at)
	ambience.lamp_points = buzzing
	add_child(ambience)


func _make_lamp_light(spec: Dictionary) -> Light3D:
	var light: Light3D
	if spec.has("spot"):
		var cone := SpotLight3D.new()
		cone.spot_range = spec["range"]
		cone.spot_angle = spec["angle"]
		cone.spot_angle_attenuation = 0.7
		cone.basis = Basis.looking_at(spec["spot"], Vector3.BACK)
		light = cone
	else:
		var bulb := OmniLight3D.new()
		bulb.omni_range = spec["range"]
		light = bulb
	light.light_energy = spec["energy"]
	light.light_color = LAMP_COLOR
	light.shadow_enabled = spec.get("shadow", false)
	return light


var _glow_materials: Dictionary = {}


## Świecąca żółta żarówka albo szkło; energia > 1 łapie poświatę (glow).
func _lamp_glow_material(energy: float) -> StandardMaterial3D:
	if not _glow_materials.has(energy):
		var material := StandardMaterial3D.new()
		material.albedo_color = LAMP_GLOW
		material.emission_enabled = true
		material.emission = LAMP_GLOW
		material.emission_energy_multiplier = energy
		_glow_materials[energy] = material
	return _glow_materials[energy]


# --- Mruganie lamp --------------------------------------------------------------
# Host co losowe 3-7 s gasi jedną losową lampę na 0,5 s i rozsyła to graczom,
# więc wszyscy widzą to samo.

func _schedule_flicker() -> void:
	get_tree().create_timer(randf_range(FLICKER_MIN, FLICKER_MAX)).timeout.connect(_flicker_random)


func _flicker_random() -> void:
	if _lamps.is_empty():
		return
	var index: int = randi() % _lamps.size()
	_rpc_flicker(index)
	for id in Net.ready_peers:
		if id != multiplayer.get_unique_id():
			_rpc_flicker.rpc_id(id, index)
	_schedule_flicker()


@rpc("authority", "call_remote", "reliable")
func _rpc_flicker(index: int) -> void:
	if index < 0 or index >= _lamps.size():
		return
	var light: Light3D = _lamps[index][0]
	var fixture := _lamps[index][1] as MeshInstance3D
	light.visible = false
	if ambience != null:
		ambience.play_at("lamp_flicker", light.global_position, -4.0, 3.0, 30.0)
	if _off_material == null:
		_off_material = _flat(Color(0.55, 0.53, 0.5))  # zgaszona lampa
	var on_material: Material = fixture.material_override if fixture != null else null
	if fixture != null:
		fixture.material_override = _off_material
	get_tree().create_timer(FLICKER_OFF).timeout.connect(_lamp_back.bind(index, on_material))


## Osobna metoda, nie lambda: po wyjściu z gry w trakcie mrugnięcia po prostu nie zostanie wywołana.
func _lamp_back(index: int, on_material: Material) -> void:
	if index >= _lamps.size():
		return
	(_lamps[index][0] as Light3D).visible = true
	var fixture := _lamps[index][1] as MeshInstance3D
	if fixture != null:
		fixture.material_override = on_material


# --- Gra -----------------------------------------------------------------------------------

## Cienie bez marnowania: patrz RenderTuning.
func _tune_rendering() -> void:
	RenderTuning.tune_sun(get_node_or_null("Sun") as DirectionalLight3D)
	for light in find_children("*", "Light3D", true, false):
		if light is OmniLight3D or light is SpotLight3D:
			RenderTuning.tune_lamp(light)
	_light_rooms()
	var solid: Array[MeshInstance3D] = []   # ściany, dachy i meble: jeden wspólny cień
	var single: Dictionary = {}             # co się rusza samo (sprzęt z minigier), ma cień z jednej bryły na siatkę
	var doors: Dictionary = {}              # drzwi też, ale należą do obu pokojów
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var up: Node = node.get_parent()
		while up != self and not _moves(up):
			up = up.get_parent()
		if up == self:
			solid.append(node as MeshInstance3D)
		elif up is Door:
			if not doors.has(up):
				doors[up] = [] as Array[MeshInstance3D]
			doors[up].append(node as MeshInstance3D)
		elif not (up is RigidBody3D or up is CharacterBody3D or up is GearRack) and (node as MeshInstance3D).mesh != null and (node as MeshInstance3D).mesh.get_surface_count() > 1:
			single[node] = [node] as Array[MeshInstance3D]
	LampGate.add_walls(self, RenderTuning.merge_shadow(self, solid, RenderTuning.SHADE_FROM, LampGate.room_layer))
	RenderTuning.merge_shadows(single, 0.1, LampGate.room_layer)
	RenderTuning.merge_shadows(doors, 0.1)
	var inside: AABB = ROOMS[0]
	for room: AABB in ROOMS:
		inside = inside.merge(room)
	RenderTuning.mark_interior(self, inside)
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var part: String = node.name
		if part.begins_with("Lampa_maszt_") or part.begins_with("Lampa_plac_") or part.begins_with("Lampa_wysiegnik_"):
			RenderTuning.set_range(node as MeshInstance3D, 180.0)   # świecą na dworze
		elif part.begins_with("Instalacja_") or not casts_shadow(part):
			RenderTuning.set_range(node as MeshInstance3D, 60.0)    # jedna siatka na cały budynek, ale same drobiazgi
	RenderTuning.limit_range(self, inside)
	RenderTuning.join(self, solid, _join_cell)
	(get_node("GearRack") as GearRack).join_goods()
	if not RenderTuning.no_picture():
		var gate := LampGate.new()
		add_child(gate)
		gate.look_around(find_child("Lamps", true, false))
	var sort := Timer.new()
	sort.wait_time = 0.5
	sort.autostart = true
	sort.timeout.connect(_sort_items)
	add_child(sort)


## Wspólne siatki: osobno w każdym pokoju, a na dworze co 24 m.
static func _join_cell(at: Vector3) -> Variant:
	var room: int = LampGate.room_at(at)
	return room if room != 1 else Vector2i(floori(at.x / 24.0), floori(at.z / 24.0))


## Rzeczy w Siedzibie należą do pokoju, w którym leżą.
func _sort_items() -> void:
	for it: Grabbable in get_tree().get_nodes_in_group("grabbables"):
		it.set_shade_room(LampGate.room_at(it.global_position))


## Czy to, co pod tym węzłem, rusza się osobno.
static func _moves(node: Node) -> bool:
	return node is Door or node is RigidBody3D or node is CharacterBody3D or node is GearRack or node is MiniGame or node is HqGadget \
			or node is HoopContest or node is HoopRim or node is TrophyShelf or node is DoorSwitch or node.has_meta("moves")


## Szyldy firmy "2 Guys 1 Couch" (tools/furniture/hq.py, grafika: tools/textures/firma.py): nad bramą, na dachu i przy bramie.
## Stare tablice z modelu budynku chowają się pod nimi.
const SIGNS: Array = [["szyld_front", Vector3(-0.005, 4.62, 7.58)], ["szyld_dach", Vector3(0.2, 11.72, 8.38)], ["szyld_tabliczka", Vector3(-0.005, 2.58, 11.48)]]
const OLD_SIGNS: Array[String] = ["Szyld", "Szyld_tlo", "Maszt_tablica", "Maszt_rama"]


func _company_signs(building: Node3D) -> void:
	for old: String in OLD_SIGNS:
		var mi := building.find_child(old, true, false) as MeshInstance3D
		if mi != null:
			mi.visible = false
	for sign_: Array in SIGNS:
		var node: Node3D = (load("res://assets/models/siedziba/%s.glb" % sign_[0]) as PackedScene).instantiate()
		node.name = String(sign_[0]).to_pascal_case()
		node.position = sign_[1]
		node.rotation.y = -PI / 2   # przodem do ulicy (-X)
		if sign_[0] == "szyld_front":
			node.scale.x = 1.002   # boki 5 mm za obróbkę daszka: równo z nią mrugały
		add_child(node)


## Skrzydło z modelu budynku to gładka płyta: zawias i kolizja zostają po nim, a widać drzwi z tools/furniture/hq.py.
func _dress_front_door(door: Door, wing: Node3D) -> void:
	var c: Vector3 = _mesh_aabb(wing, self).get_center()
	for mi: Node in wing.find_children("*", "MeshInstance3D", true, false):
		mi.queue_free()
		(mi as Node3D).visible = false
	if wing is MeshInstance3D:
		(wing as MeshInstance3D).mesh = null
	var leaf: Node3D = (load("res://assets/models/siedziba/drzwi_biuro.glb") as PackedScene).instantiate()
	leaf.name = "Skrzydlo"
	door.panel.add_child(leaf)
	leaf.global_transform = global_transform * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(c.x, 0.012, c.z))   # przodem na podwórko (-X)


## Lampy sufitowe w pokojach rzucają cienie, a każdy pokój ma własne światło otoczenia zamiast nieba (jak domy ze zleceń).
const LIT_ROOMS: Dictionary = {
	"Biuro": AABB(Vector3(2.95, 0.0, 14.48), Vector3(5.9, 5.0, 5.6)),
	"Lazienka": AABB(Vector3(9.25, 0.0, 12.48), Vector3(4.35, 5.0, 4.4)),
	"Sklep": AABB(Vector3(9.8, 0.0, 5.48), Vector3(3.8, 6.0, 6.6)),
	"Szatnia": AABB(Vector3(5.1, 4.4, 9.68), Vector3(4.3, 4.6, 4.4)),
	"Sypialnia": AABB(Vector3(5.1, 4.4, 4.68), Vector3(4.3, 4.6, 4.6)),
	"Warsztat": AABB(Vector3(4.9, 0.0, 4.68), Vector3(4.5, 4.0, 9.4)),
}


func _light_rooms() -> void:
	for room: String in LIT_ROOMS:
		var holder := Node3D.new()
		holder.name = "Swiatlo" + room
		add_child(holder)
		RenderTuning.add_room_light(holder, LIT_ROOMS[room])
	var lamps: Node = find_child("Lamps", true, false)
	for node: Node in lamps.get_children() if lamps != null else []:
		var lamp := node as OmniLight3D
		if lamp != null and not lamp.shadow_enabled and LIT_ROOMS.values().any(func(b: AABB) -> bool: return b.has_point(to_local(lamp.global_position))):
			RenderTuning.tune_house_lamp(lamp)


## Wnętrze Siedziby (hala, magazyn, pokój, zaplecze) - tu muszą być wszyscy, żeby zakończyć zlecenie.
func _is_inside_hq(p: Vector3) -> bool:
	for room: AABB in ROOMS:
		if room.has_point(p):
			return true
	return false


## Przyjęte zlecenie: miasto wokół Siedziby + przebieg zlecenia (JobSession "World/Job").
## Zakończone (accepted_job puste): miasto znika razem z meblami i ruchem ulicznym.
var _loading_job: bool = false


func _on_job_state(pc: JobComputer) -> void:
	if _gate != null:
		_gate.locked_reason = GATE_LOCKED_TEXT if pc.accepted_job == "" else ""
	if _front_door != null:
		_front_door.locked_reason = DOOR_LOCKED_TEXT if pc.accepted_job == "" else ""
	if pc.accepted_job == "":
		if world != null:
			if world.casino != null and world.casino.desk != null:
				world.casino.desk.server_leave_city()      # żetony wracają na konto
			_park_vehicles()
			var gear: GearWorld = GearWorld.of(get_tree())
			if gear != null and multiplayer.is_server():
				gear.server_cleanup(_at_hq)
				BuildWorld.of(get_tree()).server_cleanup(_at_hq)
			if multiplayer.is_server():
				RoomDecor.bring_home(get_tree(), _at_hq)
			_retire_world(world)
			world = null
			_casino_peers.clear()
			Night.end(self)
			if ambience != null:
				ambience.set_city(null)
			pc.session = null
			pc.heist = null
		return
	if world != null or pc.world_seed == 0 or _loading_job:
		return
	var free: bool = pc.is_free_roam()
	var job: Dictionary = {} if free else JobCatalog.get_job(pc.accepted_job)
	if job.is_empty() and not free:
		push_warning("No such job: %s" % pc.accepted_job)
		return
	# Generowanie miasta zatrzymuje grę na sekundę - najpierw ekran wczytywania (czekamy, aż się narysuje).
	_loading_job = true
	var bar := LoadingScreen.open("The City" if free else String(job["title"]))
	bar.set_step("Building the city")
	await bar.drawn()
	bar.set_progress(0.3)
	_loading_job = false
	if world != null or pc.accepted_job == "" or pc.world_seed == 0:
		bar.close()
		return
	job = {} if free else JobCatalog.for_crew(JobCatalog.get_job(pc.accepted_job), pc.crew_size)
	_drop_old_world()  # nazwa "World" musi być wolna dla nowego miasta
	HelmetCam.best = {}
	world = WorldGenerator.new()
	world.name = "World"
	world.job = job
	world.free_roam = free
	world.casino_open = not job.get("heist", false) and Company.is_open("rule:casino")
	add_child(world)
	world.generate(pc.world_seed)
	if world.casino != null:
		_casino_built()
	if job.get("heist", false):
		_start_heist(pc, job)
	elif not free:  # wolna jazda: bez przebiegu zlecenia (paska, czasu, mebli)
		_start_session(pc, job)
	if ambience != null:
		ambience.set_city(world)
	# Shadery miasta kompilujemy teraz, pod ekranem wczytywania, a nie w czasie jazdy (patrz ShaderWarmup).
	if ShaderWarmup.available():
		bar.set_progress(0.6)
		bar.set_step("Preparing graphics")
		await ShaderWarmup.run(world, world.city_rect())
	if is_instance_valid(bar):
		bar.close()


## Kasyno stoi u mnie. Każdy buduje miasto we własnym tempie, więc host wysyła stan kasy dopiero temu, kto się zgłosił,
## a zgłoszenia przyjmuje ten węzeł, bo jest zawsze.
var _casino_peers: Array[int] = []


func _casino_built() -> void:
	if not multiplayer.is_server():
		var here: CasinoHouse = world.casino
		while is_instance_valid(here) and is_inside_tree() and world != null and world.casino == here and here.bank.limit <= 0:
			_casino_here.rpc_id(1)      # powtarzamy, aż przyjdzie stan kasy
			await get_tree().create_timer(3.0).timeout
		return
	for peer: int in _casino_peers:
		world.casino.desk.server_welcome.call_deferred(peer)


@rpc("any_peer", "call_remote", "reliable")
func _casino_here() -> void:
	if not multiplayer.is_server():
		return
	var peer: int = multiplayer.get_remote_sender_id()
	if not peer in _casino_peers:
		_casino_peers.append(peer)
	if world != null and world.casino != null:
		world.casino.desk.server_welcome.call_deferred(peer)


## Stare miasto po zleceniu: najpierw tylko gaśnie (niewidoczne, bez fizyki i procesów), a znika
## chwilę później. Pakiety ruchu i pieszych wysłane przez drugą stronę tuż przed końcem zlecenia
## jeszcze lecą - gdyby "World" od razu zniknął, sypałyby się błędy "Node not found".
const WORLD_LINGER: float = 2.0
var _old_world: Node3D = null


func _retire_world(w: Node3D) -> void:
	_drop_old_world()
	_old_world = w
	Net.world_builders.clear()  # następne miasto może mieć to samo ziarno
	w.visible = false
	w.process_mode = Node.PROCESS_MODE_DISABLED  # fizyka zdjęta (disable_mode REMOVE)
	(w as WorldGenerator).go_silent()
	get_tree().create_timer(WORLD_LINGER).timeout.connect(_drop_if.bind(w.get_instance_id()))


## Numer, nie sam węzeł: miasto mogło już zniknąć, gdy powstało następne.
func _drop_if(id: int) -> void:
	if is_instance_valid(_old_world) and _old_world.get_instance_id() == id:
		_drop_old_world()


func _drop_old_world() -> void:
	if _old_world != null and is_instance_valid(_old_world):
		_old_world.name = "WorldOld"  # nowe miasto może powstać, zanim to zniknie - nazwa "World" wolna
		_old_world.queue_free()
	_old_world = null


## Nocna robota z darkwebu: ciemne miasto i HeistSession zamiast zwykłego zlecenia ("World/Job").
func _start_heist(pc: JobComputer, job: Dictionary) -> void:
	Night.begin(self, world)
	var heist := HeistSession.new()
	heist.name = "Job"
	heist.setup(job, world.pickup_house)
	var loot := LootTracker.new()
	loot.name = "Loot"
	loot.setup(world.pickup_house.loot)
	heist.add_child(loot)
	world.add_child(heist)
	pc.heist = heist


func _start_session(pc: JobComputer, job: Dictionary) -> void:
	var session := JobSession.new()
	session.name = "Job"
	var required: Array[Grabbable] = []
	for item: Grabbable in world.target_items:
		if item.required:
			required.append(item)
	session.setup(job, world.destination_house, required, world.second_house)
	# Lepkie ręce: łupy z domu klienta ("World/Job/Loot" - ta sama ścieżka u wszystkich).
	var loot := LootTracker.new()
	loot.name = "Loot"
	loot.setup(world.pickup_house.loot)
	session.add_child(loot)
	# Klient na miejscu (JobClient): ta sama ścieżka u wszystkich - "World/Job/Client".
	var client := JobClient.new()
	client.name = "Client"
	client.setup(job, world.pickup_house, world.destination_house)
	session.add_child(client)
	# Numery i zakłady szefa ("World/Job/Stunts").
	var stunts := StuntWatch.new()
	stunts.name = "Stunts"
	if not Company.is_learning():        # na pierwszym zleceniu wystarczy przewodnik
		stunts.setup(job, pc.crew_size)
	session.add_child(stunts)
	# Ekipa konkurencji, która może podjechać podbierać meble ("World/Job/Rivals").
	if not job.get("scrap", false):
		var rivals := RivalCrew.new()
		rivals.name = "Rivals"
		rivals.setup(world.pickup_house)
		session.add_child(rivals)
	# Telefon służbowy z fuchami ("World/Job/Calls").
	var calls := JobCalls.new()
	calls.name = "Calls"
	session.add_child(calls)
	# Seria za styl jazdy ("World/Job/Drive").
	var drive := DriveStyle.new()
	drive.name = "Drive"
	session.add_child(drive)
	# Zdarzenia w drodze ("World/Job/Road").
	var road := RoadEvents.new()
	road.name = "Road"
	session.add_child(road)
	# Trefny towar: radiowozy ("World/Job/Police").
	if job.get("contraband", false) or Company.heat > 0:      # po głośnej nocy drogówka patrzy na wasze busy
		var police := PoliceWatch.new()
		police.name = "Police"
		session.add_child(police)
	world.add_child(session)
	pc.session = session


# --- Pomocnicze ----------------------------------------------------------------------------

func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


func _mesh_aabb(root: Node3D, relative_to: Node) -> AABB:
	var result := AABB()
	var first: bool = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and not node.has_meta("skip_bounds"):
			var mi := node as MeshInstance3D
			var box: AABB = _transform_between(mi, relative_to) * mi.get_aabb()
			result = box if first else result.merge(box)
			first = false
		stack.append_array(node.get_children())
	return result


func _transform_between(node: Node3D, ancestor: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != ancestor and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
