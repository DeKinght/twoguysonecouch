class_name JobSession
extends Node
## Trwające zlecenie: odliczanie czasu i liczenie mebli dowiezionych do nowego domu
## oraz postawionych na swoich miejscach (kontury - JobHouse.update_guides).
##
## Tworzy go poziom (Siedziba) razem z miastem, jako dziecko "World" o nazwie "Job" - ta sama
## ścieżka u wszystkich (RPC). Host co 0,5 s liczy przedmioty w strefie dostawy (nikt ich
## nie trzyma) i rozsyła stan; klienci odliczają czas sami, host ich koryguje.
## Zlecenie kończy się przy komputerze (JobComputer) - tu jest tylko stan i rozliczenie.

signal status_changed

var job: Dictionary = {}
var time_left: float = 0.0
var delivered_count: int = 0
var total_count: int = 0
var delivered_value: float = 0.0
var placed_count: int = 0
var placed_value: float = 0.0

var _house: JobHouse
var _zone: Area3D
## Rozwód: drugi adres (jego rzeczy); przy zwykłym zleceniu null.
var _second: JobHouse
var _his: Dictionary = {}   ## węzły rzeczy, które jadą pod drugi adres
var _items: Array[Grabbable] = []
## Nazwy rzeczy z setup() - zniszczona rzecz to zwolniony obiekt, a notes nadal ją wypisuje.
var _item_names: PackedStringArray = []
var _item_nodes: PackedStringArray = []
var _poll: float = 0.0
## Złomowisko: węzeł rzeczy -> kto ją wrzucił do zgniatarki (peer).
var crushed: Dictionary = {}
## Tylko host: co się działo na zleceniu (do opinii klienta - ReviewWriter): nazwa -> liczba.
##   rival_stole, rival_beaten (RivalCrew), stolen, thief_scared (PedThief), peds_hit (bus potrącił przechodnia), police_fines (PoliceWatch).
var events: Dictionary = {}


func setup(job_data: Dictionary, destination: JobHouse, items: Array[Grabbable], second: JobHouse = null) -> void:
	job = job_data
	time_left = JobCatalog.time_limit(job)
	_house = destination
	_zone = destination.delivery_zone if destination != null else null
	_second = second
	for house: JobHouse in [_house, _second]:
		if house != null:
			house.take_deliveries()
	for it: Dictionary in job.get("items", []):
		if _second != null and int(it.get("side", 0)) == 1:
			_his[it["node"]] = true
	_items = items
	total_count = items.size()
	for item in items:
		_item_names.append(item.item_name)
		_item_nodes.append(String(item.name))


func _ready() -> void:
	add_to_group("job")


func is_scrap() -> bool:
	return job.get("scrap", false)


## Host (Crusher): rzecz poszła do zgniatarki. Zwraca, czy była na liście.
func server_crush(item: Grabbable) -> bool:
	var node: String = String(item.name)
	if not is_scrap() or not node in _item_nodes or crushed.has(node):
		return false
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_crushed(node, item.last_holder_id)
	else:
		_rpc_crushed.rpc(node, item.last_holder_id)
	_poll = 0.0
	return true


@rpc("authority", "call_local", "reliable")
func _rpc_crushed(node: String, peer: int) -> void:
	crushed[node] = peer


## Host: zapisuje wydarzenie (do opinii klienta).
func note(event: String, amount: int = 1) -> void:
	events[event] = int(events.get(event, 0)) + amount


## Host: zapisuje wydarzenie w trwającym zleceniu (jeśli jakieś trwa).
static func note_in(tree: SceneTree, event: String, amount: int = 1) -> void:
	var s := tree.get_first_node_in_group("job") as JobSession
	if s != null:
		s.note(event, amount)


func _physics_process(delta: float) -> void:
	time_left = maxf(0.0, time_left - delta)
	if not multiplayer.is_server():
		return
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.5
	_count()
	WorldGenerator.tell_crew(self, &"_rpc_status", [time_left, delivered_count, total_count, delivered_value, placed_count, placed_value], false)
	status_changed.emit()


## Dowiezione = leży w nowym domu i nikt go nie trzyma. Zniszczone przedmioty znikają.
func _count() -> void:
	delivered_count = 0
	delivered_value = 0.0
	if is_scrap():  # liczy się tylko to, co zgniecione
		total_count = _items.size()
		for node: String in crushed:
			delivered_count += 1
			delivered_value += maxf(JobCatalog.item_value(job, node), 0.0)
		placed_count = delivered_count
		placed_value = delivered_value
		return
	# Najpierw kontury - rzecz na swoim miejscu jest też dowieziona.
	if _house != null:
		var p: Dictionary = _house.update_guides()
		placed_count = p["placed"]
		placed_value = p["placed_value"]
	if _second != null:
		var q: Dictionary = _second.update_guides()
		placed_count += int(q["placed"])
		placed_value += float(q["placed_value"])
	for entry in _items:  # bez typu w pętli - zniszczony przedmiot to już zwolniony obiekt
		if not is_instance_valid(entry) or (entry as Node).is_queued_for_deletion():
			continue
		var item := entry as Grabbable
		if is_delivered(item):
			delivered_count += 1
			delivered_value += _original_value(item)
	total_count = _items.size()


