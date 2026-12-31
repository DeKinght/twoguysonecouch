class_name KeyText
extends HBoxContainer
## Tekst z klawiszami w środku: "[R] + [mysz]: obróć" - to, co w nawiasach, rysuje się jako KeyCap.

var text: String = "":
	set(v):
		if v != text:
			text = v
			_build()
var font_size: int = 19
var color: Color = Color("5d5570")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 5)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and text != "":
		_build.call_deferred()


func _build() -> void:
	for c: Node in get_children():
		c.free()
	var rest: String = Lang.t(text)                # całe zdanie naraz: pocięte na kawałki nie dałoby się przetłumaczyć
	while rest != "":
		var a: int = rest.find("[")
		var b: int = rest.find("]", a)
		if a < 0 or b < 0:
			_words(rest)
			return
		_words(rest.substr(0, a))
		var cap := KeyCap.make(rest.substr(a + 1, b - a - 1))
		add_child(cap)
		rest = rest.substr(b + 1).trim_prefix(":")


func _words(part: String) -> void:
	if part.strip_edges() == "":
		if part.length() > 1 and get_child_count() > 0:
			_gap()
		return
	if part.begins_with("   ") and get_child_count() > 0:
		_gap()
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = part.strip_edges()
	l.add_theme_font_override("font", UITheme.hud_font(700))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	if part.ends_with("   "):
		_gap()


func _gap() -> void:
	var g := Control.new()
	g.custom_minimum_size.x = 8
	add_child(g)
