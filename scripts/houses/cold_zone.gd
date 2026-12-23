class_name ColdZone
extends Node3D
## Mroźne pomieszczenie (komora chłodni): mrożonki w środku nie topnieją, a rozmrażane marzną z powrotem.
## Środek podstawy strefy = pozycja węzła.

const GROUP := "cold_zones"

@export var size: Vector3 = Vector3(8.0, 3.2, 6.0)


func _ready() -> void:
	add_to_group(GROUP)


func holds(point: Vector3) -> bool:
	var p: Vector3 = to_local(point)
	return absf(p.x) <= size.x * 0.5 and absf(p.z) <= size.z * 0.5 and p.y >= -0.3 and p.y <= size.y


static func is_cold(node: Node3D, point: Vector3) -> bool:
	for zone: ColdZone in node.get_tree().get_nodes_in_group(GROUP):
		if zone.holds(point):
			return true
	return false
