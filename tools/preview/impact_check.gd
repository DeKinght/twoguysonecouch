extends Node3D
## Dźwięki uderzeń (ItemSounds): czy każda rzecz do noszenia ma swoją rodzinę i nagrania, a upadek gra raz, z dobrą siłą.
## godot --headless --path . --fixed-fps 60 --audio-driver Dummy res://tools/preview/impact_check.tscn
## Przez sieć (dwa procesy naraz, bez --fixed-fps): ... impact_check.tscn -- host|join <port>

const DROP: Array[String] = ["m_kanapa", "m_wazon", "m_sejf", "m_krzeslo", "m_kredens", "m_pianino", "m_pufa", "m_hantel", "karton", "m_lodowka", "pacholek", "m_rower"]

var bad: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() >= 2:
		await _net(args[0] == "host", int(args[1]))
		print("WYNIK %s: " % args[0], "OK" if bad == 0 else "BŁĘDY: %d" % bad)
		get_tree().quit(bad)
		return
	_catalog()
	await _drops()
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


## Dwa procesy: rzecz spada u hosta, a gość ma usłyszeć to samo uderzenie.
func _net(host: bool, port: int) -> void:
	var peer := ENetMultiplayerPeer.new()
	if host:
		peer.create_server(port)
	else:
		peer.create_client("127.0.0.1", port)
	multiplayer.multiplayer_peer = peer
	for i in 1200:
		await get_tree().process_frame
		if not multiplayer.get_peers().is_empty():
			break
	_check("brak połączenia", not multiplayer.get_peers().is_empty())
	_floor()
	var it: Grabbable = _item("m_sejf", Vector3(0, 1.5, 0))
	it.freeze = true
	ItemSounds.played = 0
	await get_tree().create_timer(1.5).timeout
	if host:
		for id: int in multiplayer.get_peers():
			if not id in Net.ready_peers:
				Net.ready_peers.append(id)
			it.net_sync.set_visibility_for(id, true)
		it.freeze = false
	await get_tree().create_timer(3.0).timeout
	print("uderzeń %d, ostatnie %s" % [ItemSounds.played, ItemSounds.last])
	_check("nie słychać", ItemSounds.played >= 1 and ItemSounds.last[0] == "safe")
	await get_tree().create_timer(0.5).timeout


func _check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("  ŹLE  ", what)


func _catalog() -> void:
	var models: Dictionary = {}
	for kind: String in ItemCatalog.KINDS:
		for m: String in ItemCatalog.KINDS[kind]["models"]:
			models[m] = kind
	for kind: String in LootCatalog.KINDS:
		models["lup_" + kind] = "łup"
	for id: String in GearCatalog.ITEMS:
		models[GearCatalog.ITEMS[id]["model"]] = "sprzęt"
	for m: String in CityDecorCatalog.DATA:
		if CityDecorCatalog.DATA[m]["kind"] == "knock":
			models[m] = "ulica"
	for m: String in BoxCatalog.ALL:
		models[m] = "karton"
	for script: String in ["garage_room", "bath_room", "office_room", "hq_rooms"]:
		var path: String = "res://scripts/levels/%s.gd" % script
		if FileAccess.file_exists(path):
			var re := RegEx.create_from_string("\\[[A-Z_]+, \"([a-z_0-9]+)\", \"[^\"]+\", Vector3")
			for hit: RegExMatch in re.search_all(FileAccess.get_file_as_string(path)):
				models[hit.get_string(1)] = "Siedziba"
	for m: String in models:
		_check("bez rodziny: %s (%s)" % [m, models[m]], ItemSounds.family_of_model(m) != "")
	var seen: Dictionary = {}
	for f: String in ItemSounds.FAMILIES:
		for m: String in ItemSounds.FAMILIES[f][2]:
			_check("%s w dwóch rodzinach: %s i %s" % [m, seen.get(m, ""), f], not seen.has(m))
			seen[m] = f
		for i in ItemSounds.TAKES:
			var s := ItemSounds.stream(f, i) as AudioStreamWAV
			_check("brak nagrania %s_%d" % [f, i + 1], s != null and s.get_length() > 0.2 and s.get_length() < 1.6)
	print("modeli %d, rodzin %d, nagrań %d" % [models.size(), ItemSounds.FAMILIES.size(), ItemSounds.FAMILIES.size() * ItemSounds.TAKES])


func _item(kind: String, at: Vector3) -> Grabbable:
	var k: Dictionary = ItemCatalog.KINDS[kind]
	var it: Grabbable = FurnitureCatalog.make(kind, ItemCatalog.models_for(kind)[0])
	it.mass = float(k["mass"][0])
	it.set_meta("sound_test", true)
	add_child(it)
	it.global_position = at + Vector3.UP * (it.top_height() - it.global_position.y)
	it.name = "Rzecz_" + kind
	it._hush_until = 0.0
	return it


func _floor() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 2, 60)
	cs.shape = box
	cs.position.y = -1.0
	ground.add_child(cs)
	add_child(ground)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 2, 6)
	cam.make_current()


func _drops() -> void:
	_floor()
	print("%-12s %-14s %s" % ["rzecz", "rodzina", "upadek z 0,15 / 0,6 / 1,8 m: ile dźwięków, najgłośniejszy [dB]"])
	for kind: String in DROP:
		var line: String = ""
		var loud: Array[float] = []
		for h: float in [0.15, 0.6, 1.8]:
			ItemSounds.played = 0
			ItemSounds.last = []
			var it: Grabbable = _item(kind, Vector3(0, h, 0))
			var fam: String = ItemSounds.family_of(it)
			var top: float = -99.0
			var before: int = 0
			for i in 150:
				await get_tree().physics_frame
				if ItemSounds.played != before:
					before = ItemSounds.played
					top = maxf(top, ItemSounds.last[1])
					_check("%s gra rodzinę %s zamiast %s" % [kind, ItemSounds.last[0], fam], ItemSounds.last[0] == fam)
			if h == 0.15:
				line = "%-12s %-14s" % [kind, fam]
			line += "  %d x %5.1f" % [ItemSounds.played, top]
			loud.append(top)
			_check("%s z %.2f m: %d dźwięków" % [kind, h, ItemSounds.played], ItemSounds.played >= 1 and ItemSounds.played <= 7)
			var calm: int = ItemSounds.played
			for i in 60:
				await get_tree().physics_frame
			_check("%s po upadku dalej hałasuje" % kind, ItemSounds.played - calm <= 1)
			it.free()
		_check("%s: wyżej = głośniej" % kind, loud[0] < loud[1] and loud[1] < loud[2])
		print(line)
	# Dopiero co postawiona rzecz osiada po cichu.
	ItemSounds.played = 0
	var quiet: Grabbable = _item("m_krzeslo", Vector3(0, 0.1, 0))
	quiet._hush_until = Time.get_ticks_msec() / 1000.0 + 60.0
	for i in 60:
		await get_tree().physics_frame
	_check("świeżo postawiona rzecz gra", ItemSounds.played == 0)
