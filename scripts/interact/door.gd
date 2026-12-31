@tool
class_name Door
extends Node3D
## Drzwi / brama otwierane klawiszem "Użyj" (domyślnie E).
##
## Ten węzeł to ZAWIAS: skrzydło (AnimatableBody3D - popycha graczy i przedmioty)
## jest jego dzieckiem, a otwieranie obraca zawias o `open_rotation`.
## Stan trzyma host i rozsyła wszystkim. Węzeł musi mieć tę samą nazwę/ścieżkę
## u każdego gracza (tworzymy go deterministycznie w skrypcie poziomu).
##
## W SCENIE (ułożone ręcznie w edytorze): ustaw panel_size (i ewentualnie panel_offset,
## panel_material, panel_model) - skrzydło zbuduje się samo przy starcie i będzie widoczne
## w edytorze jako podgląd.

@export var open_rotation: Vector3 = Vector3(0.0, deg_to_rad(-100.0), 0.0)
## Przesunięcie przy otwieraniu (np. brama rolowana wjeżdża w górę, w ścianę).
@export var open_offset: Vector3 = Vector3.ZERO
@export var duration: float = 0.45
## Krzywa ruchu (domyślnie szybki start i hamowanie; brama: równy ruch pod dźwięk).
@export var transition: Tween.TransitionType = Tween.TRANS_CUBIC
## Jeden dźwięk na cały ruch w obie strony (np. turkot bramy). Pusty = osobne dźwięki niżej.
@export var sound: AudioStream
## Dźwięk otwierania (klamka) i zamykania (trzask). Puste = drewniane drzwi domowe.
@export var sound_open: AudioStream
@export var sound_close: AudioStream
## Gdzie gra dźwięk względem zawiasu (np. środek bramy).
@export var sound_offset: Vector3 = Vector3(0.0, 1.0, 0.0)
@export var label_closed: String = "Open the door"
@export var label_open: String = "Close the door"
@export_group("Wing")
## Rozmiar skrzydła [m] (X grubość, Y wysokość, Z szerokość od zawiasu). Zero = buduje skrypt.
@export var panel_size: Vector3 = Vector3.ZERO:
	set(v):
		panel_size = v
		_refresh_preview()
## Środek skrzydła względem zawiasu.
@export var panel_offset: Vector3 = Vector3.ZERO:
	set(v):
		panel_offset = v
		_refresh_preview()
@export var panel_material: Material:
	set(v):
		panel_material = v
		_refresh_preview()
## Opcjonalny model skrzydła (.glb), rozciągany do panel_size.
@export_file("*.glb", "*.gltf") var panel_model: String = "":
	set(v):
		panel_model = v
		_refresh_preview()

var is_open: bool = false
## Niepusty = drzwi nie dają się otworzyć, a pod E widać ten powód (np. brama garażu bez
## przyjętego zlecenia - za nią nie ma jeszcze miasta). Zamknąć zawsze można.
var locked_reason: String = ""
var panel: AnimatableBody3D
## Zamek do otwarcia wytrychem / łomem (włamanie, HeistLock); null = zwykłe drzwi.
var lock: HeistLock = null

## Po której stronie stoi otwarte skrzydło: 1 = jak open_rotation, -1 = na drugą stronę.
## Drzwi otwierają się OD gracza, więc z meblem w rękach zawsze można odchylić je z drogi.
var swing: float = 1.0

var _closed_rotation: Vector3
var _closed_position: Vector3
var _tween: Tween
var _moved: bool = false                 ## ktoś już je ruszał
var _sound_player: AudioStreamPlayer3D

const WOOD_OPEN: String = "res://assets/audio/doors/wood_open.wav"
const WOOD_CLOSE: String = "res://assets/audio/doors/wood_close.wav"
## Trzask zamykania rusza po tej części ruchu - wtedy skrzydło dochodzi do ościeżnicy.
const CLOSE_SOUND_AT: float = 0.5
## Kolizja skrzydła: sama płyta. Rozmiar modelu obejmuje klamki - inaczej otwarte drzwi zwężałyby przejście.
const SOLID_THICKNESS: float = 0.05


