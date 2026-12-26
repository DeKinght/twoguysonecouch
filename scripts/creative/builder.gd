class_name Builder
extends Node
## Stawianie mebli w trybie kreatywnym (tylko własna postać): B otwiera listę (FurnitureScreen), wybrany mebel stoi pod
## celownikiem jako podgląd, LPM stawia, kółko obraca, PPM albo Esc chowa. Z usuwa mebel z listy, na który się patrzy.
## Celownik na ścianie dosuwa mebel do ściany, na blacie stawia na blacie.

const TURN: float = PI / 12.0
const DROP: float = 60.0              ## tak daleko w dół szukamy podłogi, gdy celownik nic nie trafia
const LIFTS: Array[float] = [0.005, 0.06, 0.16, 0.35]   ## na nierównym mebel startuje trochę wyżej i sam osiada
const REPEAT: float = 0.18
const GOOD := Color(0.35, 1.0, 0.45, 0.13)
const BAD := Color(1.0, 0.2, 0.15, 0.62)

var player: Player
var choice: Dictionary = {}           ## wybrany mebel {kind, model, name}, {} = nic
var fits: bool = false
var _ghost: Node3D
var _tint: StandardMaterial3D
var _frame: PlacementGuide            ## przerywany kontur, taki sam jak przy miejscach na meble w zleceniu
var _shapes: Array = []               ## bryły mebla jak w Grabbable (ItemShapes albo pudło)
var _size: Vector3
var _yaw: float = 0.0
var _at: Transform3D
var _wait: float = 0.0


## Mebel jest wybrany: LPM stawia, więc chwytanie i sprzęt z kieszeni czekają.
func active() -> bool:
	return not choice.is_empty()


func _exit_tree() -> void:
	stop()


func pick(item: Dictionary) -> void:
	stop()
	player.grabber.release()
	choice = item
	_yaw = snappedf(player.rotation.y, PI / 2)       # przodem do gracza, równo ze ścianami
	_ghost = Node3D.new()
	_ghost.top_level = true
	var model := (load(ItemCatalog.model_path(item["model"])) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * ItemCatalog.model_scale(item["model"])
	_ghost.add_child(model)
	var box: AABB = ItemCatalog.model_aabb(item["model"])
	model.position = -box.get_center()
	_size = box.size
	_tint = StandardMaterial3D.new()
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.albedo_color = GOOD
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = _tint
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_frame = PlacementGuide.new()
	_ghost.add_child(_frame)
	_frame.setup(item["model"], "", _size, 1.0)      # bez drugiego ducha w środku
	add_child(_ghost)
	_ghost.visible = false
	_shapes = ItemShapes.for_model(load(ItemCatalog.model_path(item["model"])), _size)
	if _shapes.is_empty():
		var whole := BoxShape3D.new()
		whole.size = _size - Vector3.ONE * 0.01
		_shapes = [whole]
	_wait = REPEAT


func stop() -> void:
	choice = {}
	fits = false
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


func open_list() -> void:
	player.grabber.release()
	var screen := FurnitureScreen.new()
	screen.builder = self
	get_tree().current_scene.add_child(screen)


## Mebel z listy, na który patrzy gracz, albo null.
func aimed_piece() -> Grabbable:
	var build := BuildWorld.of(get_tree())
	if build == null or not Company.creative:
		return null
	var hit: Dictionary = _ray(player.camera.global_position, -player.camera.global_basis.z * BuildWorld.REACH)
	return hit["collider"] as Grabbable if not hit.is_empty() and build.owns(hit["collider"]) else null


func _input(event: InputEvent) -> void:
	if not active() or Settings.input_blocked():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("rotate"):
		stop()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_yaw = wrapf(_yaw + (TURN if event.button_index == MOUSE_BUTTON_WHEEL_UP else -TURN), -PI, PI)
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_wait -= delta
	var can: bool = Company.creative and player.vehicle == null and player.minigame == null and not player.is_down() and not player.cuffed and player.gear.couch == null
	if not can:
		if active():
			stop()
		return
	if Settings.input_blocked():
		if _ghost != null:
			_ghost.visible = false
		return
	if Input.is_action_just_pressed("build"):
		open_list()
		return
	if Input.is_action_just_pressed("build_remove"):
		var it: Grabbable = aimed_piece()
		if it != null:
			BuildWorld.of(get_tree()).request_remove(it)
		return
	if not active():
		return
	fits = _aim()
	_ghost.visible = _at.origin.is_finite()
	if _ghost.visible:
		_ghost.global_transform = _at
	_tint.albedo_color = GOOD if fits else BAD
	_frame.paint(PlacementGuide.COLOR_DONE if fits else Color(BAD, 0.95))
	if fits and _wait <= 0.0 and Input.is_action_just_pressed("grab"):
		_wait = REPEAT
		BuildWorld.of(get_tree()).request_place(choice["kind"], choice["model"], _at)


func _ray(from: Vector3, way: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + way, 1 | 4 | Door.OPEN_LAYER)
	q.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(q)


## Ustawia _at pod celownikiem; zwraca, czy mebel się tam mieści.
func _aim() -> bool:
	var from: Vector3 = player.camera.global_position
	var way: Vector3 = -player.camera.global_basis.z
	var turn := Basis(Vector3.UP, _yaw)
	var hit: Dictionary = _ray(from, way * BuildWorld.REACH)
	var spot: Vector3 = from + way * BuildWorld.REACH
	if not hit.is_empty():
		spot = hit["position"]
		var n: Vector3 = hit["normal"]
		if n.y < 0.6:
			# Ściana albo sufit: odsuwamy się o połowę mebla i szukamy podłogi pod spodem.
			var off := Vector3(n.x, 0, n.z).normalized()
			spot += off * (absf(turn.x.dot(off)) * _size.x * 0.5 + absf(turn.z.dot(off)) * _size.z * 0.5 + 0.02) + Vector3.DOWN * 0.02
			hit = {}
	if hit.is_empty():
		hit = _ray(spot, Vector3.DOWN * DROP)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.6:
			_at = Transform3D(turn, spot)
			return false
		spot = hit["position"]
	for lift: float in LIFTS:
		_at = Transform3D(turn, spot + Vector3.UP * (_size.y * 0.5 + lift))
		if _free(_at):
			return spot.distance_to(player.global_position) < BuildWorld.REACH + BuildWorld.SLACK * 0.5
	_at.origin = spot + Vector3.UP * (_size.y * 0.5 + LIFTS[0])
	return false


func _free(xf: Transform3D) -> bool:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.transform = xf.translated(Vector3.UP * 0.02)   # sama podłoga pod spodem się nie liczy
	q.collision_mask = 1 | 4 | Player.PLAYERS_LAYER | Door.OPEN_LAYER | GardenProps.PROP_LAYER
	for shape: Shape3D in _shapes:
		q.shape = shape
		if not space.intersect_shape(q, 1).is_empty():
			return false
	return true
