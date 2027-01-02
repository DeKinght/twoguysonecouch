class_name ChipsScreen
extends CanvasLayer
## Okienko CHIPS w kasynie: ile żetonów kupić. [-] i [+] (przytrzymane jadą szybciej), kółko myszy, A/D albo strzałki; E lub Enter kupuje, Esc zamyka.
## Kupuje host (CasinoDesk._ask_buy), a granicę liczy na bieżąco, bo kumpel mógł właśnie wziąć część limitu.

const WAIT: float = 0.35                ## po tylu sekundach przytrzymania kwota zaczyna jechać
const LOW := Color("c23b2e")

var desk: CasinoDesk
var sum: int = 0
var _amount: Label
var _facts: Dictionary = {}             ## podpis -> Label z wartością
var _less: Button
var _more: Button
var _way: int = 0
var _held: float = 0.0
var _age: float = 0.0


func _ready() -> void:
	layer = 20
	Settings.menu_open = true             # blokuje ruch, E i chwytanie
	Couch.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ComputerScreen.set_cursor(true)
	var clicks := ClickSounds.new()
	clicks.cursor = true
	add_child(clicks)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = UITheme.paper_theme()
	add_child(center)
	var card := BossNote.new("How Many Chips?", "zetony")
	card.width = 520.0
	center.add_child(card)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	card.body.add_child(row)
	_less = _step_button(row, "−", -1)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", RenderBox.make("rowek", Color("fffaf0"), 12.0, 8.0))
	plate.custom_minimum_size = Vector2(290, 92)
	row.add_child(plate)
	_amount = RenderBox.words(plate, 50)
	_more = _step_button(row, "+", 1)

	for what: String in ["You can still buy today", "Table bets", "Left in the account", "Loan payment"]:
		var line := HBoxContainer.new()
		card.body.add_child(line)
		var name_l := card.text(what, 21, BossNote.SOFT, line)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_facts[what] = card.text("", 22, BossNote.INK, line, 800)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	card.body.add_child(foot)
	_button(foot, "Not Now", "", close)
	_button(foot, "Buy Chips", "PrimaryButton", buy).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum = clampi(CasinoDesk.step() * 2, 0, _top())
	_show()


func _exit_tree() -> void:
	ComputerScreen.set_cursor(false)
	Couch.as_owner(self, func() -> void: Settings.menu_open = false)


func _step_button(parent: Control, sign_: String, way: int) -> Button:
	var b := _button(parent, sign_, "PrimaryButton", func() -> void: pass)
	b.custom_minimum_size = Vector2(92, 92)
	b.add_theme_font_size_override("font_size", 52)
	b.button_down.connect(_press.bind(way))
	b.button_up.connect(_press.bind(0))
	return b


func _button(parent: Control, text: String, variation: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = variation
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


## Górna granica w pełnych piątkach.
func _top() -> int:
	return CasinoDesk.most() / 5 * 5


## Wciśnięty [-] albo [+]: od razu jeden krok, a przytrzymany jedzie dalej (_process).
func _press(way: int) -> void:
	_way = way
	_held = 0.0
	if way != 0:
		change(way)


func change(way: int) -> void:
	var by: int = CasinoDesk.step()
	var top: int = _top()
	# Z końcówki (np. 380 zł na koncie) wraca się na okrągłą kwotę.
	sum = (sum / by + 1) * by if way > 0 else (ceili(sum / float(by)) - 1) * by
	sum = clampi(sum, mini(by, top), top)
	_show()


func _show() -> void:
	var top: int = _top()
	_amount.text = "$%s" % CasinoCatalog.money(sum)
	_less.disabled = sum <= mini(CasinoDesk.step(), top)
	_more.disabled = sum >= top
	var base: int = CasinoDesk.base_for(int(Company.casino.get("in", 0)) + sum)
	var after: int = Company.money - sum
	var due: int = Company.rate_due()
	_facts["You can still buy today"].text = "$%s" % CasinoCatalog.money(Company.casino_room())
	_facts["Table bets"].text = "$%s, $%s and $%s" % [CasinoCatalog.money(CasinoCatalog.stake(base, 0)), CasinoCatalog.money(CasinoCatalog.stake(base, 1)), CasinoCatalog.money(CasinoCatalog.stake(base, 2))]
	_facts["Left in the account"].text = "$%s" % CasinoCatalog.money(after)
	_facts["Left in the account"].add_theme_color_override("font_color", LOW if after < due else BossNote.INK)
	(_facts["Loan payment"].get_parent() as Control).visible = due > 0
	_facts["Loan payment"].text = "$%s %s" % [CasinoCatalog.money(due), Company.when_text(Company.days_to_rate())]


func _process(delta: float) -> void:
	_age += delta
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if not is_instance_valid(desk) or not desk.buy_ok() or me == null or me.is_down():
		close()
		return
	if sum > _top():
		sum = _top()
	if _way != 0:
		_held += delta
		if _held > WAIT:
			_held -= 0.06
			change(_way)
	_show()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		change(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
	elif event is InputEventKey and event.physical_keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
		get_viewport().set_input_as_handled()
		if not event.echo:
			_press((1 if event.physical_keycode in [KEY_D, KEY_RIGHT] else -1) if event.pressed else 0)
	elif _age > 0.25 and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")) and not event.is_echo():
		get_viewport().set_input_as_handled()
		buy()


func buy() -> void:
	if sum > 0:
		desk._ask_buy.rpc_id(1, sum)
	close()


func close() -> void:
	Couch.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
