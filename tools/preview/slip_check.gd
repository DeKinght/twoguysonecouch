extends Node3D
## Śliska plama: gracz traci przyczepność, w biegu się przewraca, a idąc - nie.
## godot --headless --path . --fixed-fps 60 res://tools/preview/slip_check.tscn

var player: Player
var bad: int = 0


func _ready() -> void:
	seed(4)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var zone := SlipZone.new()
	zone.size = Vector2(30, 6)
	zone.position = Vector3(0, 0, 20)
	add_child(zone)
	player = load("res://scenes/player/player.tscn").instantiate()
	player.name = "1"
	add_child(player)
	var dry: float = await _slide(Vector3(-10, 0.05, 0), 3.8)
	var wet: float = await _slide(Vector3(-10, 0.05, 20), 3.8)
	print("hamowanie z 3,8 m/s: sucho %.2f m, mokro %.2f m" % [dry, wet])
	_check("mokra podłoga wydłuża hamowanie", wet > dry * 2.0)
	_check("na mokrym strefa jest zapisana", player.slip_zones.size() == 1)
	_check("marszem nikt nie pada", await _run(4.0, 20.0, 300) < 0)
	_check("bieg po suchym jest bezpieczny", await _run(6.2, 0.0, 200) < 0)
	var fell: int = await _run(6.2, 20.0, 300)
	print("bieg po mokrym: upadek po %.2f s" % (fell / 60.0))
	_check("bieg po mokrym kończy się upadkiem", fell >= 0)
	player.global_position = Vector3(0, 0.05, 0)
	for i in 10:
		await get_tree().physics_frame
	_check("poza plamą przyczepność wraca", player.slip_zones.is_empty())
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


func _slide(from: Vector3, speed: float) -> float:
	player.global_position = from
	player.velocity = Vector3.ZERO
	for i in 20:
		await get_tree().physics_frame
	var x: float = player.global_position.x
	player.velocity = Vector3(speed, 0, 0)
	for i in 180:
		await get_tree().physics_frame
	return player.global_position.x - x


## Trzyma stałą prędkość; zwraca numer klatki upadku albo -1.
func _run(speed: float, z: float, frames: int) -> int:
	player.global_position = Vector3(-10, 0.05, z)
	player.velocity = Vector3.ZERO
	for i in 20:
		await get_tree().physics_frame
	for i in frames:
		var dir: float = 1.0 if (i / 100) % 2 == 0 else -1.0
		player.velocity.x = speed * dir
		await get_tree().physics_frame
		if player.is_down():
			return i
	return -1


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["ok " if ok else "ZLE", text])
	if not ok:
		bad += 1
