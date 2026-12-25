class_name CueSign
extends Node3D
## Tablica dla publiczności (dom pogrzebowy): po guziku na mównicy (zabawka "kwestia", fx "cue") każe płakać, klaskać albo wzdychać,
## a wszyscy z grupy "crowd" robią to od razu. Środek tablicy w (0, 0, 0), przód = +Z, napis z obu stron.

const HOLD: float = 4.2
const CUES: Array = [["CRY NOW", "cry", "emotes/sniff", Color(0.45, 0.75, 1.0)], ["APPLAUSE", "clap", "emotes/clap", Color(1.0, 0.82, 0.25)],
	["GASP!", "gasp", "emotes/aah", Color(1.0, 0.45, 0.75)], ["LAUGH?", "laugh", "items/duch_chichot", Color(0.55, 1.0, 0.5)], ["STAY AWAKE", "snore", "emotes/snore", Color(1.0, 0.4, 0.3)]]
const IDLE: String = "PLEASE GRIEVE"

@export var depth: float = 0.075

var last: int = -1

var _labels: Array[Label3D] = []
var _left: float = 0.0


func _ready() -> void:
	add_to_group("cue")
	for side: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.font = load("res://assets/ui/fonts/terminal.ttf")
		l.font_size = 96
		l.pixel_size = 0.0024
		l.outline_size = 0
		l.shaded = false
		l.visibility_range_end = 26.0
		add_child(l)
		l.position.z = side * depth
		l.rotation.y = 0.0 if side > 0.0 else PI
		_labels.append(l)
	_write(IDLE, Color(0.75, 0.25, 0.2))


func show_cue(roll: int) -> void:
	last = (last + 1 + roll % (CUES.size() - 1)) % CUES.size()
	var c: Array = CUES[last]
	_left = HOLD
	_write(c[0], c[3])
	get_tree().call_group("crowd", "cue", c[1])
	for i in (3 if c[1] == "cry" else 1):
		var a := AudioStreamPlayer3D.new()
		a.stream = load("res://assets/audio/%s.wav" % c[2])
		a.pitch_scale = randf_range(0.85, 1.2)
		a.volume_db = 2.0
		a.max_distance = 26.0
		a.bus = &"Effects"
		a.finished.connect(a.queue_free)
		add_child(a)
		get_tree().create_timer(0.2 + i * 0.7).timeout.connect(a.play)


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	for l: Label3D in _labels:
		l.visible = _left <= 0.0 or fposmod(_left * 3.0, 1.0) > 0.22
	if _left <= 0.0:
		_write(IDLE, Color(0.75, 0.25, 0.2))


func _write(text: String, color: Color) -> void:
	for l: Label3D in _labels:
		l.text = text
		l.modulate = color
