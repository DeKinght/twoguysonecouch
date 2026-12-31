@tool
class_name JobHouse
extends Node3D
## Dom ze zlecenia zrobiony ręcznie jako scena (scenes/houses/*.tscn). Ten sam dom służy jako
## dom klienta (z meblami do zabrania) i jako pusty dom docelowy (kontury, gdzie co postawić).
##
## BUDOWA SCENY (patrz scenes/houses/README.md):
##   <korzeń: JobHouse>
##     Shell          - bryła: ściany, podłogi, schody, drzwi (Door), światła, kolizje
##     DeliveryZone   - Area3D z kształtem obejmującym wnętrze (rzeczy w środku = dowiezione)
##     Layouts
##       Uklad1       - jeden schemat wnętrza: ścianki działowe, kuchnia, łazienka (statyczne)
##         ...          i sloty ItemSlot (miejsca na meble)
##       Uklad2 ...   - inny schemat tej samej bryły
## Gra losuje jeden układ, resztę usuwa. Układ może mieć własną DeliveryZone (np. mieszkanie
## na 2. piętrze kamienicy) - wtedy liczy się ona zamiast tej z korzenia.
##
## Działka ma LOT_SIZE (18 x 9 m), środek w początku sceny, ulica od strony -Z (front domu).
## W edytorze widać obrys działki i strzałkę do ulicy.

const LOT_SIZE := Vector2(18.0, 9.0)

## Nazwa domu (na karcie zlecenia, np. "kawalerka", "kamienica").
@export var display_name: String = "dom"
## Jak często ten dom trafia się w zleceniach (względem innych domów).
@export_range(0.0, 10.0, 0.1) var weight: float = 1.0
## Dzielnica, w której stoi (WorldGenerator).
@export_enum("Suburbs", "Downtown", "Industrial") var district: int = 0
## Dom testowy (odznaczone): stoi w projekcie, ale nie pojawia się w zleceniach.
@export var in_jobs: bool = true
@export var can_be_pickup: bool = true
@export var can_be_destination: bool = true
## Wysokość dachu [m] (np. tabliczka z nazwą nad domem na mapie testowej).
@export var roof_height: float = 6.0
## Rzeczy startują uśpione, dokładnie na slotach (wysokie stosy inaczej drżą i pełzną, aż same spadną).
@export var items_asleep: bool = false
@export_group("Job")
## Dom z własnym zleceniem (PLAN_ZLECEN.md): tytuł na karcie i zdanie w opisie. Puste = zwykła przeprowadzka.
@export var mission_title: String = ""
@export_multiline var mission_text: String = ""
## Mnożnik czasu i wynagrodzenia, gdy to dom klienta.
@export_range(0.2, 3.0, 0.05) var mission_time: float = 1.0
@export_range(0.5, 5.0, 0.05) var mission_pay: float = 1.0
## Klient pasujący do domu: postać albo kilka po przecinku (nazwy z Pedestrian.VARIANTS), z których jedna jest losowana. Z imieniem zawsze ta sama osoba. Puste = ktokolwiek. Zaczyna w Shell/MiejsceKlienta.
@export var mission_client: String = ""
@export var mission_client_name: String = ""
## Złomowisko: rzeczy nie stawia się na miejscach, tylko wrzuca do zgniatarki (Crusher). Szkody się
## nie liczą, a tytuł i tekst zlecenia bierze się stąd, nie z domu klienta.
@export var scrapyard: bool = false
## Trefny towar: po drodze busowi przyglądają się radiowozy (PoliceWatch).
@export var contraband: bool = false
## Rozwód: nazwy slotów z JEGO rzeczami (po przecinku), reszta jest JEJ. Niepuste = dwa adresy dostawy.
@export var his_slots: String = ""

## Wypełniane w grze:
var items: Array[Grabbable] = []
## Łupy na meblach (lepkie ręce) - są też w `items`.
var loot: Array[Grabbable] = []
var delivery_zone: Area3D
var guides: Array[PlacementGuide] = []
var layout: Node3D

