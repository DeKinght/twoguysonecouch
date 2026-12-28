extends "res://tools/preview/restart_check.gd"
## Po nocnym włamaniu wraca dokładnie ten sam dzień: niebo, mgła, słońce i chmury jak przed nocą (też gdy zdążyło zaświtać).
## godot --headless --path . --fixed-fps 60 res://tools/preview/dawn_check.tscn -- <port>

var _day: Dictionary = {}


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	TestCompany.open()
	var a: PackedStringArray = OS.get_cmdline_user_args()
	Net.host_game(int(a[0]) if a.size() > 0 else 27755)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	await _until(func() -> bool: return Net.get_player(1) != null and not LoadingScreen.busy(), 60.0)
	await _sec(1.0)
	var hq: Node = get_tree().current_scene
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	_day = await _trip(hq, pc)
	pc._broadcast(0, _find("noc_tesciowa"), 1, 4242)
	await _until(func() -> bool: return hq.world != null and not LoadingScreen.busy(), 80.0)
	await _sec(1.0)
	var night: Dictionary = _look(hq)
	await _lights(hq)
	Night.dawn(0.7)
	pc._broadcast(0, "", 0, 0)
	await _sec(3.0)
	var after: Dictionary = await _trip(hq, pc)
	print("     sprawdzonych ustawień: %d, w nocy inne: %d" % [_day.size(), _day.keys().filter(func(k: String) -> bool: return str(_day[k]) != str(night.get(k))).size()])
	for k: String in _day:
		if after.has(k) and str(_day[k]) != str(after[k]):
			_check("%s: przed nocą %s, po nocy %s" % [k, _day[k], after.get(k)], false)
	_check("dzień po nocy taki sam", bad == 0)
	_check("po nocy bus bez nocnych świateł", get_tree().root.find_children("Reflektory", "", true, false).is_empty())
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 1))


## Światła aut nocą: bus zawsze, wózek i kradzione auto tylko z kierowcą.
func _lights(hq: Node) -> void:
	var me: Player = Net.get_player(1)
	var van: Van = null
	var lift: Van = null
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Forklift:
			lift = v
		elif v is Van and (v as Van).is_company_van():
			van = v
	_check("bus świeci, pusty wózek nie", van.has_node("Reflektory") and not lift.has_node("Reflektory"))
	_check("klosze busa świecą", (van.mat_cab.get_shader_parameter("lamp_color") as Color).a > 0.5)
	var car: StolenCar = hq.world.get_node("Traffic")._add_stolen(987654, 0, 0, Transform3D(Basis(), van.global_position + Vector3(0, 0.6, -14)))
	await _sec(1.0)
	_check("puste kradzione auto nie świeci", not car.has_node("Reflektory"))
	for v: Van in [car, lift]:
		v._server_interact(1, "seat0")
		await _sec(1.0)
		_check("%s z kierowcą świeci" % v.name, me.vehicle == v and v.has_node("Reflektory"))
		v.request_exit()
		await _sec(1.5)
		_check("%s bez kierowcy gaśnie" % v.name, me.vehicle == null and not v.has_node("Reflektory"))


## Wolna jazda w dzień: jak wygląda miasto (każde ustawia mgłę i niebo po swojemu).
func _trip(hq: Node, pc: JobComputer) -> Dictionary:
	pc._broadcast(0, JobComputer.FREE_ROAM, 1, 4242)
	await _until(func() -> bool: return hq.world != null and not LoadingScreen.busy(), 80.0)
	await _sec(1.0)
	var out: Dictionary = _look(hq)
	pc._broadcast(0, "", 0, 0)
	await _sec(3.0)
	return out


func _look(hq: Node) -> Dictionary:
	var out: Dictionary = {}
	for n: Node in hq.get_children():
		if n is WorldEnvironment:
			var env: Environment = (n as WorldEnvironment).environment
			_props(out, "env.", env)
			_props(out, "sky.", env.sky.sky_material)
		elif n is DirectionalLight3D:
			_props(out, "sun.", n)
	var dome := hq.get_node_or_null("Clouds") as MeshInstance3D
	if dome != null:
		var mat := (dome.mesh as SphereMesh).material as ShaderMaterial
		for p: Dictionary in mat.shader.get_shader_uniform_list():
			var v: Variant = mat.get_shader_parameter(p["name"])
			if v != null:                  # nieustawione = domyślne z shadera
				out["chmury." + String(p["name"])] = v
	return out


func _props(out: Dictionary, pre: String, o: Object) -> void:
	for p: Dictionary in o.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_STORAGE and not int(p["type"]) in [TYPE_OBJECT, TYPE_NIL, TYPE_ARRAY]:
			out[pre + String(p["name"])] = o.get(p["name"])
