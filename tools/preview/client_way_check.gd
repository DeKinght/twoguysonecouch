extends Node3D
## Klient (tak samo domownik) idzie obok lady albo szklanej ściany, a gracz stoi mu na drodze: ma go obejść tam, gdzie jest
## miejsce, i nie wejść przy tym w ścianę (ześlizgiwał się po graczu w ladę i szedł w jej środku).
## godot --headless --path . --fixed-fps 60 res://tools/preview/client_way_check.tscn

const Y: float = 90.0

var bad: int = 0


func _ready() -> void:
	var gen := WorldGenerator.new()
	gen.name = "World"
	for offer: Dictionary in JobBoard.generate(1):
		if gen.job.is_empty() and not offer["scrap"]:
			gen.job = JobCatalog.for_crew(offer, 1)
	add_child(gen)
	gen.generate(1)
	var me := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	add_child(me)
	for i in 30:
		await get_tree().physics_frame
	_box(Vector3(0, Y - 0.5, 0), Vector3(200, 1, 200))
	var row: int = 0
	for size: Vector2 in [Vector2(1.05, 0.07), Vector2(1.05, 0.52), Vector2(2.6, 0.07), Vector2(2.6, 0.52)]:  # wysokość, grubość
		for off: float in [0.35, 0.5, 0.62, 0.75, 0.95]:  # gracz tyle od ściany
			await _walk(me, size, off, -60.0 + row * 5.0)
			row += 1
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(mini(bad, 1))


func _walk(me: Player, size: Vector2, off: float, z: float) -> void:
	_box(Vector3(0, Y + size.x * 0.5, z - size.y * 0.5), Vector3(3.6, size.x, size.y))
	me.global_position = Vector3(-0.75, Y + 0.05, z + off)
	me.velocity = Vector3.ZERO
	me.reset_physics_interpolation()
	var m: PedestrianManager = PedestrianManager.instance
	var ped: Pedestrian = m.spawn_special(JobClient.ID_BASE, Vector3(1.6, Y, z + 0.58), 0.0)
	var walk := NavWalker.new()
	walk.follow(ped, func(from: Vector3) -> PackedVector3Array: return PackedVector3Array([from, Vector3(-3.0, Y, z + 0.45)]))
	var inside: int = 0
	var t: int = 0
	while walk.moving and t < 60 * 14:
		t += 1
		walk.steer(ped, 1.0 / 60.0)
		await get_tree().physics_frame
		var p: Vector3 = ped.global_position
		inside += int(absf(p.x) < 1.8 and p.z < z + 0.1 and p.z > z - size.y - 0.1)
	var there: bool = ped.global_position.x < -2.0
	if inside > 0 or not there:
		bad += 1
	print("%-5s ściana %.2f x %.2f m, gracz %.2f m od niej: %s" % ["OK" if inside == 0 and there else "ŹLE", size.x, size.y, off,
			("w ścianie %d klatek" % inside) if inside > 0 else ("doszedł w %.1f s" % (t / 60.0) if there else "utknął")])
	m.despawn(JobClient.ID_BASE)
	await get_tree().physics_frame


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.position = at
	add_child(body)
