class_name VoiceMark
extends Sprite3D
## Mikrofon obok imienia kumpla, który właśnie mówi: rośnie z głosem. Schowany za ścianą tak samo jak imię.

const HEIGHT: float = 0.2            ## [m]
const GAP: float = 0.13              ## od końca imienia do środka mikrofonu [m]

var peer_id: int = 0
var label: Label3D                   ## podpis z imieniem
var _shown: float = 0.0


func _ready() -> void:
	texture = RenderBox.texture("mikrofon")
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	position = label.position
	visible = false


func _process(delta: float) -> void:
	var level: float = Voice.level_of(peer_id)
	_shown = move_toward(_shown, 1.0 if level > 0.02 else 0.0, delta * (9.0 if level > 0.02 else 3.0))
	visible = _shown > 0.0
	if not visible:
		return
	pixel_size = HEIGHT * maxf(_shown * (0.85 + 0.45 * level), 0.01) / texture.get_height()
	offset.x = -(label.get_aabb().size.x * 0.5 + GAP) / pixel_size   # w pikselach obrazka: bok liczy się od strony kamery