var _guide_items: Array = []
var _guide_timer: float = 0.0
var _roof_timer: float = randf() * 0.4
var _inside := AABB()   ## wnętrze domu (strefa dostawy)
var _floors: Array = []   ## [AABB, nawierzchnia] płaskich siatek z rozpoznaną nawierzchnią
var _floors_ready: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		_build_lot_preview()
		return
	for light in find_children("*", "OmniLight3D", true, false):
		RenderTuning.tune_house_lamp(light)
	_find_shades.call_deferred()
	Occluders.add_house(self)
	delivery_zone = _find_zone()
	if delivery_zone != null:
		delivery_zone.collision_layer = 0
		delivery_zone.collision_mask = 0  # nikogo nie szuka, dopóki to nie dom, do którego się wiezie (take_deliveries)
		delivery_zone.monitorable = false
		_inside = zone_bounds()
		RenderTuning.mark_interior(self, _inside)
		RenderTuning.add_room_light(self, room_bounds())
	var props: Dictionary = {}   # zabudowa i dekoracje: do cieni wystarczą proste bryły
	for prop: Node in find_children("*", "StaticBody3D", true, false):
		if prop is StaticProp:
			var meshes: Array[MeshInstance3D] = []
			meshes.assign(prop.find_children("*", "MeshInstance3D", true, false))
			props[prop] = meshes
	var still: Array[MeshInstance3D] = RenderTuning.merge_shadows(props, 0.1)
	for shell: Node in find_children("*", "Node3D", true, false):
		if shell is WalkinShell and shell.has_node("Model"):
			still.append_array(shell.get_node("Model").find_children("Cien*", "MeshInstance3D", false, false))
	if not RenderTuning.no_picture():
		RenderTuning.weld_shades(self, still)
	# Windy, urządzenia, szalone krzaki: każda część porusza się sama, ale jej cień to jedna bryła zamiast 2-15 materiałów.
	var single: Dictionary = {}
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and mi.mesh.get_surface_count() > 1 and mi.skin == null and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			single[mi] = [mi] as Array[MeshInstance3D]
	RenderTuning.merge_shadows(single, 0.1)
	CalmShadows.watch(self)


## Lampy na kablu (daleko od sufitu) dostają poświatę przez abażur.
func _find_shades() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	for node: Node in find_children("*", "OmniLight3D", true, false):
		var light := node as OmniLight3D
		if not light.shadow_enabled or light.get_child_count() > 0:
			continue
		var from: Vector3 = light.global_position
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 2.0, 1))
		if not hit.is_empty() and from.distance_to(hit["position"]) > 0.85:
			RenderTuning.add_shade_glow(light, from.distance_to(hit["position"]))


# --- Układy i sloty -----------------------------------------------------------------------

func layout_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var root: Node = get_node_or_null("Layouts")
	if root != null:
		for c in root.get_children():
			if c is Node3D:
				out.append(c)
	return out


## Sloty układu w kolejności drzewa (ta sama u każdego gracza).
static func slots_in(node: Node) -> Array[ItemSlot]:
	var out: Array[ItemSlot] = []
	for n in node.find_children("*", "ItemSlot", true, false):
		out.append(n as ItemSlot)
	return out


## Zostawia tylko układ `index` (wołać PRZED dodaniem domu do drzewa).
func use_layout(index: int) -> void:
	var all: Array[Node3D] = layout_nodes()
	for i in all.size():
		if i == index:
			layout = all[i]
			layout.visible = true
		else:
			all[i].get_parent().remove_child(all[i])
			all[i].free()


## Ścieżka slotu względem domu (tak zapisuje ją zlecenie).
func slot_path(slot: ItemSlot) -> String:
	return String(get_path_to(slot)) if slot.is_inside_tree() else _relative_path(slot)


func _relative_path(node: Node) -> String:
	var parts: PackedStringArray = []
	var n: Node = node
	while n != null and n != self:
		parts.insert(0, String(n.name))
		n = n.get_parent()
	return "/".join(parts)


func _find_zone() -> Area3D:
	if layout != null:
		var own := layout.get_node_or_null("DeliveryZone") as Area3D
		if own != null:
			return own
	return get_node_or_null("DeliveryZone") as Area3D


