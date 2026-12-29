class_name SleepingTenant
extends FrozenWorker
## Lokator kapsuły (mikroapartamenty): przechodzień śpiący na plecach, głową do korytarza. (0, 0, 0) = czubek głowy na materacu,
## ciało idzie w +Z. Kto śpi - z numeru zlecenia, jak w chłodni; oddycha, oczy zamknięte.

const BREATH: float = 0.012
const NARROW: float = 0.36                ## tyle od osi ciała może wystawać ręka

var _model: Node3D
var _t: float = 0.0


func pick(value: int) -> void:
	key = value
	if not is_inside_tree():
		return
	for child in get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, "kapsula"])
	_sleeper(Pedestrian.housed(rng.randi()), rng.randi() % 1000)
	_t = rng.randf() * TAU


func _sleeper(kind: int, look: int) -> void:
	var info: Dictionary = Pedestrian.VARIANTS[kind]
	who = info["name"]
	_model = (load(info["scene"]) as PackedScene).instantiate()
	add_child(_model)
	PedLook.apply(_model, kind, look)
	PedFace.shut(_model)
	var hat: HeadWear = HeadWear.of(_model)
	if hat != null:
		hat.nap()   # drzemka jak w filmie
	var player: AnimationPlayer = _model.find_children("*", "AnimationPlayer", true, false)[0]
	player.play("Idle_3" if player.has_animation("Idle_3") else String(info["walk"]))
	player.seek(0.4, true)
	player.pause()
	# stojący model kładziemy na plecy: głowa do wejścia (-Z), twarz w górę
	var size: float = Pedestrian.SCALE
	var lie := Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * size)
	_model.transform = Transform3D(lie, Vector3(0.0, 0.15, float(info["height"]) * size))
	LampGate.split(_model, LampGate.LAYER)      # oddycha: na zwykłej warstwie odświeżał cienie wszystkich lamp korytarza co klatkę


func _process(delta: float) -> void:
	if _model != null:
		_t += delta
		_model.position.y = 0.15 + sin(_t * 1.5) * BREATH
