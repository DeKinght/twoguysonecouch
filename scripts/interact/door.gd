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
## Dźwięk otwierania i zamykania (3D, przy skrzydle). Pusty = bez dźwięku.
@export var sound: AudioStream
## Gdzie gra dźwięk względem zawiasu (np. środek bramy).
@export var sound_offset: Vector3 = Vector3(0.0, 1.0, 0.0)
@export var label_closed: String = "Otwórz drzwi"
@export var label_open: String = "Zamknij drzwi"
@export_group("Skrzydło")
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

var _closed_rotation: Vector3
var _closed_position: Vector3
var _tween: Tween
var _sound_player: AudioStreamPlayer3D


func _ready() -> void:
	if Engine.is_editor_hint():
		_refresh_preview()
		return
	_closed_rotation = rotation
	_closed_position = position
	if panel == null and panel_size != Vector3.ZERO:
		build_panel(panel_size, panel_offset, panel_material, panel_model)
	if sound != null:
		_sound_player = AudioStreamPlayer3D.new()
		_sound_player.stream = sound
		_sound_player.position = sound_offset  # dziecko zawiasu - jedzie razem ze skrzydłem
		_sound_player.unit_size = 8.0
		_sound_player.max_distance = 45.0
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
	box.size = size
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
	if not is_open and locked_reason != "":
		return locked_reason
	return label_open if is_open else label_closed


func interact() -> void:
	if not is_open and locked_reason != "":
		return
	if multiplayer.is_server():
		_server_toggle()
	else:
		_rpc_request_toggle.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_toggle() -> void:
	if multiplayer.is_server():
		_server_toggle()


func _server_toggle() -> void:
	var open: bool = not is_open
	if open and locked_reason != "":
		return  # host też pilnuje blokady (prośba klienta mogła przyjść z opóźnieniem)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_set_open(open)
	else:
		_rpc_set_open.rpc(open)


@rpc("authority", "call_local", "reliable")
func _rpc_set_open(open: bool) -> void:
	if _sound_player != null and open != is_open:
		_sound_player.play()
	is_open = open
	if _tween != null:
		_tween.kill()
	# Otwarte skrzydło nie ma kolizji: nie blokuje przejścia ani nie zakleszcza graczy
	# (nawet gdyby fizyka nie nadążała za obrotem zawiasu). Włączamy ją po zamknięciu.
	if open:
		_set_solid(false)
	_tween = create_tween().set_trans(transition).set_ease(Tween.EASE_OUT).set_parallel()
	_tween.tween_property(self, "rotation", _closed_rotation + (open_rotation if open else Vector3.ZERO), duration)
	_tween.tween_property(self, "position", _closed_position + (open_offset if open else Vector3.ZERO), duration)
	_tween.chain()
	if not open:
		_tween.tween_callback(func() -> void: _set_solid(not is_open))


## Warstwa 5 (16) = "do użycia": widzi ją tylko promień E (Interactor), gracze i przedmioty nie.
const INTERACT_LAYER: int = 16


func _set_solid(solid: bool) -> void:
	if panel != null:
		panel.collision_layer = (1 | INTERACT_LAYER) if solid else INTERACT_LAYER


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