## Całe wnętrze budynku (z korytarzami i klatką), z podłóg: strefa dostawy bywa mniejsza niż dom.
func room_bounds() -> AABB:
	var out: AABB = zone_bounds()
	for light: Node in find_children("*", "OmniLight3D", true, false):
		var at: Vector3 = global_transform.affine_inverse() * (light as OmniLight3D).global_position
		out = out.expand(at + Vector3(0, 0.6, 0)).expand(at + Vector3(0, -2.2, 0))
	return out


## Strefa dostawy zaczyna widzieć rzeczy. Tylko w domu docelowym: w strefie stoi cały dom, więc silnik co krok przykładał do niej każdą bryłę
## każdego mebla, który się ruszył (czterdzieści mebli w locie = kilka ms), także tam, skąd się tylko wywozi.
func take_deliveries() -> void:
	if delivery_zone != null:
		delivery_zone.collision_mask = 4  # przedmioty


## Obrys strefy dostawy w układzie domu.
func zone_bounds() -> AABB:
	var box := AABB()
	var first: bool = true
	if delivery_zone == null:
		return box
	for c in delivery_zone.find_children("*", "CollisionShape3D", true, false):
		var cs := c as CollisionShape3D
		if not (cs.shape is BoxShape3D):
			continue
		var size: Vector3 = (cs.shape as BoxShape3D).size
		var local: Transform3D = global_transform.affine_inverse() * cs.global_transform
		var b: AABB = local * AABB(-size * 0.5, size)
		box = b if first else box.merge(b)
		first = false
	return box


## Nocne włamanie: dzienni goście wnętrza (HouseGuest, kłótnia, mediator...) idą do domu albo spać - domownik śpi w łóżku. Kto ma night(), ten sam wie jak.
func night() -> void:
	get_node("Shell").propagate_call("night")


# --- Dom klienta: meble ----------------------------------------------------------------------

## Stawia rzeczy ze zlecenia (job["items"], pole "slot") - wszystkie, także te, które zostają.
## Dom docelowy dostaje tu {"items": job["dest_items"]} - meble, które już w nim stoją.
func spawn_items(job: Dictionary) -> void:
	for frozen: FrozenWorker in get_node("Shell").find_children("*", "FrozenWorker", false, false):
		frozen.pick(hash([job.get("id", ""), frozen.key]))      # kto siedzi w lodzie albo śpi w kapsule: z numeru zlecenia, u wszystkich to samo
	var root := Node3D.new()
	root.name = "Items"
	add_child(root)
	var scene: PackedScene = load("res://scenes/items/grabbable.tscn")
	var models: Dictionary = {}  # slot -> model (do stawiania rzeczy jedna na drugiej)
	for it: Dictionary in job.get("items", []):
		models[it["slot"]] = it["model"]
	for it: Dictionary in job.get("items", []):
		var slot := get_node_or_null(NodePath(it["slot"])) as ItemSlot
		if slot == null:
			push_warning("JobHouse %s: brak slotu %s" % [name, it["slot"]])
			continue
		var item: Grabbable = scene.instantiate()
		item.name = it["node"]
		item.model = load(ItemCatalog.model_path(it["model"]))
		item.model_scale = ItemCatalog.model_scale(it["model"])
		item.item_name = it["name"]
		item.set_meta("kind", it.get("kind", ""))
		item.set_meta("side", int(it.get("side", -1)))       # rozwód: 0 jej, 1 jego
		item.mass = it["mass"]
		item.value = it["value"]
		item.durability = it["durability"]
		item.glass = ItemCatalog.is_glass(it.get("kind", "")) or it.get("label", "") in ["GLASS", "GLASS"]
		item.label_text = it.get("label", "")
		item.waterproof = ItemCatalog.is_waterproof(it.get("kind", ""))
		item.on_wheels = ItemCatalog.flag(it.get("kind", ""), "wheels")
		item.roller = ItemCatalog.flag(it.get("kind", ""), "roller")
		item.required = it.get("required", false)
		item.scrap = item.required and job.get("scrap", false)
		var quirk: String = ItemCatalog.quirk(it.get("kind", ""))
		item.syncs_odd = quirk in ItemQuirk.SYNCED
		var size: Vector3 = ItemCatalog.model_size(it["model"])
		var at: Transform3D = _place(slot, models, size.y)
		item.set_meta("spawned", Time.get_ticks_msec())
		root.add_child(item)
		if quirk != "":
			var odd := ItemQuirk.new()
			odd.kind = quirk
			item.add_child(odd)
		if items_asleep:
			at.origin.y -= 0.019
		item.global_transform = at
		items.append(item)
	RenderTuning.thin_shadows(items)
	if items_asleep:
		_calm(items.duplicate())


