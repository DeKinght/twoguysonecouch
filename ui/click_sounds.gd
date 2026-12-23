class_name ClickSounds
extends Node
## Dźwięk klikania w menu (te same kliknięcia co na komputerze): wciśnięcie i puszczenie na czymś, co da się kliknąć.
## Wystarczy dodać do ekranu. Dźwięk gra w korzeniu drzewa, więc nie urywa go zmiana sceny ani zamknięcie menu.

const SOUND: String = "res://assets/audio/ui/komp_%s.wav"

## Czy przy wciśnięciu zmieniać też kursor (menu główne ma własny).
var cursor: bool = false
var _down: bool = false


func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if get_parent() is CanvasLayer and not (get_parent() as CanvasLayer).visible:
		return
	if cursor:
		ComputerScreen.set_cursor(true, event.pressed)
	if event.pressed:
		_down = _clickable(get_viewport().gui_get_hovered_control())
		if _down:
			_play("klik")
	elif _down:
		_down = false
		_play("puszczenie")


static func _clickable(c: Control) -> bool:
	if c is BaseButton:
		return not (c as BaseButton).disabled
	if c is SaveCard:
		return not (c as SaveCard).passive
	return c is Slider or c is ItemList


func _play(id: String) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load(SOUND % id)
	p.pitch_scale = randf_range(0.95, 1.05)
	p.finished.connect(p.queue_free)
	get_tree().root.add_child(p)
	p.play()
