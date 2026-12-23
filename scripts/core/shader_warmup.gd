class_name ShaderWarmup
extends RefCounted
## Rozgrzewka shaderów zaraz po wygenerowaniu miasta (pod ekranem wczytywania).
##
## Nowe miasto to kilkadziesiąt nowych potoków graficznych (materiały budynków, ogrodów, aut,
## przebiegi cieni). Godot kompiluje je w tle dopiero wtedy, gdy rzecz pierwszy raz trafi
## na ekran, a do tego czasu rysuje ją wolniejszym "ubershaderem" - stąd kilka(naście) sekund
## przycinek po wyjeździe z Siedziby i krótkie spadki, gdy w kadr wjeżdża coś nowego.
## Tu niewidoczna mała kamera (osobny SubViewport w tym samym świecie 3D, z tymi samymi
## światłami, cieniami i mgłą) ogląda miasto z kilku miejsc, a potem czekamy, aż kompilacja
## ucichnie. Na serwerze bez okna i w rendererze Compatibility nic nie robi.

const SIZE := Vector2i(256, 144)
## Wysokość i pochylenie kamery: z poziomu ulicy widać fasady, ogrody i auta, a daleki
## zasięg łapie też horyzont (port, obwodnica, wzgórza).
const HEIGHT: float = 9.0
const PITCH_DEG: float = -16.0
const FAR: float = 700.0
## Odstęp punktów obserwacyjnych [m] (siatka na całym mieście, najwyżej GRID_MAX x GRID_MAX).
const SPACING: float = 130.0
const GRID_MAX: int = 4
## Po obejrzeniu: czekamy, aż przez tyle klatek z rzędu nic nowego się nie skompiluje...
const CALM_FRAMES: int = 12
## ...ale nie dłużej niż tyle (cała rozgrzewka) [ms].
const MAX_TIME_MS: int = 7000

const _INFO: Array[int] = [
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
]


## Ile potoków graficznych skompilowano od startu gry (licznik F3 też z tego korzysta).
static func compilations() -> int:
	var n: int = 0
	for k: int in _INFO:
		n += RenderingServer.get_rendering_info(k)
	return n


static func available() -> bool:
	return DisplayServer.get_name() != "headless" and RenderingServer.get_rendering_device() != null


## `city` - węzeł miasta, `area` - prostokąt miasta w jego układzie (XZ).
## Wywołanie: await ShaderWarmup.run(world, world.city_rect())
static func run(city: Node3D, area: Rect2) -> void:
	if not available() or city == null or not city.is_inside_tree():
		return
	var tree: SceneTree = city.get_tree()
	var start: int = Time.get_ticks_msec()
	var view := SubViewport.new()
	view.name = "ShaderWarmup"
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.far = FAR
	view.add_child(cam)
	city.add_child(view)
	cam.make_current()

	var nx: int = clampi(ceili(area.size.x / SPACING), 1, GRID_MAX)
	var nz: int = clampi(ceili(area.size.y / SPACING), 1, GRID_MAX)
	for ix in nx:
		for iz in nz:
			var p := Vector2(area.position.x + area.size.x * (ix + 0.5) / nx,
					area.position.y + area.size.y * (iz + 0.5) / nz)
			for yaw: float in [0.0, 90.0, 180.0, 270.0]:
				if not is_instance_valid(city) or Time.get_ticks_msec() - start > MAX_TIME_MS:
					_finish(view)
					return
				cam.global_position = city.to_global(Vector3(p.x, HEIGHT, p.y))
				cam.global_rotation = Vector3(deg_to_rad(PITCH_DEG), deg_to_rad(yaw), 0.0)
				await tree.process_frame

	# Kompilacja idzie w tle - czekamy, aż licznik przestanie rosnąć.
	var last: int = -1
	var calm: int = 0
	while calm < CALM_FRAMES and Time.get_ticks_msec() - start < MAX_TIME_MS:
		await tree.process_frame
		if not is_instance_valid(city):
			return
		var now: int = compilations()
		calm = calm + 1 if now == last else 0
		last = now
	_finish(view)


## Czeka, aż ucichnie kompilacja tego, co już widać na ekranie (krótko, najwyżej `limit` ms).
static func settle(tree: SceneTree, limit: int = 2500) -> void:
	var start: int = Time.get_ticks_msec()
	var last: int = -1
	var calm: int = 0
	while available() and calm < CALM_FRAMES and Time.get_ticks_msec() - start < limit:
		await tree.process_frame
		var now: int = compilations()
		calm = calm + 1 if now == last else 0
		last = now


static func _finish(view: SubViewport) -> void:
	if is_instance_valid(view):
		view.queue_free()