## Wartość z katalogu (bez szkód - szkody liczy Ledger osobno).
func _original_value(item: Grabbable) -> float:
	var v: float = JobCatalog.item_value(job, String(item.name))
	return v if v >= 0.0 else item.value


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_status(left: float, delivered: int, total: int, value: float, placed: int, p_value: float) -> void:
	time_left = left
	delivered_count = delivered
	total_count = total
	delivered_value = value
	placed_count = placed
	placed_value = p_value
	status_changed.emit()


## Czy rzecz stoi już u klienta (na miejscu dostawy, przez nikogo nietrzymana).
func is_delivered(item: Grabbable) -> bool:
	var zone: Area3D = _zone_of(item)
	if item.holder_count > 0 or item.is_empty_cage():
		return false
	return (zone != null and zone.overlaps_body(item)) or _on_guide(item)


## Drobiazg klienta (LootTracker) leży w którymś z nowych domów albo przyjechał tam w szufladzie swojego mebla.
func holds_loot(item: Grabbable) -> bool:
	if item.holder_count > 0:
		return false
	if item.stowed != null:
		return item.stowed.body != null and is_delivered(item.stowed.body)
	for zone: Area3D in [_zone_of(item), _zone_of(item, true)]:
		if zone != null and zone.overlaps_body(item):
			return true
	return false


## Stoi na swoim konturze (taras, hol na parterze - miejsca poza strefą dostawy też się liczą).
func _on_guide(item: Grabbable) -> bool:
	for guide: PlacementGuide in _guides():
		if guide.placed_item == item:
			return true
	return false


func _zone_of(item: Grabbable, other: bool = false) -> Area3D:
	if _second == null:
		return null if other else _zone
	return _second.delivery_zone if _his.has(String(item.name)) != other else _zone


## Rozwód: rzeczy zostawione u niewłaściwego eks.
func swapped_items() -> Array[Grabbable]:
	var out: Array[Grabbable] = []
	if _second == null:
		return out
	for item: Grabbable in live_items():
		var zone: Area3D = _zone_of(item, true)
		if zone != null and item.holder_count == 0 and zone.overlaps_body(item):
			out.append(item)
	return out


## Kontury we wszystkich nowych domach.
func _guides() -> Array[PlacementGuide]:
	var out: Array[PlacementGuide] = []
	for house: JobHouse in [_house, _second]:
		if house != null:
			out.append_array(house.guides)
	return out


## Stan każdej rzeczy do notesu (HUD) i komputera: [{node, name, delivered, placed, destroyed}] w stałej
## kolejności. Liczone lokalnie u każdego gracza - pozycje przedmiotów są replikowane, a kontury
## (JobHouse.update_guides) i tak liczy każdy u siebie.
func item_states() -> Array[Dictionary]:
	var on_place: Dictionary = {}
	for guide: PlacementGuide in _guides():
		if is_instance_valid(guide.placed_item):
			on_place[guide.placed_item] = true
	var out: Array[Dictionary] = []
	for i in _items.size():
		var entry = _items[i]  # bez typu - zniszczony przedmiot to zwolniony obiekt
		var gone: bool = not is_instance_valid(entry) or (entry as Node).is_queued_for_deletion()
		var item: Grabbable = null if gone else entry as Grabbable
		var pressed: bool = i < _item_nodes.size() and crushed.has(_item_nodes[i])
		var delivered: bool = pressed or (not is_scrap() and item != null and is_delivered(item))
		out.append({
			"node": _item_nodes[i] if i < _item_nodes.size() else "",
			"name": _item_names[i] if i < _item_names.size() else "?",
			"delivered": delivered,
			"placed": pressed or (item != null and on_place.has(item)),
			"destroyed": gone and not pressed,
		})
	return out


## Do nagród (host): kto dowiózł i kto postawił na miejscu - liczy się ostatni trzymający.
## {"delivered": {peer: liczba}, "placed": {peer: liczba}}.
func credit_by_peer() -> Dictionary:
	var delivered: Dictionary = {}
	var placed: Dictionary = {}
	if is_scrap():
		for node: String in crushed:
			var peer: int = crushed[node]
			if peer != 0:
				delivered[peer] = int(delivered.get(peer, 0)) + 1
				placed[peer] = int(placed.get(peer, 0)) + 1
		return {"delivered": delivered, "placed": placed}
	for guide: PlacementGuide in _guides():
		if is_instance_valid(guide.placed_item) and guide.placed_item.last_holder_id != 0:
			var id: int = guide.placed_item.last_holder_id
			placed[id] = int(placed.get(id, 0)) + 1
	for entry in _items:  # bez typu - zniszczony przedmiot to zwolniony obiekt
		if not is_instance_valid(entry) or (entry as Node).is_queued_for_deletion():
			continue
		var item := entry as Grabbable
		if item.last_holder_id != 0 and is_delivered(item):
			delivered[item.last_holder_id] = int(delivered.get(item.last_holder_id, 0)) + 1
	return {"delivered": delivered, "placed": placed}


