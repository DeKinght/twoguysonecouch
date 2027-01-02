class_name RoomTextures
extends Node
## Obrazki wnętrza, do którego daleko, nie zajmują pamięci karty. Kasyno trzyma ich ponad 150 MB, a z ulicy rysuje się tylko jego
## fasada (RenderTuning.limit_range), więc po wczytaniu miasta oddaje je i wczytuje z powrotem w tle, gdy kamera się zbliża.
## Gdy w karcie brakuje pamięci, Windows trzyma bufory obrazu w zwykłym RAM-ie i gra zwalnia dwa-trzy razy.
## Działa tylko na materiałach z obrazkami z `folders` - takich, których nie używa nic poza tym wnętrzem.

const NEAR: float = RenderTuning.INTERIOR_RANGE + 30.0   ## wczytuje, zanim cokolwiek w środku widać (autem to parę sekund)
const FAR: float = NEAR + 25.0
const CHECK_EVERY: float = 0.25
const AT_ONCE: int = 8               ## tyle obrazków na klatkę trafia do materiałów

var place: Node3D
var inside: AABB                     ## w układzie `place`
var folders: PackedStringArray
var here: bool = true                ## obrazki są (albo właśnie się wczytują)

var _slots: Array = []               ## [materiał, numer obrazka, ścieżka]
var _queue: Array = []               ## te, które czekają na wczytanie
var _asked: Dictionary = {}          ## ścieżka -> true: wątek już wczytuje
var _wait: float = 0.3


static func watch(room: Node3D, box: AABB, from: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var t := RoomTextures.new()
	t.name = "RoomTextures"
	t.place = room
	t.inside = box
	t.folders = from
	room.add_child(t)


func _process(delta: float) -> void:
	if not _queue.is_empty():
		_load_some()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	var far: float = INF
	for cam: Camera3D in Couch.eyes():
		far = minf(far, _distance(cam.global_position))
	if far == INF:
		return
	if here and far > FAR:
		let_go()
	elif not here and far < NEAR:
		bring_back()


func _distance(point: Vector3) -> float:
	var p: Vector3 = place.global_transform.affine_inverse() * point
	return p.distance_to(p.clamp(inside.position, inside.end))


## Materiały zbieramy za każdym razem od nowa: gry i ozdoby podmieniają je w trakcie.
func let_go() -> void:
	here = false
	_queue.clear()
	_slots.clear()
	var outside: Dictionary = {}     # materiały fasady: widać je z daleka
	var found: Dictionary = {}
	var to_place: Transform3D = place.global_transform.affine_inverse()
	for geo: GeometryInstance3D in place.find_children("*", "GeometryInstance3D", true, false):
		var hidden: bool = geo.visibility_range_end > 0.0 and geo.visibility_range_end <= RenderTuning.INTERIOR_RANGE \
				and inside.encloses(to_place * geo.global_transform * geo.get_aabb())
		for m: Material in _materials(geo):
			if hidden:
				found[m] = true
			else:
				outside[m] = true
	for m: Material in found:
		if outside.has(m) or not m is BaseMaterial3D:
			continue
		for i: int in BaseMaterial3D.TEXTURE_MAX:
			var t: Texture2D = (m as BaseMaterial3D).get_texture(i)
			if t != null and _ours(t.resource_path):
				_slots.append([m, i, t.resource_path])
				(m as BaseMaterial3D).set_texture(i, null)


func bring_back() -> void:
	here = true
	_queue = _slots.duplicate()


func _ours(path: String) -> bool:
	for f: String in folders:
		if path.begins_with(f):
			return true
	return false


func _load_some() -> void:
	var done: int = 0
	var i: int = 0
	while i < _queue.size() and done < AT_ONCE:
		var path: String = _queue[i][2]
		if not _asked.has(path):
			_asked[path] = true
			if ResourceLoader.load_threaded_request(path) != OK:
				_queue.remove_at(i)
				continue
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			i += 1
			continue
		var t := ResourceLoader.load_threaded_get(path) as Texture2D
		for k in range(_queue.size() - 1, i - 1, -1):            # ten sam obrazek w kilku materiałach
			if _queue[k][2] == path:
				var m: BaseMaterial3D = _queue[k][0]
				if m.get_texture(_queue[k][1]) == null:          # bęben automatu mógł w międzyczasie dostać swój
					m.set_texture(_queue[k][1], t)
				_queue.remove_at(k)
		_asked.erase(path)
		done += 1


func _exit_tree() -> void:
	for path: String in _asked:                                # wątek musi oddać to, o co go prosiliśmy
		ResourceLoader.load_threaded_get(path)
	_asked.clear()


static func _materials(geo: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if geo.material_override != null:
		out.append(geo.material_override)
	if geo.material_overlay != null:
		out.append(geo.material_overlay)
	var mesh: Mesh = null
	if geo is MeshInstance3D:
		mesh = (geo as MeshInstance3D).mesh
		for s in (geo as MeshInstance3D).get_surface_override_material_count():
			if (geo as MeshInstance3D).get_surface_override_material(s) != null:
				out.append((geo as MeshInstance3D).get_surface_override_material(s))
	elif geo is MultiMeshInstance3D and (geo as MultiMeshInstance3D).multimesh != null:
		mesh = (geo as MultiMeshInstance3D).multimesh.mesh
	if mesh != null:
		for s in mesh.get_surface_count():
			if mesh.surface_get_material(s) != null:
				out.append(mesh.surface_get_material(s))
	return out
