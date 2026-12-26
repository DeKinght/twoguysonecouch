extends Node3D
## Zdjęcia aplikacji banku: cztery zakładki i cztery miny świnki (na ratę jest / brakuje / rata dziś / kredyt spłacony).
## xvfb-run -a godot --path . --resolution 1600x900 res://tools/preview/bank_view.tscn -- <katalog>

const PAGES: Array[String] = ["pulpit", "kredyt", "uslugi", "historia"]

var out: String


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Company.save_path = "user://test_bank_view.cfg"
	var pc := JobComputer.new()
	pc.name = "JobComputer"
	add_child(pc)
	pc.setup(Vector2(0.5, 0.3), Vector3.ZERO)
	for e: Array in [["Zlecenie: mieszkanie w bloku", 4200], ["Warsztat: koła 20 cali", -1800], ["Sprzęt: Pasy transportowe", -350], ["Rata kredytu 1 z 8", -6000], ["Wpłata na kredyt", -1500],
			["Wpłata na lokatę", -2000], ["Lokata z odsetkami", 2160], ["Polisa na zlecenie", -300], ["Odroczenie raty o dzień", -450], ["Kaucja i mandaty", -800],
			["Reprezentacja (alkohol)", -60], ["Włamanie do siedziby (kasetka)", -640], ["Faktura: usługi doradcze (Konsulting Złoty Strzał)", 1900], ["Grzywna: nieuczciwa konkurencja", -700]]:
		Company._log(e[0], e[1])
	var layer := CanvasLayer.new()
	add_child(layer)
	var due: int = Company.rate_due()
	var debt: int = Company.debt
	var day: int = Company.day
	for k: Array in [["jest", due + 5000, debt, day], ["brakuje", 900, debt, day], ["dzis", 900, debt, Company.rate_day], ["splacony", 48000, 0, day]]:
		Company.money = k[1]
		Company.debt = k[2]
		Company.day = k[3]
		var app: ComputerApp = (load("res://ui/computer/bank_app.gd") as GDScript).new()
		app.computer = pc
		app.set_anchors_preset(Control.PRESET_FULL_RECT)
		app.theme = UITheme.menu_theme()
		layer.add_child(app)
		app.build()
		app.on_open()
		for i in PAGES.size():
			if i > 0 and k[0] != "jest":
				break
			app._open_page(i)
			for f in 24:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out.path_join("bank_%s_%s.png" % [PAGES[i], k[0]]))
		app.queue_free()
		await get_tree().process_frame
	print("KONIEC")
	get_tree().quit()
