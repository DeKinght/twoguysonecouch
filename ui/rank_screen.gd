class_name RankScreen
extends CanvasLayer
## Awans firmy (Company.ranked_up): kartka od szefa z nazwą rangi, premią i najwyżej czterema obrazkami tego, co doszło.
## Pokazuje ją u każdego gracza hq_level, dopiero po zamknięciu podsumowania zlecenia. Kilka awansów naraz to jedna kartka.
## Ta sama kartka ogłasza wyczyny (deeds): jaka okleina i za co.

const MOST: int = 4                       ## tyle obrazków, reszta jednym zdaniem
const TILE := Vector2(196.0, 150.0)
const WIDTH: float = 860.0
const ZL: String = "res://assets/ui/zlecenia/"
## Obrazki zasad gry; "glyph:<nazwa>" rysuje ComputerGlyph.
const PICTURES: Dictionary = {
	"rule:rivals": "res://assets/ui/ranking/auto_meblotrans.webp", "bank:policy": "res://assets/ui/bank/polisa.png",
	"rule:vip": "res://assets/ui/menu/render/dzwoni_gwiazda.webp", "rule:tender": "res://assets/ui/ranking/logo_szybki_karton.svg",
	"bank:deposit": "res://assets/ui/bank/lokata.png", "app:darkweb": "glyph:onion", "rule:crew": "res://assets/ui/ranking/auto_tragarze24.webp",
	"rule:sabotage": "res://assets/ui/ranking/auto_dzwigacze.webp", "rule:shelf": "res://assets/ui/zlecenia/rzeczy/puchar.webp",
	"rule:casino": "res://assets/ui/menu/render/cel_casino.webp", "rule:casino_basement": "res://assets/ui/menu/render/zetony.webp", "rule:casino_salon": "res://assets/ui/menu/render/zeton_wszystko.webp",
	"rule:stamps": "res://assets/ui/menu/render/kotylion.webp",
}

var from: int = 1
var to: int = 2
var bonus: int = 0
var deeds: Array[String] = []             ## niepuste = kartka o wyczynach zamiast awansu


func _ready() -> void:
	layer = 21                             # nad podsumowaniem, pod pismami z banku
	add_to_group("rank_screen")
	Net.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.02, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var clicks := ClickSounds.new()
	clicks.cursor = true
	add_child(clicks)
	ComputerScreen.set_cursor(true)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = UITheme.paper_theme()
	add_child(center)
	var note := BossNote.new("A Feat!" if not deeds.is_empty() else "Promotion!" if to > from else "Keep Going!")
	note.width = WIDTH
	center.add_child(note)
	if deeds.is_empty():
		_fill(note)
	else:
		_fill_deeds(note)
	note.scale = Vector2(0.8, 0.8)
	note.modulate.a = 0.0
	note.resized.connect(func() -> void: note.pivot_offset = note.size * 0.5)
	var tw := note.create_tween().set_parallel()
	tw.tween_property(note, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(note, "modulate:a", 1.0, 0.15)
	var fanfare := AudioStreamPlayer.new()
	fanfare.stream = load("res://assets/audio/ui/tel_sukces.wav")
	fanfare.volume_db = -4.0
	add_child(fanfare)
	fanfare.play()


func _exit_tree() -> void:
	ComputerScreen.set_cursor(false)


func _fill(note: BossNote) -> void:
	var no := note.text("Rank %d" % to, 26, BossNote.SOFT, note.side, 800)
	no.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if to > from:
		var medal := TextureRect.new()
		medal.texture = RenderBox.texture("kotylion")
		medal.self_modulate = Color(1.25, 0.88, 0.26)
		medal.custom_minimum_size = Vector2(62, 76)
		medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		medal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.side.add_child(medal)
	note.text(ProgressCatalog.title(Company.renoma) if to == Company.rank() else ProgressCatalog.rank_name(to), 46, BossNote.INK, null, 800)
	if to > from:
		var line := note.text("\"%s\"" % ProgressCatalog.RANKS[to - 1]["boss"], 27, BossNote.SOFT)
		line.add_theme_font_override("font", BossNote.hand_font())
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = WIDTH
	var keys: Array[String] = news(from, to)
	if not keys.is_empty():
		note.body.add_child(_rule())
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 24)
		note.body.add_child(row)
		for key: String in keys.slice(0, MOST):
			row.add_child(_tile(note, key))
		var rest: String = _rest(keys.slice(MOST))
		if rest != "":
			var more := note.text(rest, 19, BossNote.INK, null, 600)
			more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			more.custom_minimum_size.x = WIDTH
	if to > from:
		var pay := note.text("From tomorrow, easy and medium jobs pay +%d%%" % roundi(ProgressCatalog.pay_bonus(to) * 100.0), 23, BossNote.INK, null, 700)
		pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.body.add_child(_rule())
	var foot := HBoxContainer.new()
	note.body.add_child(foot)
	_foot(note, foot, "Bonus from the boss: +%s" % ComputerScreen._money(bonus))


func _foot(note: BossNote, foot: HBoxContainer, text: String) -> void:
	var prize := note.text(text, 28, BossNote.DONE, foot, 800)
	prize.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prize.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ok := Button.new()
	ok.text = "Back to Work"
	ok.theme_type_variation = "PrimaryButton"
	ok.custom_minimum_size = Vector2(250.0, 60.0)
	ok.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ok.pressed.connect(close)
	foot.add_child(ok)