func _ready() -> void:
	set_physics_process(false)
	if Engine.is_editor_hint():
		_refresh_preview()
		return
	_closed_rotation = rotation
	_closed_position = position
	if panel == null and panel_size != Vector3.ZERO:
		build_panel(panel_size, panel_offset, panel_material, panel_model)
	_sound_player = AudioStreamPlayer3D.new()
	_sound_player.name = "Sound"
	_sound_player.position = sound_offset  # dziecko zawiasu - jedzie razem ze skrzydłem
	if sound != null:  # brama: głośna, słychać ją z daleka
		_sound_player.stream = sound
		_sound_player.unit_size = 8.0
		_sound_player.max_distance = 45.0
	else:
		if sound_open == null:
			sound_open = load(WOOD_OPEN) as AudioStream
		if sound_close == null:
			sound_close = load(WOOD_CLOSE) as AudioStream
		_sound_player.unit_size = 4.0
		_sound_player.max_distance = 25.0
		_sound_player.volume_db = -4.0
	add_child(_sound_player)


## Podgląd skrzydła w edytorze (bez właściciela - nie zapisuje się w scenie).
func _refresh_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var old: Node = get_node_or_null("Panel")
	if old != null:
		old.free()
	panel = null
	if panel_size != Vector3.ZERO:
		build_panel(panel_size, panel_offset, panel_material, panel_model)


## Buduje skrzydło: prostopadłościan `size` przesunięty o `offset` od zawiasu.
## model_path: opcjonalny model (.glb) dopasowany do rozmiaru skrzydła.
func build_panel(size: Vector3, offset: Vector3, material: Material, model_path: String = "") -> AnimatableBody3D:
	panel = AnimatableBody3D.new()
	panel.name = "Panel"
	panel.sync_to_physics = false  # inaczej bryła zostaje w miejscu, gdy obraca się zawias (rodzic)
	if material == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.42, 0.3, 0.2)
		material = fallback
	panel.position = offset
	panel.collision_layer = 1 | INTERACT_LAYER  # świat (blokuje) + "do użycia" (widzi E)
	panel.collision_mask = 0
	add_child(panel)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(minf(size.x, SOLID_THICKNESS), size.y, size.z)
	shape.shape = box
	panel.add_child(shape)

	if not _add_model(model_path, size):
		var mesh := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = size
		mesh.mesh = box_mesh
		mesh.material_override = material
		panel.add_child(mesh)
	return panel


## Skrzydło z gotowej siatki (np. drzwi wymodelowane w budynku): `visual` przechodzi pod
## skrzydło bez zmiany położenia w świecie, hitbox = jego obrys. Zawias musi już być w drzewie
## i na swoim miejscu.
func adopt_wing(visual: Node3D) -> AnimatableBody3D:
	panel = AnimatableBody3D.new()
	panel.name = "Panel"
	panel.sync_to_physics = false  # inaczej bryła zostaje w miejscu, gdy obraca się zawias (rodzic)
	panel.collision_layer = 1 | INTERACT_LAYER
	panel.collision_mask = 0
	add_child(panel)
	visual.reparent(panel, true)
	var bounds: AABB = _mesh_aabb(visual)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = bounds.size
	shape.shape = box
	shape.position = bounds.get_center()
	panel.add_child(shape)
	return panel


func interact_text() -> String:
	if not is_open and lock != null and lock.locked:
		return lock.interact_text()
	if not is_open and locked_reason != "":
		return locked_reason
	return label_open if is_open else label_closed


