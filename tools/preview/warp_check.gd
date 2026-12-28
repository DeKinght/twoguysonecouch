extends Node3D
## Gracz przeskakuje (Odklej postać) albo jego kopia u hosta nadrabia zaległe metry po przycięciu sieci - a obok stoi mebel.
## Mebel może się odsunąć, ale nie wystrzelić ani obić.

var bad: int = 0
var me: Player
var copy: Player                    ## kopia kumpla: rusza się tylko za net_position


func _check(what: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + what)
	bad += int(not ok)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child(ground)
	me = _player(1)
	copy = _player(2)
	await _jump("przeskok własnej postaci", func(to: Vector3) -> void: me.global_position = to)
	await _jump("przeskok kopii", func(to: Vector3) -> void: copy.net_position = to)
	for way: float in [1.0, 2.0, 3.0, 5.0]:
		await _rush(way)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(bad)


func _player(id: int) -> Player:
	var pl: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	pl.name = str(id)
	pl.set_multiplayer_authority(id)
	add_child(pl)
	Net.players[id] = pl
	return pl


func _away() -> void:
	me.global_position = Vector3(30, 0.1, 12)
	copy.net_position = Vector3(-30, 0.1, 12)
	await _frames(20)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _jump(what: String, go: Callable) -> void:
	var sum: Array = [0.0, 0.0, 300.0]
	for k in 6:
		await _away()
		var it: Grabbable = _item()
		await _frames(60)
		go.call(Vector3(0.62, 0.05, 0.0).rotated(Vector3.UP, TAU * k / 6.0))
		await _watch(it, sum)
	_report(what, sum)


## Kopia ma do nadrobienia `way` metrów, a na środku drogi stoi mebel.
func _rush(way: float) -> void:
	var sum: Array = [0.0, 0.0, 300.0]
	for k in 6:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0)
		await _away()
		copy.net_position = dir * maxf(way * 0.5, 0.95) + Vector3.UP * 0.05
		await _frames(40)
		var it: Grabbable = _item()
		await _frames(60)
		copy.net_position -= dir * way
		await _watch(it, sum)
	_report("kopia nadrabia %.0f m" % way, sum)


func _watch(it: Grabbable, sum: Array) -> void:
	var was: Vector3 = it.global_position
	for i in 45:
		await get_tree().physics_frame
		sum[0] = maxf(sum[0], it.linear_velocity.length())
	sum[1] = maxf(sum[1], it.global_position.distance_to(was))
	sum[2] = minf(sum[2], it.value)
	it.free()


func _report(what: String, sum: Array) -> void:
	_check("%s: mebel do %.1f m/s, przesunięty o %.2f m, wart %.0f z 300 zł" % [what, sum[0], sum[1], sum[2]], sum[0] < 6.0 and sum[2] > 299.0)


func _item() -> Grabbable:
	var it := Grabbable.new()
	it.name = "Szafka"
	it.size = Vector3(0.8, 0.8, 0.6)
	it.mass = 14.0
	it.value = 300.0
	it.position = Vector3(0, 0.41, 0)
	add_child(it)
	return it