## Silnik potrafi obudzić rzecz zaraz po wstawieniu: po chwili wracają na miejsce i zasypiają.
func _calm(list: Array) -> void:
	var at: Array = list.map(func(it: Node3D) -> Transform3D: return it.global_transform)
	for i in 3:
		await get_tree().physics_frame
	for i in list.size():
		var it := list[i] as Grabbable
		if is_instance_valid(it) and it.carrier == null:
			it.linear_velocity = Vector3.ZERO
			it.angular_velocity = Vector3.ZERO
			it.global_transform = at[i]
	await get_tree().process_frame       # przesunięcie dochodzi do silnika na końcu klatki i budzi też sąsiadów
	for it: Variant in list:
		if is_instance_valid(it) and (it as Grabbable).carrier == null:
			(it as Grabbable).sleeping = true


## Łupy ze zlecenia (job["loot"], LootCatalog) na blatach mebli z domu klienta - wołać po
## spawn_items. Pozycja z wymiarów mebla i łupu (pole "off" - gdzie na blacie, -1..1).
func spawn_loot(job: Dictionary) -> void:
	var root: Node = get_node_or_null("Items")
	if root == null:
		return
	var scene: PackedScene = load("res://scenes/items/grabbable.tscn")
	var models: Dictionary = {}  # węzeł mebla -> model
	for it: Dictionary in job.get("items", []):
		models[it["node"]] = it["model"]
	for lt: Dictionary in job.get("loot", []):
		var under := root.get_node_or_null(NodePath(String(lt["on"]))) as Grabbable
		var part: int = int(lt.get("in", -1))
		var store: Storage = null
		if part >= 0:
			if String(lt["on"]) == HeistCatalog.SAFE:
				store = (get_node("Sejf") as HeistSafe).store if has_node("Sejf") else null
			elif under != null:
				store = under.get_node_or_null("Storage") as Storage
			else:
				for shell: Node in find_children("*", "WalkinShell", true, false):
					store = shell.get_node_or_null("Storage") as Storage if store == null else store
			if store == null:
				push_warning("JobHouse %s: brak szuflady dla %s w %s" % [name, lt["kind"], lt["on"]])
				continue
		elif under == null or not models.has(lt["on"]):
			continue
		var top: Vector3 = ItemCatalog.model_size(models[lt["on"]]) if part < 0 else Vector3.ONE
		var size: Vector3 = LootModels.size(lt["kind"])
		var foot: float = maxf(size.x, size.z) * 0.5 + 0.04
		var off: Vector2 = lt["off"]
		var local := Vector3(off.x * maxf(0.0, top.x * 0.5 - foot), top.y * 0.5 + size.y * 0.5 + 0.015,
				off.y * maxf(0.0, top.z * 0.5 - foot))
		var item: Grabbable = scene.instantiate()
		item.name = lt["node"]
		item.model = LootModels.scene(lt["kind"])
		item.model_scale = 1.0
		item.item_name = lt["name"]
		item.mass = lt["mass"]
		item.value = lt["value"]
		item.durability = lt["durability"]
		item.glass = lt["kind"] in ["whisky", "piggy", "teeth"]
		item.loot = lt["kind"]
		item.wanted = lt.get("wish", false)
		root.add_child(item)
		if store != null:
			item.stow(store, part % store.parts.size(), float(lt["yaw"]), lt.get("shift", Vector3.ZERO))
		else:
			var base: Transform3D = under.global_transform
			item.global_transform = Transform3D(base.basis * Basis(Vector3.UP, float(lt["yaw"])), base * local)
		items.append(item)
		loot.append(item)


