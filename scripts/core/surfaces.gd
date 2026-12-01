class_name Surfaces
extends RefCounted
## Rodzaj nawierzchni pod stopami (do dźwięku kroków).
##
## Kolejność rozpoznawania (od obiektu, w który trafia promień w dół, w górę drzewa):
##   1. auto (Van) -> metal,
##   2. meta "surface" na kształcie / węźle (ręczne ustawienie w scenie),
##   3. węzeł z metodą surface_at(pos) - dom ze zlecenia (JobHouse), miasto (WorldGenerator),
##   4. słowo kluczowe w nazwie węzła ("DywanSalon", "PlytkiKuchnia", "Trawnik"...),
##   5. słowo kluczowe w nazwie materiału siatki ("Posadzka_beton", "Posadzka_plytki"...).
## Nic nie pasuje -> beton.

const CONCRETE: String = "concrete"
const ASPHALT: String = "asphalt"
const GRASS: String = "grass"
const WOOD: String = "wood"
const TILE: String = "tile"
const METAL: String = "metal"
const CARPET: String = "carpet"
const ALL: Array[String] = [CONCRETE, ASPHALT, GRASS, WOOD, TILE, METAL, CARPET]
## Gdy brak dźwięku danej nawierzchni - zastępstwo (aż do betonu).
const FALLBACK: Dictionary = {ASPHALT: CONCRETE, TILE: CONCRETE, CARPET: WOOD, METAL: CONCRETE,
		GRASS: CONCRETE, WOOD: CONCRETE}

## [fragment nazwy (małe litery, bez ogonków), nawierzchnia] - pierwsze trafienie wygrywa.
const KEYWORDS: Array = [
	["dywan", CARPET], ["carpet", CARPET], ["wykladzin", CARPET], ["rug", CARPET],
	["plytk", TILE], ["tile", TILE], ["kafel", TILE], ["terakot", TILE],
	["parkiet", WOOD], ["drewn", WOOD], ["deska", WOOD], ["deski", WOOD], ["wood", WOOD],
	["trawa", GRASS], ["trawnik", GRASS], ["grass", GRASS], ["lawn", GRASS],
	["asfalt", ASPHALT], ["asphalt", ASPHALT],
	["blach", METAL], ["metal", METAL], ["stal", METAL], ["steel", METAL],
	["beton", CONCRETE], ["concrete", CONCRETE],
]

const RAY_UP: float = 0.25
const RAY_DOWN: float = 1.2


## Nawierzchnia pod punktem `feet` (stopy postaci). `exclude` - RID-y do pominięcia (sama postać).
static func under(space: PhysicsDirectSpaceState3D, feet: Vector3, exclude: Array[RID]) -> String:
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * RAY_UP,
			feet + Vector3.DOWN * RAY_DOWN, 1, exclude)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return CONCRETE
	var collider: Object = hit["collider"]
	if collider is Van:
		return METAL
	var node: Node = collider as Node
	# Kształt, w który trafiliśmy (jedno ciało może mieć wiele kształtów z różnymi meta).
	var body := collider as CollisionObject3D
	if body != null and int(hit.get("shape", -1)) >= 0:
		var owner_id: int = body.shape_find_owner(hit["shape"])
		if owner_id >= 0:
			var shape_owner := body.shape_owner_get_owner(owner_id) as Node
			if shape_owner != null and shape_owner.has_meta("surface"):
				return String(shape_owner.get_meta("surface"))
	var pos: Vector3 = hit["position"]
	var depth: int = 0
	while node != null and depth < 8:
		if node.has_meta("surface"):
			return String(node.get_meta("surface"))
		if node.has_method("surface_at"):
			return node.surface_at(pos)
		var k: String = keyword(String(node.name))
		if k != "":
			return k
		if node is MeshInstance3D:
			k = mesh_keyword(node as MeshInstance3D)
			if k != "":
				return k
		node = node.get_parent()
		depth += 1
	return CONCRETE


## Nawierzchnia z nazwy (węzła albo materiału), "" = nie wiadomo.
static func keyword(text: String) -> String:
	var t: String = text.to_lower() \
			.replace("ą", "a").replace("ć", "c").replace("ę", "e").replace("ł", "l") \
			.replace("ń", "n").replace("ó", "o").replace("ś", "s").replace("ź", "z").replace("ż", "z")
	for pair: Array in KEYWORDS:
		if t.contains(pair[0]):
			return pair[1]
	return ""


## Nawierzchnia z nazw materiałów siatki, "" = nie wiadomo.
static func mesh_keyword(mi: MeshInstance3D) -> String:
	if mi.mesh == null:
		return ""
	for i in mi.mesh.get_surface_count():
		var mat: Material = mi.get_active_material(i)
		if mat != null:
			var k: String = keyword(mat.resource_name)
			if k != "":
				return k
	return ""
