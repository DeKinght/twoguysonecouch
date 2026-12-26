extends Node
## Menu tuningu w prawdziwej hali: przechodzi całe drzewo części, pilnuje, żeby karta mieściła się na ekranie, a nazwy i ceny w wierszach,
## sprawdza ikony kategorii (i że same części ich nie mają), kupno z paragonem, zakładanie, kłódki, tablicę i wychodzenie.
## godot --headless --path . --fixed-fps 60 res://tools/preview/tuning_check.tscn -- <port>

var bad: int = 0
var menu: ModShopMenu


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	get_window().size = Vector2i(1920, 1080)
	Company.save_path = "user://tuning_check.cfg"
	Net.host_game(int(OS.get_cmdline_user_args()[0]))
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	while Net.get_player(1) == null or _bench() == null:
		await get_tree().process_frame
	await _frames(40)
	Company.money = 9000
	Company.owned = {}
	Company.equipped = {}
	var bench: Workbench = _bench()
	bench._broadcast(1)
	await _frames(90)
	menu = bench._screen_ui
	_ok(menu != null and menu._shown and menu._hung.size() == 1, "menu otwarte, rower nie zasłania auta")
	var parts: int = 0
	var icons: int = 0
	for g in menu._root_items.size():
		menu._stack[0]["index"] = g
		menu._refresh()
		await _look("grupy")
		menu._accept()
		icons += 1
		for c in menu._items().size():
			menu._stack.back()["index"] = c
			menu._refresh()
			var cat: Dictionary = menu._current()
			icons += 1
			if menu._rows[c - menu._scroll].picture == null:
				_ok(false, "kategoria bez ikony: %s" % cat["label"])
			await _look(cat["label"])
			menu._accept()
			for i in menu._items().size():
				menu._stack.back()["index"] = i
				menu._refresh()
				parts += 1
				var row: PartRow = menu._rows[i - menu._scroll]
				if row.picture != null and cat["cat"] != "livery":
					_ok(false, "część z ikoną: %s" % row.label)
				if i % 5 == 0 or i == menu._items().size() - 1:
					await _look("%s: %s" % [cat["label"], row.label])
			menu._back()
		menu._back()
	_ok(parts > 100, "przejrzane części: %d, ikony kategorii i grup: %d" % [parts, icons])

	# Kupno: droga część pyta paragonem, za wysoki poziom ma kłódkę.
	_go([0, 0], 2)
	_ok(menu._rows[2].locked and menu._refusal.text != "", "Turbo przed tuningiem: kłódka i powód „%s”" % menu._refusal.text)
	menu._accept()
	_ok(Company.equipped_level("engine") == 0 and menu._message.text != "" and not menu._hints.visible, "nie da się przeskoczyć poziomu")
	_go([0, 0], 1)
	menu._accept()
	await _frames(5)
	_ok(Company.equipped_level("engine") == 1 and Company.money == 7500, "tania część od razu: zostało %d zł" % Company.money)
	_go([0, 0], 2)
	menu._accept()
	await _frames(5)
	var slip := Rect2(menu._slip.position, menu._slip.size)
	_ok(menu._slip.visible and Company.equipped_level("engine") == 1, "droga część: paragon „%s”, %s" % [menu._slip_text.text, menu._slip_price.text])
	_ok(Rect2(0, 0, 1920, 1080).encloses(slip) and slip.position.x > menu._panel.position.x + menu._panel.size.x, "paragon obok karty %s" % slip)
	menu._back()
	_ok(not menu._slip.visible and Company.money == 7500, "Backspace: jednak nie")
	menu._accept()
	menu._try_buy(menu._confirm)
	await _frames(5)
	_ok(Company.equipped_level("engine") == 2 and not menu._slip.visible, "kupione, zostało %d zł" % Company.money)
	_go([0, 0], 0)
	menu._accept()
	await _frames(5)
	_ok(Company.equipped_level("engine") == 0 and menu._rows[0].installed and menu._rows[2].right == "kupione", "powrót do fabrycznego za darmo")

	# Tablica
	var plate: int = 0
	var lights: Array = menu._root_items[4]["children"]
	for i in lights.size():
		if lights[i]["cat"] == "plate":
			plate = i
	_go([4, plate], (lights[plate]["children"] as Array).size() - 1)
	menu._accept()
	_ok(menu._plate_box.visible and menu._editing, "pisanie po tablicy")
	menu._plate_edit.text = "KANAPA 1"
	menu._end_plate_edit(true)
	await _frames(5)
	_ok(str(Company.extras.get("plate_text")) == "KANAPA 1" and not menu._plate_box.visible, "nowy napis: %s" % Company.extras.get("plate_text"))
	while menu._stack.size() > 1:
		menu._back()
	menu._back()
	await _frames(120)
	_ok(bench._screen_ui == null and not Settings.menu_open, "wyjście z warsztatu")
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _go(path: Array, index: int) -> void:
	while menu._stack.size() > 1:
		menu._back()
	for i: int in path:
		menu._stack.back()["index"] = i
		menu._accept()
	menu._stack.back()["index"] = index
	menu._refresh()


## Karta na ekranie, wiersze w liście, nazwa nie ucięta poniżej 15 punktów.
func _look(what: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var bottom: float = menu._panel.position.y + menu._panel.size.y
	if bottom > 1066.0:
		_ok(false, "%s: karta kończy się na %d" % [what, bottom])
	if menu._rows_box.size.y > ModShopMenu.LIST_H + 1.0:
		_ok(false, "%s: lista wyższa niż miejsce (%d)" % [what, menu._rows_box.size.y])
	var font: Font = UITheme.app_font(800, 0)
	for row: PartRow in menu._rows:
		if not row.visible:
			continue
		var wide: float = font.get_string_size(row.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + minf(font.get_string_size(row.right, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x, row.size.x * 0.42)
		if wide > row.size.x - 190.0:
			_ok(false, "%s: „%s” i „%s” nie mieszczą się w wierszu" % [what, row.label, row.right])


func _bench() -> Workbench:
	var found: Array[Node] = get_tree().root.find_children("*", "Workbench", true, false)
	return found[0] as Workbench if not found.is_empty() else null


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ok(good: bool, text: String) -> void:
	bad += int(not good)
	print(("  OK   " if good else "  ŹLE  ") + text)