## Jeden wyczyn: duży bus w okleinie i co na to szef. Kilka naraz: obrazki obok siebie.
func _fill_deeds(note: BossNote) -> void:
	var first: Dictionary = DeedCatalog.find(deeds[0])
	if deeds.size() == 1:
		note.text("\"%s\" livery" % DeedCatalog.livery_name(first), 46, BossNote.INK, null, 800)
		var line := note.text("\"%s\"" % first["done"], 27, BossNote.SOFT)
		line.add_theme_font_override("font", BossNote.hand_font())
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = WIDTH
	note.body.add_child(_rule())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	note.body.add_child(row)
	for id: String in deeds.slice(0, MOST):
		var d: Dictionary = DeedCatalog.find(id)
		row.add_child(_tile(note, ProgressCatalog.part("livery", d["livery"]), [DeedCatalog.livery_name(d), "%s: done." % d["text"]]))
	note.body.add_child(_rule())
	var foot := HBoxContainer.new()
	note.body.add_child(foot)
	_foot(note, foot, "Waiting in the mod shop, for free")


func close() -> void:
	Net.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Co doszło między rangami, najważniejsze pierwsze: budynki i zasady na zmianę, potem sprzęt i części. Okleiny na końcu.
static func news(from_rank: int, to_rank: int) -> Array[String]:
	var houses: Array[String] = []
	var rules: Array[String] = []
	var things: Array[String] = []
	var liveries: Array[String] = []
	for r in range(to_rank, from_rank, -1):
		for key: String in ProgressCatalog.RANKS[r - 1]["opens"]:
			if key.begins_with("house:"):
				houses.append(key)
			elif key.begins_with("part:livery"):
				liveries.append(key)
			elif key.begins_with("gear:") or key.begins_with("part:"):
				things.append(key)
			else:
				rules.append(key)
	var out: Array[String] = []
	out.append_array(houses.slice(0, 2))
	out.append_array(rules.slice(0, MOST - out.size()))
	out.append_array(things)
	for key: String in houses.slice(2) + rules + liveries:
		if not key in out:
			out.append(key)
	return out


## Reszta nowości w jednym akapicie, rozdzielona na miejsca, w których się ich szuka.
static func _rest(keys: Array) -> String:
	var where: Dictionary = {"house": ["On the board", []], "rule": ["In the game", []], "gear": ["In the shop", []], "part": ["In the mod shop", []]}
	for key: String in keys:
		var kind: String = key.get_slice(":", 0)
		var label: String = ProgressCatalog.label(key)
		if key.begins_with("part:livery"):
			label = "\"%s\" livery" % label.trim_prefix("Livery: ")
		(where[kind if where.has(kind) else "rule"][1] as Array).append(label)
	var out: PackedStringArray = []
	for at: Array in where.values():
		if not (at[1] as Array).is_empty():
			out.append("%s, %s." % [at[0], ", ".join(at[1])])
	return " ".join(out)


func _tile(note: BossNote, key: String, what: Array = _caption(key)) -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = TILE.x
	col.add_theme_constant_override("separation", 4)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = TILE
	frame.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fffdf8") if key != "app:darkweb" else Color("23281f"), 10.0, 8.0))
	frame.add_child(picture(key))
	col.add_child(frame)
	for l: Label in [note.text(what[0], 21, BossNote.INK, col, 800), note.text(what[1], 16, BossNote.SOFT, col, 600)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = TILE.x
	return col


static func _caption(key: String) -> Array:
	if ProgressCatalog.TEXTS.has(key):
		return ProgressCatalog.TEXTS[key]
	match key.get_slice(":", 0):
		"house":
			return [ProgressCatalog.label(key), "On the job board from tomorrow."]
		"gear":
			return [ProgressCatalog.label(key), "In the shop, %s." % ComputerScreen._money(GearCatalog.price(key.get_slice(":", 1)))]
	return [ProgressCatalog.label(key), "In the mod shop."]


## Obrazek tego, co się otworzyło.
static func picture(key: String) -> Control:
	var id: String = key.get_slice(":", 1)
	var path: String = String(PICTURES.get(key, ""))
	match key.get_slice(":", 0):
		"house":
			path = ZL + "domy/%s.webp" % id
		"gear":
			path = "res://assets/ui/sprzet/%s.png" % id
		"part":
			path = RenderBox.DIR + "%s.webp" % ModShopMenu.PICTURES.get(id, "narzedzia")
			if id == "livery" and key.get_slice_count(":") > 2:
				var tex: String = UpgradeCatalog.level(id, int(key.get_slice(":", 2)))["mods"]["=livery"]
				path = tex.get_base_dir() + "/icons/" + tex.get_file().trim_prefix("livery_")
	if path.begins_with("glyph:"):
		var glyph: Control = ComputerGlyph.make(path.trim_prefix("glyph:"), Color(0.3, 1.0, 0.45), 110.0)
		glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return glyph
	var pic := TextureRect.new()
	pic.texture = load(path) if ResourceLoader.exists(path) else null
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if key == "rule:stamps":                 # kotylion jest szary, do malowania
		pic.self_modulate = Color(1.25, 0.92, 0.30)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


static func _rule() -> Control:
	var line := ColorRect.new()
	line.color = BossNote.LINE
	line.custom_minimum_size.y = 3.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line
