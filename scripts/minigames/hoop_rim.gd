class_name HoopRim
extends StaticBody3D
## Obręcz kosza, od której piłka się odbija: pierścień z krótkich prętów i łapa do tablicy (strona `back`).
## Używają jej kosz w garażu (GarageRoom) i kosze na boiskach (SportsPitch). Środek obręczy = środek węzła.

var hoop_r: float = 0.30
var rim: float = 0.016              ## grubość obręczy
var back: Vector3 = Vector3.BACK    ## w którą stronę jest tablica

const PARTS: int = 18


func _init(radius: float = 0.30, thick: float = 0.016, board: Vector3 = Vector3.BACK) -> void:
	hoop_r = radius
	rim = thick
	back = board


func _ready() -> void:
	collision_mask = 0
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.35
	for i in PARTS:
		var a: float = TAU * i / PARTS
		var cs := CollisionShape3D.new()
		var rod := CapsuleShape3D.new()
		rod.radius = rim
		rod.height = TAU * hoop_r / PARTS + rim * 2.0
		cs.shape = rod
		cs.transform = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(cos(a), 0, sin(a)) * hoop_r)
		add_child(cs)
	var arm := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.26, 0.03, 0.10)
	arm.shape = box
	arm.transform = Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), back * (hoop_r + 0.03) + Vector3(0, -0.005, 0))
	add_child(arm)


## Czy `item` właśnie przelatuje przez obręcz z góry na dół.
func through(item: RigidBody3D) -> bool:
	var d: Vector3 = to_local(item.global_position)
	return item.linear_velocity.y < -0.4 and absf(d.y) <= 0.16 and Vector2(d.x, d.z).length() <= hoop_r