## Gdzie stoi środek rzeczy o wysokości `height` w slocie (z uwzględnieniem podstawy).
func _place(slot: ItemSlot, models: Dictionary, height: float) -> Transform3D:
	var base: Vector3 = slot.global_position
	var sup: ItemSlot = slot.support_slot()
	if sup != null and models.has(slot_path(sup)):
		base.y = sup.global_position.y + ItemCatalog.model_size(models[slot_path(sup)]).y
	var yaw: float = atan2(slot.global_basis.z.x, slot.global_basis.z.z)
	return Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, height * 0.5 + 0.02, 0))


# --- Dom docelowy: kontury ------------------------------------------------------------------

## Kontur każdej rzeczy do przewiezienia na jej slocie w tym domu (pole "dest").
## `prefix` - "" dla pierwszego adresu, JobBoard.SECOND dla drugiego (rozwód).
func build_guides(job: Dictionary, moving_items: Array, prefix: String = "") -> void:
	var root := Node3D.new()
	root.name = "Guides"
	add_child(root)
	_guide_items = moving_items
	var models: Dictionary = {}  # slot docelowy -> model
	for it: Dictionary in job.get("items", []):
		var to: String = JobBoard.dest_slot(it, prefix)
		if to != "":
			models[to] = it["model"]
	for it: Dictionary in job.get("items", []):
		var to: String = JobBoard.dest_slot(it, prefix)
		if to == "":
			continue
		var slot := get_node_or_null(NodePath(to)) as ItemSlot
		if slot == null:
			push_warning("JobHouse %s: brak slotu %s" % [name, to])
			continue
		var size: Vector3 = ItemCatalog.model_size(it["model"])
		var guide := PlacementGuide.new()
		guide.name = "Guide_" + String(it["node"])
		guide.value = it["value"]
		root.add_child(guide)
		guide.global_transform = _place(slot, models, size.y)
		guide.setup(it["model"], ItemCatalog.model_path(it["model"]), size,
				ItemCatalog.model_scale(it["model"]))
		guides.append(guide)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_roof_timer -= delta
	if _roof_timer <= 0.0:
		_roof_timer = 0.4
		_roof_items()
	if guides.is_empty():
		return
	_guide_timer -= delta
	if _guide_timer <= 0.0:
		_guide_timer = 0.25
		_guide_full -= 1
		if _things_moved() or _guide_full <= 0:
			_guide_full = 8
			update_guides()


## Rzeczy pod dachem nie rzucają cienia od słońca (dach i tak je zasłania) - inaczej kilkadziesiąt mebli
## było rysowanych jeszcze raz w każdej warstwie cienia. Wyniesiona na dwór rzecz odzyskuje cień.
func _roof_items() -> void:
	if _inside.size == Vector3.ZERO:
		return
	var to_house: Transform3D = global_transform.affine_inverse()
	for list: Array in [items, _guide_items]:
		for entry: Variant in list:   # bez typu - zniszczony przedmiot to zwolniony obiekt
			if is_instance_valid(entry):
				(entry as Grabbable).set_roofed(self, _inside.has_point(to_house * (entry as Grabbable).global_position))


var _guide_seen: Array = []
var _guide_full: int = 0               ## za tyle sprawdzeń przeliczamy kontury, nawet gdy nic się nie ruszyło


## Czy od ostatniego razu coś się przesunęło, zniknęło albo zmieniło właściciela rąk. W domu stoi ponad sto rzeczy i kilkadziesiąt konturów,
## a porównywanie każdy z każdym dawało co ćwierć sekundy szarpnięcie, choć zwykle nic się nie działo.
func _things_moved() -> bool:
	var now: Array = []
	for entry: Variant in _guide_items:
		if is_instance_valid(entry):
			now.append((entry as Grabbable).global_transform)
			now.append((entry as Grabbable).holder_count)
		else:
			now.append(null)
	if now == _guide_seen:
		return false
	_guide_seen = now
	return true


