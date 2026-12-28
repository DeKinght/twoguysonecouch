class_name HelmetCam
extends Node
## Kask z kamerką: nagrywa ostatnie sekundy z oczu gracza w małej rozdzielczości. Po większej wpadce (gleba, duża
## szkoda) dogrywa chwilę i zachowuje klip, jeśli jest lepszy od poprzedniego. Ekran po zleceniu prosi o klipy
## i pokazuje największą wpadkę wszystkim (HelmetCam.best).

const SIZE := Vector2i(256, 144)
const FPS: float = 8.0
const BEFORE: int = 24               ## klatek przed wpadką
const AFTER: int = 16                ## i po niej

## Najlepszy klip z całego zlecenia: {score, who, text, frames: Array[PackedByteArray]} (u każdego gracza ten sam).
static var best: Dictionary = {}

var player: Player
var _view: SubViewport
var _eye: Camera3D
var _ring: Array[PackedByteArray] = []
var _next: float = 0.0
var _shot_pending: bool = false
var _after: int = -1
var _score: float = 0.0
var _text: String = ""
var _was_down: bool = false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
	else:
		_view = SubViewport.new()
		_view.size = SIZE
		_view.world_3d = player.get_world_3d()
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.msaa_3d = Viewport.MSAA_DISABLED
		add_child(_view)
		_eye = Camera3D.new()
		_eye.fov = 95.0
		_eye.far = 120.0
		_eye.cull_mask = player.camera.cull_mask
		_view.add_child(_eye)
		_eye.make_current()
	Ledger.damage_recorded.connect(_on_damage)


func _process(delta: float) -> void:
	var down: bool = player.is_down()
	if down and not _was_down:
		mishap(120.0, "gleba")
	_was_down = down
	if _shot_pending:
		_shot_pending = false
		_keep(_view.get_texture().get_image())
	_next -= delta
	if _next > 0.0:
		return
	_next = 1.0 / FPS
	_eye.global_transform = player.get_viewport().get_camera_3d().global_transform if player.is_down() else player.camera.global_transform
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_shot_pending = true


func _on_damage(peer: int, item_name: String, loss: int) -> void:
	if peer == player.get_multiplayer_authority():
		mishap(float(loss), "%s −$%d" % [item_name, loss])


func mishap(score: float, text: String) -> void:
	if score <= maxf(_score if _after >= 0 else 0.0, float(best.get("score", 0.0))):
		return
	_score = score
	_text = text
	if _after < 0:
		_after = AFTER


func _keep(img: Image) -> void:
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGB8)
	push_frame(img.save_jpg_to_buffer(0.55))


func push_frame(jpg: PackedByteArray) -> void:
	_ring.append(jpg)
	while _ring.size() > BEFORE + AFTER:
		_ring.pop_front()
	if _after < 0:
		return
	_after -= 1
	if _after == 0:
		_after = -1
		GearWorld.of(get_tree()).share_clip(_score, player.get_multiplayer_authority(), _text, _ring.duplicate())


## Odtwarzacz do ekranu podsumowania (albo null, gdy nic się nie nagrało).
static func make_player() -> Control:
	if (best.get("frames", []) as Array).is_empty():
		return null
	var box := VBoxContainer.new()
	var title := Label.new()
	title.text = "REC ●  Fail of the day: %s (%s)" % [best["who"], best["text"]]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("c23b2e"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var screen := Replay.new()
	screen.custom_minimum_size = Vector2(SIZE) * 1.5
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for jpg: PackedByteArray in best["frames"]:
		var img := Image.new()
		if img.load_jpg_from_buffer(jpg) == OK:
			screen.frames.append(ImageTexture.create_from_image(img))
	if screen.frames.is_empty():
		box.free()
		screen.free()
		return null
	box.add_child(screen)
	return box


class Replay extends TextureRect:
	var frames: Array[Texture2D] = []
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta * FPS
		texture = frames[int(_t) % (frames.size() + 6) if int(_t) % (frames.size() + 6) < frames.size() else frames.size() - 1]
