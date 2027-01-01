class_name CityView
extends Node
## Zasięg widzenia w mieście (dziecko WorldGenerator): kamera nie rysuje niczego za pełną mgłą (RenderTuning.city_fog).
## Mgła sama z siebie niczego nie przyspiesza - oszczędza dopiero to ucięcie. Pilnuje każdej kamery, przez którą akurat patrzymy
## (oczy, kamera za autem, minigry), a gdy miasto znika, oddaje im dawny zasięg.

static func far() -> float:
	return Settings.fog_far + 6.0


var _old: Dictionary = {}              ## kamera -> jej zasięg spoza miasta


func _init() -> void:
	name = "CityView"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var c: Camera3D = get_viewport().get_camera_3d()
	if c == null:
		return
	if c.far > far() and not _old.has(c):
		_old[c] = c.far
	if _old.has(c):
		c.far = minf(_old[c], far())


func _exit_tree() -> void:
	for c: Variant in _old:
		if is_instance_valid(c):
			(c as Camera3D).far = _old[c]
	_old.clear()
