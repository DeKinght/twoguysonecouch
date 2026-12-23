class_name EmoteDance
extends EmoteFx
## Emotka "Taniec": pompowanie pięściami, disco z palcem w sufit, obrót i finał. Gra własna muzyczka, lecą nutki.

const BEAT: float = 0.5
const COLORS: Array[Color] = [Color("ff5a8a"), Color("ffcb45"), Color("4fc3f7"), Color("8be36b")]

var _light: OmniLight3D


func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["dance"]


func begin() -> void:
	_light = OmniLight3D.new()
	_light.omni_range = 3.0
	_light.light_energy = 0.0
	add_child(_light)


func update(prev: float, t: float) -> void:
	if prev <= 0.0 and t > 0.0:
		play("disco")
	var n: int = floori(t / BEAT)
	_light.global_position = model.global_position + Vector3.UP * 1.9
	_light.light_color = COLORS[n % COLORS.size()]
	_light.light_energy = 1.4 * (1.0 - 0.6 * fposmod(t / BEAT, 1.0)) * clampf((length - t) / 0.4, 0.0, 1.0)
	if n != floori(prev / BEAT) and t < length - 0.6:
		_note(n)


func _note(n: int) -> void:
	var l := Label3D.new()
	l.text = "♪" if n % 2 else "♫"
	l.font_size = 96
	l.outline_size = 22
	l.modulate = COLORS[n % COLORS.size()]
	l.outline_modulate = Color("2b1a10")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.0018
	add_child(l)
	var side: float = -1.0 if n % 2 else 1.0
	l.global_position = model.global_transform * Vector3(0.42 * side, 1.15, -0.05)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position", l.global_position + Vector3(0.12 * side, 0.55, 0), 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.chain().tween_callback(l.queue_free)
