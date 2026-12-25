class_name Hearse
extends Node3D
## Karawan-lowrider przed domem pogrzebowym: czarny minivan z floty NPC z trumną na dachu. Po klaksonie (zabawka "karawan") skacze na hydraulice.
## Przód auta = +Z (jak modele floty), koła na ziemi w (0, 0, 0). Kolizje dokłada dom.

const TIME: float = 4.6

@export var extra: PackedScene            ## trumna, szyld, podświetlenie (tools/buildings/grave.py: hearse_kit)

var _body: Node3D
var _t: float = -1.0


func _ready() -> void:
	add_to_group("hearse")
	_body = NpcCars.load_scene("minivan").instantiate()
	add_child(_body)
	NpcCars.apply_paint(_body, 3)
	if extra != null:
		var kit: Node3D = extra.instantiate()
		_body.add_child(kit)
		WalkinShell.dress(kit)
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 120.0
	set_process(false)


func bounce(_roll: int) -> void:
	_t = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	var k: float = clampf(TIME - _t, 0.0, 1.0)
	var beat: float = _t * 1.9
	_body.position.y = 0.16 * absf(sin(PI * beat)) * k
	_body.rotation.x = 0.11 * sin(PI * beat) * k * (1.0 if int(beat) % 4 < 2 else 0.0)
	_body.rotation.z = 0.10 * sin(PI * beat) * k * (0.0 if int(beat) % 4 < 2 else 1.0)
	if _t >= TIME:
		_body.position.y = 0.0
		_body.rotation = Vector3.ZERO
		set_process(false)
