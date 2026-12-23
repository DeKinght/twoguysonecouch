class_name HudGuide
extends PanelContainer
## Przewodnik na pierwsze zlecenie nowej firmy: jedna karteczka, co robić teraz, i strzałka nad komputerem.
## Krok wynika ze stanu gry (nic nie zapisuje), więc każdy w ekipie widzi to samo. Po pierwszym rozliczonym zleceniu znika.

const NEAR: float = 26.0             ## tyle metrów od domu liczy się jako „na miejscu"

var player: Player
var _step: Label
var _number: Label
var _shown: String = ""
var _wait: float = 0.0
var _arrow: Node3D


func _ready() -> void:
	theme_type_variation = "CartoonYellow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = 28.0
	grow_vertical = Control.GROW_DIRECTION_BOTH
	rotation_degrees = -1.0
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	_number = Label.new()
	_number.theme_type_variation = "HudSmallLabel"
	_number.add_theme_font_size_override("font_size", 18)
	col.add_child(_number)
	_step = Label.new()
	_step.add_theme_font_size_override("font_size", 24)
	_step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step.custom_minimum_size.x = 330.0
	col.add_child(_step)
	visible = false


func _exit_tree() -> void:
	if is_instance_valid(_arrow):
		_arrow.queue_free()


func _process(delta: float) -> void:
	if is_instance_valid(_arrow):
		_arrow.get_child(0).position.y = sin(Time.get_ticks_msec() * 0.005) * 0.06
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.4
	var step: Array = _current()
	visible = not step.is_empty()
	_mark(step.is_empty() == false and step[0] in [1, 6])
	if not visible:
		_shown = ""
		return
	_number.text = "Pierwsze zlecenie, krok %d z 6" % step[0]
	_step.text = step[1]
	if step[1].get_slice("(", 0) != _shown:
		_shown = step[1].get_slice("(", 0)
		pivot_offset = size * 0.5
		scale = Vector2.ONE * 1.12
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector2.ONE, 0.35)


## [numer kroku, tekst] albo pusta.
func _current() -> Array:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	if pc == null or Company.jobs_done > 0 or Company.debt <= 0 or player == null:
		return []
	if pc.accepted_job == "":
		return [1, "Weźcie zlecenie na komputerze w biurze na dole (%s)." % Settings.event_text("interact")]
	var session := get_tree().get_first_node_in_group("job") as JobSession
	if session == null or session.total_count == 0:
		return []
	var world: Node = session.get_parent()
	if not world is WorldGenerator or (world as WorldGenerator).pickup_house == null:
		return []
	var w := world as WorldGenerator
	var left: int = session.total_count - session.delivered_count
	if left <= 0:
		return [6, "Gotowe! Wróćcie do Siedziby, zamknijcie bramę i zakończcie zlecenie na komputerze."]
	var van: Van = null
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and not v is Forklift:
			van = v as Van
	var loaded: int = 0
	for it: Variant in w.target_items:
		if is_instance_valid(it) and (it as Grabbable).required and van != null and van.is_in_cargo((it as Grabbable).global_position):
			loaded += 1
	var at: Vector3 = player.global_position
	if w.destination_house != null and at.distance_to(w.destination_house.global_position) < NEAR and (loaded > 0 or session.delivered_count > 0):
		return [5, "Wnieście wszystko i postawcie na konturach (%d z %d)." % [session.delivered_count, session.total_count]]
	if loaded >= left:
		return [4, "Zamknijcie pakę i jedźcie pod nowy adres: zielony znak na pasku u góry."]
	if at.distance_to(w.pickup_house.global_position) < NEAR or loaded > 0:
		return [3, "Zapakujcie do busa rzeczy, które świecą (%d z %d)." % [loaded, left]]
	return [2, "Otwórzcie bramę, wsiądźcie do busa i jedźcie pod dom klienta: niebieski znak na pasku u góry."]


## Podskakująca strzałka nad komputerem.
func _mark(on: bool) -> void:
	if not on:
		if is_instance_valid(_arrow):
			_arrow.queue_free()
			_arrow = null
		return
	if is_instance_valid(_arrow):
		return
	var pc := get_tree().get_first_node_in_group("job_computer") as Node3D
	_arrow = Node3D.new()
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.09
	cone.bottom_radius = 0.0
	cone.height = 0.17
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffcb45")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.render_priority = 5
	cone.material = mat
	tip.mesh = cone
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrow.add_child(tip)
	pc.add_child(_arrow)
	_arrow.global_position = pc.global_position + Vector3.UP * 0.75
