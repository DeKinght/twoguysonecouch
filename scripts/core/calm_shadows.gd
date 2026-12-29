class_name CalmShadows
extends Node
## Lampa z cieniem rysuje całą okolicę od nowa, gdy ruszy się cokolwiek, co rzuca cień - wystarczy kot, który oddycha, albo
## wskazówka zegara. W domu babci siedem kotów i bujany fotel odświeżały tak wszystkie lampy w każdej klatce.
##
## Pilnuje nieruchomych na oko siatek pod `root`. Gdy któraś się ruszy, jej cień odrywa się od niej i dogania ją dopiero, gdy
## odejdzie o STEP. Co rusza się razem z postacią (fotel, słuchawki), dostaje cień na warstwie postaci (LampGate).
## Postaci, auta, drzwi i rzeczy do noszenia mają swoje sposoby, więc są pominięte.

const STEP: float = 0.02      ## o tyle rzecz może odejść od swojego cienia; o tyle cień jest też mniejszy, żeby na nią nie padał [m]
const LEAST: float = 0.6      ## ale nie mniejszy niż taka część rzeczy
const ROUND: int = 60         ## tyle kroków fizyki trwa obejście wszystkich siatek
const SMALL: float = 0.6      ## drobiazg, który stale jeździ (odkurzacz), rzuca cień tylko od lamp, które i tak rysują cień postaci [m]
const OFTEN: int = 20         ## tyle przesunięć cienia w OFTEN_TIME to już stale
const OFTEN_TIME: int = 3000  ## [ms]
const FAR: float = 10.0       ## dalej od kamery cienie doganiają swoje rzeczy tylko co FAR_ROUND kroków fizyki, wszystkie naraz [m]
const FAR_ROUND: int = 30

var _root: Node3D
var _all: Array = []          ## [siatka, gdzie była]
var _lazy: Array = []         ## [węzeł, układ cienia w węźle, cień, pół wymiaru cienia, ile razy przesunięty, od kiedy, czy drobiazg]
var _next: int = 0


static func watch(root: Node3D) -> void:
	if RenderTuning.no_picture():
		return
	var calm := CalmShadows.new()
	calm.name = "SpokojneCienie"
	calm._root = root
	root.add_child(calm)


func _ready() -> void:
	set_physics_process(false)
	for i in 30:   # część domu dokłada swoje modele dopiero po chwili
		await get_tree().physics_frame
	_collect(_root)
	set_physics_process(true)


func _collect(node: Node) -> void:
	if node is Grabbable or node is Door or node is Player or node is Pedestrian or node is Van or node is Light3D or node is LampGate:
		return
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null and mi.skin == null and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
			and mi.layers & (LampGate.LAYER | LampGate.CAR_LAYERS) == 0:
		_all.append([mi, mi.global_transform])
	for child: Node in node.get_children():
		_collect(child)


func _physics_process(_delta: float) -> void:
	for n in mini(ceili(_all.size() / float(ROUND)), _all.size()):
		_next = (_next + 1) % _all.size()
		var one: Array = _all[_next]
		if not is_instance_valid(one[0]):
			_all.remove_at(_next)
			return
		if (one[0] as MeshInstance3D).global_transform != one[1]:
			_all.remove_at(_next)
			_calm(one[0])
			return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var all: bool = cam == null or Engine.get_physics_frames() % FAR_ROUND == 0
	for i in range(_lazy.size() - 1, -1, -1):
		var one: Array = _lazy[i]
		if not is_instance_valid(one[0]) or not is_instance_valid(one[2]):
			_lazy.remove_at(i)
			continue
		var at: Transform3D = (one[0] as Node3D).global_transform * (one[1] as Transform3D)
		var shade: MeshInstance3D = one[2]
		if not all and at.origin.distance_squared_to(cam.global_position) > FAR * FAR:
			continue
		if _gap(at, shade.global_transform, one[3]) > STEP:
			shade.global_transform = at
			if one[6]:
				if Time.get_ticks_msec() - int(one[5]) > OFTEN_TIME:
					one[4] = 0
					one[5] = Time.get_ticks_msec()
				one[4] += 1
				if int(one[4]) > OFTEN:
					shade.top_level = false
					shade.transform = one[1]
					shade.layers = LampGate.LAYER
					_lazy.remove_at(i)


## O ile najwyżej rozeszły się dwa położenia bryły o połowie wymiaru `half`.
static func _gap(a: Transform3D, b: Transform3D, half: Vector3) -> float:
	return a.origin.distance_to(b.origin) + a.basis.x.distance_to(b.basis.x) * half.x + a.basis.y.distance_to(b.basis.y) * half.y \
			+ a.basis.z.distance_to(b.basis.z) * half.z


func _calm(mi: MeshInstance3D) -> void:
	var shade: MeshInstance3D = mi
	var from: Node3D = mi
	var local := Transform3D.IDENTITY
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:   # wspólna bryła cienia (merge_shadows)
		from = mi.get_parent_node_3d()
		local = mi.transform
	else:
		shade = MeshInstance3D.new()
		shade.name = LampGate.SHADE
		shade.mesh = mi.mesh
		shade.material_override = mi.material_override
		for i in mi.get_surface_override_material_count():
			shade.set_surface_override_material(i, mi.get_surface_override_material(i))
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.layers = mi.layers
		shade.visibility_range_end = mi.visibility_range_end
		mi.add_child(shade)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _with_body(mi):
		shade.layers = LampGate.LAYER
		return
	var box: AABB = shade.get_aabb()
	var size: Vector3 = box.size * shade.global_basis.get_scale()
	var less := Vector3.ONE
	for k in 3:
		less[k] = clampf(1.0 - 2.0 * STEP / maxf(size[k], 0.001), LEAST, 1.0)
	local = local * Transform3D(Basis.from_scale(less), box.get_center() * (Vector3.ONE - less))
	shade.top_level = true
	shade.global_transform = from.global_transform * local
	_lazy.append([from, local, shade, box.size * 0.5 + box.get_center().abs(), 0, 0, size[size.max_axis_index()] < SMALL])


## Czy rusza się razem z postacią: ten sam kawałek domu (dziecko Shell albo domu) ma w sobie postać.
func _with_body(mi: Node) -> bool:
	var top: Node = mi
	while top.get_parent() != null and top.get_parent() != _root and top.get_parent().get_parent() != _root:
		top = top.get_parent()
	return get_tree().get_nodes_in_group(LampGate.BODIES).any(func(b: Node) -> bool: return b == top or top.is_ancestor_of(b))