func interact() -> void:
	if not is_open and lock != null and lock.locked:
		lock.interact()
		return
	if not is_open and locked_reason != "":
		return
	var camera: Camera3D = get_viewport().get_camera_3d()      # oczy gracza, który wcisnął E
	var from: Vector3 = camera.global_position if camera != null else Vector3.INF
	if multiplayer.is_server():
		_server_toggle(from)
	else:
		_rpc_request_toggle.rpc_id(1, from)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_toggle(from: Vector3) -> void:
	if multiplayer.is_server():
		_server_toggle(from)


## `from` - gdzie stoi otwierający (INF = nikt: skrzydło idzie w swoją stronę).
func _server_toggle(from: Vector3 = Vector3.INF) -> void:
	var open: bool = not is_open
	var side: float = _side_away(from) if open else swing
	if open and lock != null and lock.locked:
		return
	HeistSession.noise(global_position + Vector3.UP, 0.035, "drzwi")
	if open and locked_reason != "":
		return  # host też pilnuje blokady (prośba klienta mogła przyjść z opóźnieniem)
	WorldGenerator.tell_crew(self, &"_rpc_set_open", [open, side])


## Host: gość dopiero teraz ma te drzwi u siebie.
func catch_up(peer: int) -> void:
	if lock != null and not lock.locked:
		lock._rpc_open.rpc_id(peer, "klucz")
	if _moved:
		_rpc_set_open.rpc_id(peer, is_open, swing)


@rpc("authority", "call_local", "reliable")
func _rpc_set_open(open: bool, side: float = 1.0) -> void:
	swing = side
	_moved = true
	var changed: bool = open != is_open
	is_open = open
	if _tween != null:
		_tween.kill()
	# W ruchu skrzydło nie ma kolizji, żeby nikogo nie zakleszczyło o ścianę. Zatrzymane (otwarte
	# albo zamknięte) znów jest twarde - jak tylko nikt w nim nie stoi.
	_set_solid(false)
	set_physics_process(false)
	_tween = create_tween().set_trans(transition).set_ease(Tween.EASE_OUT).set_parallel()
	_tween.tween_property(self, "rotation", _closed_rotation + (open_rotation * swing if open else Vector3.ZERO), duration)
	_tween.tween_property(self, "position", _closed_position + (open_offset if open else Vector3.ZERO), duration)
	if changed and _sound_player != null:
		if sound != null:
			_sound_player.play()
		elif open:
			_play_swing(sound_open)
		else:
			_tween.tween_callback(_play_swing.bind(sound_close)).set_delay(duration * CLOSE_SOUND_AT)
	_tween.chain().tween_callback(func() -> void: set_physics_process(true))


## Strona, na którą skrzydło odchyla się od otwierającego, o ile nie wejdzie tam w ścianę.
func _side_away(from: Vector3) -> float:
	if panel == null or not from.is_finite() or sound != null or absf(open_rotation.y) < 0.5:
		return 1.0      # bramy mają jedną stronę
	var closed: Transform3D = _closed_pose()
	var at: Vector3 = closed.affine_inverse() * from
	var into: Vector3 = Basis(Vector3.UP, open_rotation.y * 0.5) * Vector3(0.0, 0.0, 1.0)
	var side: float = -1.0 if at.x * into.x > 0.0 else 1.0
	return -side if _wall_at(closed, side) and not _wall_at(closed, -side) else side


func _closed_pose() -> Transform3D:
	var closed := Transform3D(Basis.from_euler(_closed_rotation), _closed_position)
	return (get_parent() as Node3D).global_transform * closed if get_parent() is Node3D else closed


## Czy skrzydło zmieści się otwarte na daną stronę (1 / -1).
func can_swing(side: float) -> bool:
	return sound == null and not _wall_at(_closed_pose(), side)


## Środek przejścia (niezależnie od tego, jak stoi skrzydło).
func doorway() -> Vector3:
	return _closed_pose() * panel_offset


## Czy w przejściu nikt i nic nie stoi - da się zamknąć.
func can_close() -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(0.1, panel_size.y * 0.95, panel_size.z * 0.92)      # gazety przy framudze nie przeszkadzają
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = _closed_pose() * Transform3D(Basis.IDENTITY, panel_offset)
	query.collision_mask = 4 | Player.PLAYERS_LAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Czy otwarte skrzydło weszłoby w coś nieruchomego (ściana, blat).
