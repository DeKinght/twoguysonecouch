extends "res://scripts/levels/level.gd"
## Mapa testowa jednego domu ze zleceń (np. dom_pietrowy.tscn) - do sprawdzania na bieżąco,
## jak wygląda i jak się w nim chodzi/nosi meble. Wczytuje scenę domu z pliku, więc każda
## zmiana w domu jest od razu widoczna po ponownym uruchomieniu mapy.
##
## `furnished`: na KAŻDYM slocie układu stoi przykładowy mebel (jak w domu klienta, ale
## bez losowania, czy slot jest pusty). Wyłączone - pusty dom z podglądem slotów jak w edytorze.

@export_file("*.tscn") var house_path: String = "res://scenes/houses/dom_pietrowy.tscn"
@export var layout_index: int = 0
@export var furnished: bool = true
## Ziarno losowania modeli mebli (to samo u wszystkich graczy).
@export var items_seed: int = 1


func _ready() -> void:
	_build_house()
	super._ready()


func _build_house() -> void:
	var scene := load(house_path) as PackedScene
	if scene == null:
		push_warning("HouseTest: brak domu %s" % house_path)
		return
	var house := scene.instantiate() as JobHouse
	house.name = "Dom"
	var count: int = house.layout_nodes().size()
	house.use_layout(clampi(layout_index, 0, maxi(count - 1, 0)))
	add_child(house)
	if not furnished or house.layout == null:
		return
	# Jak w zleceniu: najpierw rzeczy na podłodze, potem te, które stoją na innych.
	var rng := RandomNumberGenerator.new()
	rng.seed = items_seed
	var slots: Array[ItemSlot] = JobHouse.slots_in(house.layout)
	var ordered: Array[ItemSlot] = slots.filter(func(s: ItemSlot) -> bool: return s.support_slot() == null)
	ordered.append_array(slots.filter(func(s: ItemSlot) -> bool: return s.support_slot() != null))
	var items: Array = []
	var counter: Dictionary = {}
	for slot: ItemSlot in ordered:
		var it: Dictionary = ItemCatalog.roll_item(slot.kind, rng, slot.only_models)
		if it.is_empty():
			continue
		counter[slot.kind] = int(counter.get(slot.kind, 0)) + 1
		it["node"] = "%s_%d" % [slot.kind, counter[slot.kind]]
		it["slot"] = house.slot_path(slot)
		items.append(it)
	house.spawn_items({"items": items})