## Które rzeczy stoją na swoich miejscach (jeden przedmiot = jedno miejsce). Liczone lokalnie
## u każdego gracza (pozycje przedmiotów są replikowane); host bierze to do wypłaty.
func update_guides() -> Dictionary:
	var used: Dictionary = {}
	var placed: int = 0
	var placed_value: float = 0.0
	var able: Array = []                    # tylko te mogą zaliczyć kontur
	var spots := PackedVector3Array()
	for entry: Variant in _guide_items:     # bez typu - zniszczony przedmiot to zwolniony obiekt
		if is_instance_valid(entry):
			spots.append((entry as Grabbable).global_position)
			# Liczą się tylko rzeczy do przewiezienia - taka sama lampa, która miała zostać
			# u klienta, nie "zalicza" konturu (a w notesie i tak by się nie wykreśliła).
			if (entry as Grabbable).required:
				able.append(entry)
	for guide: PlacementGuide in guides:
		var match_item: Grabbable = null
		for entry: Grabbable in able:
			if not used.has(entry) and guide.fits(entry):
				match_item = entry
				break
		var near: bool = match_item != null
		if not near:
			near = guide.any_near(spots)       # jakikolwiek mebel blisko - duch nie zlewa się z nim
		guide.set_ghost_hidden(near)
		if match_item != null:
			used[match_item] = true
			placed += 1
			placed_value += guide.value
		if guide.placed_item != match_item:
			guide.set_placed(match_item)
	return {"placed": placed, "placed_value": placed_value}


# --- Podgląd działki w edytorze (bez właściciela - nie zapisuje się w scenie) ------------------

func _build_lot_preview() -> void:
	var old: Node = get_node_or_null("EditorLot")
	if old != null:
		old.free()
	var holder := Node3D.new()
	holder.name = "EditorLot"
	add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.75, 0.2)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var h := LOT_SIZE * 0.5
	var c: Array[Vector3] = [Vector3(-h.x, 0.02, -h.y), Vector3(h.x, 0.02, -h.y),
			Vector3(h.x, 0.02, h.y), Vector3(-h.x, 0.02, h.y)]
	for i in 4:
		im.surface_add_vertex(c[i])
		im.surface_add_vertex(c[(i + 1) % 4])
	# Strzałka do ulicy (front domu, -Z).
	for p: Vector3 in [Vector3(0, 0.02, -h.y), Vector3(0, 0.02, -h.y - 2.0),
			Vector3(0, 0.02, -h.y - 2.0), Vector3(-0.6, 0.02, -h.y - 1.3),
			Vector3(0, 0.02, -h.y - 2.0), Vector3(0.6, 0.02, -h.y - 1.3)]:
		im.surface_add_vertex(p)
	im.surface_end()
	var lines := MeshInstance3D.new()
	lines.mesh = im
	holder.add_child(lines)
	var label := Label3D.new()
	label.text = "STREET (front of the house)"
	label.pixel_size = 0.01
	label.modulate = Color(1.0, 0.75, 0.2)
	label.rotation.x = -PI * 0.5
	label.position = Vector3(0, 0.03, -h.y - 3.0)
	holder.add_child(label)


# --- Nawierzchnia (dźwięk kroków) -----------------------------------------------------------

## Woła Surfaces.under, gdy postać stoi na czymś z tego domu. Najwyższa płaska siatka pod
## punktem, której nazwa albo materiał mówi, z czego jest ("PlytkiKuchnia" - płytki);
## domyślnie drewno (podłogi w domach). Dywany mają własne kolizje - rozpozna je Surfaces.
func surface_at(pos: Vector3) -> String:
	if not _floors_ready:
		_floors_ready = true
		for node in find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if not mi.is_visible_in_tree():
				continue
			var kind: String = Surfaces.keyword(String(mi.name))
			if kind == "":
				kind = Surfaces.mesh_keyword(mi)
			if kind == "":
				continue
			var box: AABB = mi.global_transform * mi.get_aabb()
			if box.size.y <= 0.4:  # tylko płaskie (podłogi, nakładki), nie meble
				_floors.append([box, kind])
	var best: String = Surfaces.WOOD
	var best_top: float = -INF
	for entry: Array in _floors:
		var box: AABB = entry[0]
		if pos.x < box.position.x or pos.x > box.end.x or pos.z < box.position.z or pos.z > box.end.z:
			continue
		if pos.y < box.position.y - 0.3 or pos.y > box.end.y + 0.3:
			continue
		if box.end.y > best_top:
			best_top = box.end.y
			best = entry[1]
	return best