func _wall_at(closed: Transform3D, side: float) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(0.03, panel_size.y * 0.6, panel_size.z * 0.7)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = closed * Transform3D(Basis.from_euler(open_rotation * side), Vector3.ZERO) \
		* Transform3D(Basis.IDENTITY, panel_offset + Vector3(0.0, panel_size.y * 0.1, panel_size.z * 0.1))
	query.collision_mask = 1
	query.exclude = [panel.get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		if hit["collider"] is StaticBody3D:
			return true
	return false


## Skrzydło jest w ruchu (np. kontrolka na przełączniku bramy).
func is_moving() -> bool:
	return _tween != null and _tween.is_running()


func _play_swing(stream: AudioStream) -> void:
	_sound_player.stream = stream
	_sound_player.pitch_scale = randf_range(0.94, 1.06)  # żeby nie brzmiało za każdym razem tak samo
	_sound_player.play()


## Po zatrzymaniu skrzydła: czeka, aż będzie wolne od graczy, przedmiotów i aut, i włącza kolizję.
func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or panel == null:
		set_physics_process(false)
		return
	if not _panel_occupied():
		_set_solid(true)
		set_physics_process(false)


func _panel_occupied() -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for child in panel.get_children():
		var shape := child as CollisionShape3D
		if shape == null:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape.shape
		query.transform = shape.global_transform
		query.collision_mask = 1 | 4 | Player.PLAYERS_LAYER
		query.exclude = [panel.get_rid()]
		for hit: Dictionary in space.intersect_shape(query, 32):
			if hit["collider"] is CharacterBody3D or hit["collider"] is RigidBody3D:
				return true
	return false


## Warstwa 5 (16) = "do użycia": widzi ją tylko promień E (Interactor), gracze i przedmioty nie.
const INTERACT_LAYER: int = 16
## Otwarte, twarde skrzydło: zatrzymuje graczy, przedmioty i ragdolle. Osobna warstwa, bo klient
## zlecenia (NPC) chodzi trasą liczoną tak, jakby drzwi nie było - o otwarte nie może się blokować.
const OPEN_LAYER: int = 1 << 16


func _set_solid(solid: bool) -> void:
	if panel != null:
		panel.collision_layer = INTERACT_LAYER | ((OPEN_LAYER if is_open else 1) if solid else 0)


## Wstawia model i rozciąga go do rozmiaru skrzydła. Zwraca false, jeśli modelu nie ma.
func _add_model(model_path: String, size: Vector3) -> bool:
	if model_path == "" or not ResourceLoader.exists(model_path):
		return false
	var visual: Node3D = (load(model_path) as PackedScene).instantiate()
	panel.add_child(visual)
	var bounds: AABB = _mesh_aabb(visual)
	if bounds.size.x < 0.001 or bounds.size.y < 0.001 or bounds.size.z < 0.001:
		visual.queue_free()
		return false
	# Najdłuższy poziomy wymiar modelu = szerokość skrzydła (oś Z zawiasu).
	var model_width_is_x: bool = bounds.size.x >= bounds.size.z
	if model_width_is_x:
		visual.rotation.y = PI / 2.0
		bounds = _mesh_aabb(visual)
	visual.scale = Vector3(size.x / bounds.size.x, size.y / bounds.size.y, size.z / bounds.size.z)
	bounds = _mesh_aabb(visual)
	visual.position -= bounds.get_center()
	return true


func _mesh_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first: bool = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var t := Transform3D.IDENTITY
			var n: Node = node
			while n != panel and n is Node3D:
				t = (n as Node3D).transform * t
				n = n.get_parent()
			var box: AABB = t * (node as MeshInstance3D).get_aabb()
			result = box if first else result.merge(box)
			first = false
		stack.append_array(node.get_children())
	return result
