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
	for e: Array in [["Job: Cozy Studio, 90 Sq Ft", 4200], ["Mod shop: 20-Inch Wheels", -1800], ["Gear: Moving Straps", -350], ["Loan payment 1 of 5", -6000], ["Loan Prepayment", -1500],
			["Deposit", -2000], ["Deposit with interest", 2160], ["Job Insurance", -300], ["One-day payment extension", -450], ["Bail and fines", -800],
			["Business entertainment (alcohol)", -60], ["HQ break-in (cash box)", -640], ["Invoice: consulting services (Golden Handshake Consulting)", 1900], ["Fine: unfair competition", -700]]:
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
