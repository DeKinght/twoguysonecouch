class_name LampGate
extends Node
## Lampa z cieniem rysuje całą swoją okolicę od nowa (sześć stron), gdy w jej zasięgu coś się rusza - a żywa postać rusza się
## zawsze, choćby tylko oddychała. Jeden gracz w Siedzibie odświeżał tak co klatkę 10 z 12 lamp, także te za ścianą i na
## piętrze. One i tak go nie oświetlają, więc dopóki żadnej postaci "nie widzą", nie muszą o postaciach wiedzieć.

const LAYER: int = 1 << 10            ## warstwa renderowania postaci (własna postać gracza ma Player.OWN_BODY_LAYER)
const LAMPS: String = "gated_lamps"
const BODIES: String = "gated_bodies"
const ROUND: int = 8                  ## tyle kroków fizyki trwa obejście wszystkich lamp
const REACH: float = 1.5              ## zapas zasięgu: postać dojdzie tu przed następnym sprawdzeniem [m]
const SIDE: float = 0.9               ## punkty po bokach postaci - lampa ma ją zobaczyć, zanim wyjdzie zza rogu [m]
const HOLD: int = 800                 ## tak długo lampa jeszcze pamięta postać [ms]
const HEIGHTS: Array[float] = [1.0, 1.75, 0.15]

const WALLS: int = 1 << 20            ## warstwa fizyki: ściany i stropy tylko dla tych promieni, nic innego ich nie dotyka
const WALL: float = 0.04              ## mniejsze trójkąty (listwy, śruby) nic nie zasłaniają, a wydłużały wczytywanie [podwójne m2]

var _next: int = 0
var _ray := PhysicsRayQueryParameters3D.new()


## Postać `body` (stopy w jej początku): jej siatki idą na wspólną warstwę.
static func mark(body: Node3D) -> void:
	body.add_to_group(BODIES)
	for node: Node in body.find_children("*", "GeometryInstance3D", true, false):
		if (node as GeometryInstance3D).layers == 1:
			(node as GeometryInstance3D).layers = LAYER


## Ściany pod `root` jako zasłony: dokładnie te bryły, z których lampy liczą cień. Zwykłe kolizje są grubsze (barierki, szyby,
## meble) i zasłaniałyby postać, na którą lampa naprawdę świeci. Bez zasłon lampa zawsze widzi postać.
static func add_walls(root: Node3D, meshes: Array[MeshInstance3D]) -> void:
	if meshes.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "ZaslonyLamp"
	body.collision_layer = WALLS
	body.collision_mask = 0
	root.add_child(body)
	var walls := PackedVector3Array()
	for mi: MeshInstance3D in meshes:
		var faces: PackedVector3Array = body.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			if (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length_squared() > WALL * WALL:
				walls.append(faces[i])
				walls.append(faces[i + 1])
				walls.append(faces[i + 2])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(walls)
	var at := CollisionShape3D.new()
	at.shape = shape
	body.add_child(at)


func _ready() -> void:
	_ray.collision_mask = WALLS


func _physics_process(_delta: float) -> void:
	var lamps: Array[Node] = get_tree().get_nodes_in_group(LAMPS)
	if lamps.is_empty():
		return
	var bodies: Array[Node] = get_tree().get_nodes_in_group(BODIES)
	for k in ceili(float(lamps.size()) / ROUND):
		_next = (_next + 1) % lamps.size()
		_check(lamps[_next] as Light3D, bodies)


func _check(lamp: Light3D, bodies: Array[Node]) -> void:
	if not lamp.is_visible_in_tree():
		return
	var now: int = Time.get_ticks_msec()
	if bodies.any(sees.bind(lamp)):
		lamp.set_meta(&"seen", now)      # kiedy ostatnio widziała postać
	var layers: int = Player.OWN_BODY_LAYER | LAYER
	var mask: int = lamp.light_cull_mask | layers if now - int(lamp.get_meta(&"seen", -HOLD)) < HOLD else lamp.light_cull_mask & ~layers
	if mask != lamp.light_cull_mask:
		lamp.light_cull_mask = mask


## Czy lampa może oświetlać postać.
func sees(body: Node3D, lamp: Light3D) -> bool:
	var at: Vector3 = body.global_position
	var from: Vector3 = lamp.global_position
	var reach: float = ((lamp as OmniLight3D).omni_range if lamp is OmniLight3D else (lamp as SpotLight3D).spot_range) + REACH
	if from.distance_squared_to(at.move_toward(at + Vector3.UP * 1.8, clampf(from.y - at.y, 0.0, 1.8))) > reach * reach or not body.is_visible_in_tree():
		return false
	if body.has_method(&"is_down") and body.is_down():
		return true   # leżąca postać bywa daleko od swojego środka
	var side: Vector3 = Vector3(at.z - from.z, 0.0, from.x - at.x).normalized() * SIDE
	var space: PhysicsDirectSpaceState3D = lamp.get_world_3d().direct_space_state
	for h: float in HEIGHTS:
		for off: Vector3 in [Vector3.ZERO, side, -side]:
			_ray.to = at + off + Vector3.UP * h
			_ray.from = from.move_toward(_ray.to, 0.5)   # klosz i uchwyt lampy to nie zasłona
			if space.intersect_ray(_ray).is_empty():
				return true
	return false
