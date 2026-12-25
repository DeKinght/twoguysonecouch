class_name Drift
extends Node3D
## Coś, co pływa: model powoli się obraca i kołysze (płatki w mlecznym jacuzzi).

@export var model: PackedScene
@export var turn: float = 0.12            ## [rad/s]
@export var bob: float = 0.006

var _t: float = 0.0


func _ready() -> void:
	var n: Node3D = model.instantiate()
	add_child(n)
	WalkinShell.dress(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 26.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_t += delta
	var n := get_child(0) as Node3D
	n.rotation.y = _t * turn
	n.position.y = sin(_t * 1.7) * bob