## Stan do rozliczenia (JobCatalog.compute_result). "theft" - lepkie ręce po rozliczeniu
## (LootTracker.outcome), pusty w trakcie zlecenia.
func stats() -> Dictionary:
	var loot: LootTracker = loot_tracker()
	var swapped: Array[Grabbable] = swapped_items()
	var swapped_value: float = 0.0
	for item: Grabbable in swapped:
		swapped_value += _original_value(item)
	return {"policy": Company.policy, "swapped": swapped.size(), "swapped_value": swapped_value, "delivered": delivered_count, "placed": placed_count, "total": total_count,
			"delivered_value": delivered_value, "placed_value": placed_value,
			"theft": loot.outcome if loot != null else {},
			"stunts": stunts().stats() if stunts() != null else {},
			"calls": calls().stats() if calls() != null else {},
			"drive": drive().stats() if drive() != null else {},
			"police": police().fined if police() != null else 0}


## Lepkie ręce (LootTracker) albo null.
func loot_tracker() -> LootTracker:
	return get_node_or_null("Loot") as LootTracker


## Numery i zakłady szefa (StuntWatch) albo null.
func stunts() -> StuntWatch:
	return get_node_or_null("Stunts") as StuntWatch


## Seria za styl jazdy (DriveStyle) albo null.
func drive() -> DriveStyle:
	return get_node_or_null("Drive") as DriveStyle


## Telefon służbowy (JobCalls) albo null.
func calls() -> JobCalls:
	return get_node_or_null("Calls") as JobCalls


## Radiowozy (PoliceWatch) albo null, gdy towar jest legalny.
func police() -> PoliceWatch:
	return get_node_or_null("Police") as PoliceWatch


## Ekipa konkurencji (RivalCrew) - jest zawsze, zwykle się nie pokazuje.
func rivals() -> RivalCrew:
	return get_node_or_null("Rivals") as RivalCrew


## Rzeczy ze zlecenia, które jeszcze istnieją.
func live_items() -> Array[Grabbable]:
	var out: Array[Grabbable] = []
	for entry in _items:  # bez typu - zniszczony przedmiot to zwolniony obiekt
		if is_instance_valid(entry) and not (entry as Node).is_queued_for_deletion():
			out.append(entry as Grabbable)
	return out


## Pilna wiadomość do paska w HUD: policja patrzy, zwierzak uciekł. Pusta = nic pilnego.
func notice() -> String:
	var watch: String = police().notice() if police() != null else ""
	if watch != "":
		return watch
	var crew: String = rivals().notice() if rivals() != null else ""
	if crew != "":
		return crew
	var lost: Array[Grabbable] = swapped_items()
	if not lost.is_empty():
		return "Wrong address: " + ", ".join(lost.slice(0, 2).map(func(it: Grabbable) -> String: return it.item_name)) \
				+ (" and %d more" % (lost.size() - 2) if lost.size() > 2 else "")
	return _runaways()


## Rozliczenie (host): pozycje i suma - patrz JobCatalog.compute_result.
func result() -> Dictionary:
	if multiplayer.is_server():
		_count()
	return JobCatalog.compute_result(job, stats(), charged_damage(), time_left, client_state())


## Szkody, za które płaci ekipa: zdjęcia "przed" (aparat) zdejmują część winy.
func charged_damage() -> int:
	var gear: GearWorld = GearWorld.of(get_tree())
	return maxi(Ledger.total_lost() - (gear.photo_discount() if gear != null else 0), 0)


## Wypłata, gdyby zakończyć teraz (podgląd na komputerze i w HUD).
func projected_pay() -> int:
	return int(JobCatalog.compute_result(job, stats(), charged_damage(), time_left, client_state())["total_pay"])


## Klient na miejscu (JobClient) albo null.
func client() -> JobClient:
	return get_node_or_null("Client") as JobClient


## Charakter i nastrój klienta (do rozliczenia i opinii) - pusty, gdy klienta nie ma.
func client_state() -> Dictionary:
	var c: JobClient = client()
	return c.state() if c != null else {}


static func format_time(seconds: float) -> String:
	var s: int = ceili(seconds)
	return "%d:%02d" % [floori(s / 60.0), s % 60]


## Tekst paska zlecenia w HUD.
func hud_text() -> String:
	var clock: String = format_time(time_left) if time_left > 0.0 else "OVERTIME"
	if is_scrap():
		return "%s    •    Crushed: %d / %d    •    For scrap: $%d" % [clock, delivered_count, total_count, projected_pay()]
	var extra: String = notice()
	return "%s    •    Delivered: %d / %d    •    In place: %d / %d    •    For the job: $%d%s" % [
		clock, delivered_count, total_count, placed_count, total_count, projected_pay(), "" if extra == "" else "    •    " + extra]


## Kto akurat biega luzem ("Łapcie: Chomik Mietek"), pusty napis = wszyscy w klatkach.
func _runaways() -> String:
	var names := PackedStringArray()
	for entry in _items:
		if is_instance_valid(entry) and (entry as Grabbable).is_empty_cage():
			names.append((entry as Grabbable).item_name)
	return "" if names.is_empty() else "Get these: " + ", ".join(names)
