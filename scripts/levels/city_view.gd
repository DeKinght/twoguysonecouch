class_name CityView
extends Node
## Zasięg widzenia w mieście (dziecko WorldGenerator): kamera nie rysuje niczego za pełną mgłą (RenderTuning.city_fog).
## Mgła sama z siebie niczego nie przyspiesza - oszczędza dopiero to ucięcie. Pilnuje każdej kamery, przez którą akurat patrzymy
## (oczy, kamera za autem, minigry), a gdy miasto znika, oddaje im dawny zasięg.

const FAR: float = RenderTuning.FOG_END + 6.0

var _old: Dictionary = {}              ## kamera -> jej zasięg spoza miasta


func _init() -> void:
	name = "CityView"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var c: Camera3D = get_viewport().get_camera_3d()
	if c != null and c.far > FAR:
		_old[c] = c.far
		c.far = FAR


func _exit_tree() -> void:
	for c: Variant in _old:
		if is_instance_valid(c):
			(c as Camera3D).far = _old[c]
	_old.clear()
