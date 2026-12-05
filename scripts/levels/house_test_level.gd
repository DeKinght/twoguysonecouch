extends "res://scripts/levels/level.gd"
## Mapa testowa domów ze zleceń - do sprawdzania na bieżąco, jak wyglądają i jak się w nich
## chodzi/nosi meble. Domy z `house_paths` stoją obok siebie wzdłuż ulicy (co `house_spacing`),
## nad każdym tabliczka z nazwą. Sceny domów wczytują się z plików, więc każda zmiana w domu
## jest od razu widoczna po ponownym uruchomieniu mapy.
##
## `furnished`: na KAŻDYM slocie układu stoi przykładowy mebel (jak w domu klienta, ale
## bez losowania, czy slot jest pusty). Wyłączone - pusty dom z podglądem slotów jak w edytorze.

@export var house_paths: PackedStringArray = PackedStringArray([
	"res://scenes/houses/domek.tscn",
	"res://scenes/houses/dom_pietrowy.tscn",
	"res://scenes/houses/domek2.tscn",
])
## Odstęp między środkami domów [m].
@export var house_spacing: float = 16.0
## Który układ (Layouts/UkladN, od 0) - w każdym domu ten sam, przycięty do liczby układów.
@export var layout_index: int = 0
@export var furnished: bool = true
## Ziarno losowania modeli mebli (to samo u wszystkich graczy).
@export var items_seed: int = 1
## Po drugiej stronie ulicy rząd wszystkich modeli z nowe_assety (ItemCatalog.EXTRA_MODELS)
## jako zwykłe przedmioty do złapania - do sprawdzenia skali i noszenia.
@export var show_new_assets: bool = true
## Gdzie zaczyna się ten rząd (środek) i ile rzeczy w jednym rzędzie.
@export var new_assets_at: Vector3 = Vector3(0, 0, -19)
@export var new_assets_per_row: int = 13


func _ready() -> void:
	_build_house()
	if show_new_assets:
		_build_new_assets()
	super._ready()


func _build_house() -> void:
	var n: int = house_paths.size()
	for i in n:
		var x: float = (i - (n - 1) * 0.5) * house_spacing
		_add_house(house_paths[i], Vector3(x, 0, 0), i)


func _add_house(path: String, at: Vector3, index: int) -> void:
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("HouseTest: brak domu %s" % path)
		return
	var house := scene.instantiate() as JobHouse
	house.name = "Dom_" + path.get_file().get_basename()
	house.position = at
	var count: int = house.layout_nodes().size()
	house.use_layout(clampi(layout_index, 0, maxi(count - 1, 0)))
	add_child(house)
	var sign := Label3D.new()
	sign.text = "%s\n(%s)" % [house.display_name, path.get_file()]
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 64
	sign.pixel_size = 0.012
	sign.outline_size = 12
	sign.position = at + Vector3(0, house.roof_height + 1.0, -4.0)
	add_child(sign)
	if not furnished or house.layout == null:
		return
	# Jak w zleceniu: najpierw rzeczy na podłodze, potem te, które stoją na innych.
	var rng := RandomNumberGenerator.new()
	rng.seed = items_seed + index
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


## Rząd przedmiotów z nowe_assety: każdy z tabliczką (nazwa, rodzaj, skala), przodem do ulicy.
func _build_new_assets() -> void:
	var by_model: Dictionary = {}  # model -> rodzaj, w którym występuje
	for kind: String in ItemCatalog.KINDS:
		for m: String in (ItemCatalog.KINDS[kind]["models"] as Array):
			if ItemCatalog.EXTRA_MODELS.has(m):
				by_model[m] = kind
	var models: Array = by_model.keys()
	models.sort()
	var root := Node3D.new()
	root.name = "NoweAssety"
	add_child(root)
	var scene: PackedScene = load("res://scenes/items/grabbable.tscn")
	var rng := RandomNumberGenerator.new()
	var gap: float = 2.6
	var rows: int = ceili(models.size() / float(new_assets_per_row))
	for i in models.size():
		var m: String = models[i]
		var kind: String = by_model[m]
		var row: int = i / new_assets_per_row
		var in_row: int = mini(new_assets_per_row, models.size() - row * new_assets_per_row)
		var col: int = i % new_assets_per_row
		var at := new_assets_at + Vector3((col - (in_row - 1) * 0.5) * gap, 0, -row * 3.5)
		rng.seed = hash(m)
		var it: Dictionary = ItemCatalog.roll_item(kind, rng, PackedStringArray([m]))
		var item: Grabbable = scene.instantiate()
		item.name = "Nowy_" + m
		item.model = load(ItemCatalog.model_path(m))
		item.model_scale = ItemCatalog.model_scale(m)
		item.item_name = it.get("name", m)
		item.mass = it.get("mass", 10.0)
		item.value = it.get("value", 100)
		item.durability = it.get("durability", 100.0)
		root.add_child(item)
		var size: Vector3 = ItemCatalog.model_size(m)
		# Przodem (+Z modelu) do ulicy, czyli w stronę +Z świata - bez obrotu.
		item.global_position = at + Vector3(0, size.y * 0.5 + 0.02, 0)
		var sign := Label3D.new()
		sign.text = "%s\n%s (%s) x%s" % [it.get("name", m), m, kind, ItemCatalog.model_scale(m)]
		sign.font_size = 32
		sign.pixel_size = 0.005
		sign.outline_size = 10
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.position = at + Vector3(0, maxf(size.y, 0.5) + 0.45, 0)
		root.add_child(sign)
	if rows > 0:
		var title := Label3D.new()
		title.text = "Nowe przedmioty (nowe_assety)"
		title.font_size = 64
		title.pixel_size = 0.012
		title.outline_size = 12
		title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		title.position = new_assets_at + Vector3(0, 3.2, -(rows - 1) * 1.75)
		root.add_child(title)
