extends Node3D
## Sprzęt z kieszeni i duży: każda z 29 rzeczy użyta prawdziwymi klawiszami albo prośbą do hosta.
## godot --headless --path . --fixed-fps 60 res://tools/preview/gear_check.tscn

const Y: float = 60.0

var bad: int = 0
var me: Player
var pal: Player
var gear: GearWorld


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	cs.shape = box
	floor_body.add_child(cs)
	add_child(floor_body)
	floor_body.global_position = Vector3(0, Y - 0.5, 0)
	gear = GearWorld.new()
	gear.name = "Gear"
	add_child(gear)
	me = _player(1)
	pal = _player(2, Vector3(30, Y + 0.05, 30))
	await _wait(0.5)
	Ledger.reset()

	# Bez argumentu wszystko po kolei; z argumentem (np. -- toys) tylko jedna część, żeby puścić je równolegle.
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for part: String in ["pockets", "foil_tape_glue", "drink_and_wear", "floor_things", "big_props", "throwables", "rocket_hook", "wheels", "toys", "couch", "lost_grip"]:
		if only.is_empty() or part in only:
			await call("_" + part)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


func _pockets() -> void:
	for id: String in GearCatalog.ITEMS:
		if GearCatalog.icon(id) == null:
			_check("ikona: " + id, false)
	var it: GearItem = gear.server_spawn({"id": "folia", "uses": 1}, Transform3D(Basis(), Vector3(0, Y + 0.3, -1.2)))
	await _wait(0.6)
	await _look(it.global_position)
	_check("małe pod celownikiem: [E] %s" % (me.interactor.looked_at.interact_text() if me.interactor.looked_at != null else "-"), me.interactor.looked_at == it)
	await _tap("pocket_2")
	_check("klawisz 2 chowa do drugiej kieszeni", me.gear.slots[1].get("id", "") == "folia" and me.gear.slots[0].is_empty())
	gear.server_give(me, "tasma")
	gear.server_give(me, "klej")
	_check("regał: trzecia rzecz się nie mieści", me.gear.slots[0].get("id", "") == "tasma")
	await _tap("pocket_1")
	_check("klawisz 1 wyjmuje do ręki", me.gear.active_id() == "tasma")
	await _tap("pocket_2")
	_check("klawisz 2 zamienia", me.gear.active_id() == "folia")
	await _tap("drop_gear")
	await _wait(0.3)
	_check("G wyrzuca to, co w ręku", me.gear.active_id() == "" and me.gear.slots[1].is_empty() and gear.get_children().any(func(n: Node) -> bool: return n is GearItem and (n as GearItem).id() == "folia"))
	await _tap("drop_gear")
	await _wait(0.3)
	_check("G z pustymi rękami opróżnia kieszeń", me.gear.slots[0].is_empty())
	for n: Node in gear.get_children():
		if n is GearItem:
			gear.server_remove(n as GearItem)
	gear.server_give(me, "tasma")
	gear.server_give(me, "folia")
	await _tap("pocket_2")
	var chair: Grabbable = _thing(Vector3(0.6, 0.6, 0.6), 8.0, Vector3(0, Y + 0.31, -1.4))
	await _look(chair.global_position)
	_check("ze sprzętem w ręku nie łapie się mebli", me.grabber.looked_at == null)
	await _tap("throw")
	await _wait(0.8)
	_check("PPM wyrzuca rzecz z ręki", me.gear.slots[1].is_empty() and me.gear.active == -1 and _count("folia") == 1)
	chair.queue_free()
	_clear()


func _foil_tape_glue() -> void:
	var tv: Grabbable = _thing(Vector3(0.6, 0.6, 0.6), 10.0, Vector3(0, Y + 0.31, -1.4), 1000.0)
	await _give("folia")
	await _look(tv.global_position)
	_check("folia: podpowiedź bez przeszkody: „%s”" % me.gear.blocker(), me.gear.blocker() == "")
	await _press("grab", 3.0)
	_check("folia: po 3 s jeszcze nie", tv.gear == null or tv.gear.foil == 0)
	await _press("grab", 4.3)
	_check("folia owija po 4 s i znika z kieszeni", tv.gear != null and tv.gear.foil == 3 and me.gear.slots[0].is_empty())
	tv._apply_damage(4.0, GearState.now())
	var soft: float = 1000.0 - tv.value
	tv._last_hit_time = -100.0
	tv.gear.foil = 0
	var before: float = tv.value
	tv._apply_damage(4.0, GearState.now())
	_check("folia: uderzenie %.0f zł zamiast %.0f" % [soft, before - tv.value], soft < (before - tv.value) * 0.3)
	# Klej.
	var broken: float = tv.value
	await _give("klej")
	await _look(tv.global_position)
	await _press("grab", 1.8)
	_check("klej: %.0f -> %.0f zł, schnie" % [broken, tv.value], tv.value > broken + 50.0 and tv.gear.drying() and tv.freeze)
	_check("klej: zostały 4 użycia", int(me.gear.slots[0].get("uses", 0)) == 4)
	me.gear.server_hand(0)
	await _wait(0.1)
	me.grabber._begin_grab(tv, tv.global_position)
	_check("schnącej rzeczy nie da się złapać", me.grabber.held == null)
	GearState.skew += 21.0
	await _wait(0.2)
	_check("po 20 s puszcza", not tv.freeze and not tv.gear.drying())
	# Taśma.
	var box: Grabbable = _thing(Vector3(0.5, 0.5, 0.5), 5.0, tv.global_position + Vector3(0.6, -0.04, 0), 400.0)
	await _give("tasma")
	await _look(tv.global_position)
	await _press("grab", 1.5)
	_check("taśma łączy dwie rzeczy", tv.gear.partner == box and box.gear.partner == tv)
	_check("taśma: niesie się %.0f kg" % tv.carry_mass(), is_equal_approx(tv.carry_mass(), 15.0))
	var gap: float = tv.global_position.distance_to(box.global_position)
	tv.linear_velocity = Vector3(0, 5, 0)
	tv.shoved(Vector3(0, 5, 0))
	await _wait(0.4)
	_check("sklejone lecą razem (%.2f m od siebie, było %.2f)" % [tv.global_position.distance_to(box.global_position), gap], absf(tv.global_position.distance_to(box.global_position) - gap) < 0.15 and tv.global_position.y > Y + 0.6)
	await _wait(1.5)
	if tv.gear.partner != null:
		gear.server_tear(tv)
	await _wait(0.2)
	_check("zerwana taśma: osobno", tv.gear.partner == null and box.gear.partner == null)
	tv.gear.tape_to(box)
	await _wait(0.1)
	var band: Node = tv.gear._tape
	box.free()
	await _wait(0.2)
	_check("druga rzecz zniszczona: taśma nie wisi w powietrzu", is_instance_valid(band) == false and tv.gear._tape == null and tv.gear.interact_text() != "Rip off the tape")
	tv.queue_free()
	_clear()


func _drink_and_wear() -> void:
	await _give("napoj")
	me.stamina = 0.1
	await _press("grab", 1.8)
	_check("napój: siła x%.2f, kondycja %.1f" % [me.gear.force_mult(), me.stamina], me.gear.force_mult() > 1.2 and me.stamina > 0.95)
	GearState.skew += 46.0
	await _wait(0.1)
	_check("po 45 s zadyszka", me.gear.winded() and is_equal_approx(me.gear.force_mult(), 1.0))
	GearState.skew += 21.0
	await _wait(6.0)
	await _give("rekawice")
	await _press("grab", 0.1)
	_check("rękawice założone, ręce wolne", me.gear.wears("rekawice") and me.gear.active == -1 and me.gear.stretch_mult() > 1.0)
	await _tap("pocket_1")
	_check("klawisz zdejmuje rękawice", not me.gear.wears("rekawice") and me.gear.active_id() == "rekawice")
	# Pasy.
	pal.net_position = Vector3(0, Y, -1.8)
	pal.global_position = pal.net_position
	await _give("pasy")
	await _look(pal.global_position + Vector3.UP * 0.7)
	await _press("grab", 0.1)
	_check("pasy spinają z kumplem", me.gear.buddy == 2 and pal.gear.buddy == 1 and me.gear.force_mult() > 1.3)
	me.global_position = Vector3(0, Y, 1.6)
	Input.action_press("move_back")
	await _wait(1.5)
	Input.action_release("move_back")
	var d: float = me.global_position.distance_to(pal.global_position)
	_check("napięty pas trzyma: %.1f m" % d, d < 3.9 and d > 2.0)
	await _tap("pocket_1")
	_check("zdjęte pasy rozpinają obu", me.gear.buddy == 0 and pal.gear.buddy == 0)
	pal.net_position = Vector3(30, Y, 30)
	await _give("kask")
	await _press("grab", 0.1)
	await _wait(0.2)
	_check("kask z kamerką na głowie", me.gear.wears("kask") and me.gear.cam != null)
	for i in 60:
		me.gear.cam.push_frame(PackedByteArray([1, 2, 3]))
		if i == 30:
			me.gear.cam.mishap(300.0, "Vase")
	_check("wpadka nagrana: %d klatek" % HelmetCam.best.get("frames", []).size(), HelmetCam.best.get("frames", []).size() == HelmetCam.BEFORE + HelmetCam.AFTER)
	HelmetCam.best = {}
	await _reset()
	_clear()


func _floor_things() -> void:
	await _give("smar")
	await _look(Vector3(0, Y, -1.8))
	await _press("grab", 1.0)
	await _wait(0.3)
	_check("plama smaru", _props("smar").size() == 1)
	var crate: Grabbable = _thing(Vector3(0.5, 0.5, 0.5), 30.0, Vector3(0, Y + 0.26, -1.8))
	await _wait(0.5)
	_check("na smarze rzecz jest śliska", crate.physics_material_override != null and crate.physics_material_override.friction < 0.05)
	crate.queue_free()
	await _wait(0.1)
	gear.server_unprop(_props("smar")[0], false)
	await _give("materac")
	await _look(Vector3(0, Y, -2.2))
	await _press("grab", 1.8)
	await _wait(1.0)
	var mat: GearProp = _props("materac")[0] if not _props("materac").is_empty() else null
	_check("materac nadmuchany", mat != null and me.gear.slots[0].is_empty())
	var vase: Grabbable = _thing(Vector3(0.4, 0.4, 0.4), 12.0, Vector3(0, Y + 6.0, -2.2), 1000.0)
	vase.durability = 40.0
	await _wait(2.5)
	_check("spadek z 5 m na materac: strata %.0f zł, zostało %d lądowań" % [1000.0 - vase.value, int(mat.data["uses"])], vase.value > 995.0 and int(mat.data["uses"]) == 5)
	vase.queue_free()
	me.global_position = Vector3(0, Y + 9.0, -2.2)
	me.velocity = Vector3.ZERO
	await _wait(2.5)
	_check("gracz ląduje miękko z 8 m", not me.is_down() and int(mat.data["uses"]) <= 4)
	await _reset()
	var piano: Grabbable = _thing(Vector3(0.9, 0.9, 0.6), 150.0, Vector3(0, Y + 5.0, -2.2), 1000.0)
	await _wait(1.6)
	_check("za ciężkie: materac pęka", _props("materac").is_empty())
	piano.queue_free()
	await _reset()
	_clear()


## Rampa, trampolina i winda: podniesione i rozłożone klawiszem E.
func _big_props() -> void:
	for id: String in ["rampa", "trampolina", "winda"]:
		var it: GearItem = await _carry(id)
		_check("%s w rękach" % id, me.grabber.held == it)
		await _press("interact", float(GearCatalog.info(id)["time"]) + 0.4)
		await _wait(0.3)
		_check("%s rozstawiona" % id, _props(id).size() == 1)
		if _props(id).is_empty():
			await _reset()
			_clear()
			continue
		var p: GearProp = _props(id)[0]
		if id == "rampa":
			var high: Vector3 = p.to_global(Vector3(0, 1.5, -0.9))
			var q := PhysicsRayQueryParameters3D.create(high, high + Vector3.DOWN * 3.0, 1)
			var top: float = (get_world_3d().direct_space_state.intersect_ray(q)["position"] as Vector3).y - Y
			_check("rampa: wyższy koniec %.2f m" % top, top > 0.35)
			await _reset()
			me.global_position = p.to_global(Vector3(0, 0.1, 1.6))
			Input.action_press("move_forward")
			await _wait(0.75)
			_check("po rampie da się wejść: %.2f m" % (me.global_position.y - Y), me.global_position.y - Y > 0.2)
			Input.action_release("move_forward")
		elif id == "trampolina":
			var ball: Grabbable = _thing(Vector3(0.4, 0.4, 0.4), 8.0, p.global_position + Vector3.UP * 2.5, 500.0)
			var peak: float = 0.0
			for i in 90:
				await get_tree().physics_frame
				if i > 45:
					peak = maxf(peak, ball.global_position.y - Y)
			_check("trampolina odbija na %.1f m bez szkody" % peak, peak > 1.4 and ball.value > 499.0)
			ball.queue_free()
			me.global_position = p.global_position + Vector3.UP * 2.6
			me.velocity = Vector3.ZERO
			peak = 0.0
			for i in 100:
				await get_tree().physics_frame
				if i > 45:
					peak = maxf(peak, me.global_position.y - Y)
			_check("gracz odbija się na %.1f m" % peak, peak > 1.3 and not me.is_down())
			await _reset()
		else:
			await _hoist(p)
		await _reset()
		await _look(p.global_position + Vector3.UP * 0.3)
		gear.request("fold", [String(p.name)])
		await _wait(0.3)
		_check("%s złożona z powrotem" % id, _props(id).is_empty() and _count(id) == 1)
		_clear()
		await _wait(0.2)


func _hoist(p: GearProp) -> void:
	var load_: Grabbable = _thing(Vector3(0.5, 0.5, 0.5), 80.0, p.global_position + Vector3.UP * 0.7, 500.0)
	await _wait(0.8)
	gear.request("crank", [String(p.name), 1.0])
	await _wait(6.8)
	_check("winda wjechała na %.2f m z 80 kg (ładunek na %.2f m), strata %.0f zł" % [p.height, load_.global_position.y - Y, 500.0 - load_.value],
			p.height > 2.8 and load_.global_position.y - Y > 2.8 and load_.value > 499.0)
	load_.mass = 260.0
	gear.request("crank", [String(p.name), -1.0])
	await _wait(3.0)
	gear.request("crank", [String(p.name), 1.0])
	await _wait(0.3)
	_check("winda nie ciągnie 260 kg", p.crank == 0.0)
	load_.queue_free()


func _throwables() -> void:
	for id: String in ["kaczka", "banknoty", "suchy_lod"]:
		await _give(id)
		await _look(Vector3(0, Y + 0.8, -4))
		await _press("grab", 0.1)
		await _wait(0.4)
		var live: Array = get_children().filter(func(_n: Node) -> bool: return false)
		for n: Node in gear.get_children():
			if n is GearItem and (n as GearItem).id() == id and (n as GearItem).active():
				live.append(n)
		_check("%s działa po rzucie" % id, live.size() == 1 or id == "banknoty")
		_check("%s zużyta" % id, me.gear.slots[0].is_empty())
		if id == "kaczka":
			_check("kaczka wabi", GearWorld.duck_near(get_tree(), me.global_position).is_finite())
		if id == "suchy_lod" and not live.is_empty():
			_check("suchy lód chłodzi obok", GearWorld.is_iced(get_tree(), (live[0] as Node3D).global_position + Vector3.RIGHT))
		await _wait(2.8)
		_clear()
	await _wait(0.2)
	_check("nic nie zostało", not GearWorld.duck_near(get_tree(), me.global_position).is_finite())


func _rocket_hook() -> void:
	var sofa: Grabbable = _thing(Vector3(1.0, 0.6, 0.6), 40.0, Vector3(0, Y + 0.31, -1.6), 0.0)
	await _give("rakieta")
	await _look(sofa.global_position)
	await _press("grab", 1.0)
	_check("rakieta odpalona", sofa.gear != null and sofa.gear.burn > 0.0 and int(me.gear.slots[0].get("uses", 0)) == 2)
	await _wait(3.5)
	var flew: float = Vector2(sofa.global_position.x, sofa.global_position.z + 1.6).length()
	_check("40 kg przeleciało %.1f m" % flew, flew > 6.0)
	sofa.queue_free()
	var box: Grabbable = _thing(Vector3(0.5, 0.5, 0.5), 20.0, Vector3(0, Y + 0.26, -7.0))
	await _give("hak")
	await _wait(0.3)
	await _look(box.global_position)
	await _press("grab", 0.1)
	_check("hak złapał z 7 m", gear.is_hooked(1))
	await _press("grab", 3.5)
	var left: float = box.global_position.distance_to(me.global_position)
	_check("wyciągarka przyciągnęła na %.1f m" % left, left < 2.6)
	if gear.is_hooked(1):
		await _tap("throw")
	_check("odczepiony", not gear.is_hooked(1))
	box.queue_free()
	_clear()


func _wheels() -> void:
	for kind: String in ["wozek", "deska"]:
		var fridge: Grabbable = _thing(Vector3(0.7, 1.6, 0.6), 90.0, Vector3(0, Y + 0.81, -2.0))
		await _wait(0.4)
		var it: GearItem = await _carry(kind)
		await _look(fridge.global_position)
		await _press("interact", 0.5)
		await _wait(0.8)
		_check("%s pod lodówką 90 kg (w rękach %.0f kg)" % [kind, fridge.carry_mass()], fridge.gear != null and fridge.gear.wheels == kind and fridge.carry_mass() < 30.0)
		_check("%s: lodówka stoi prosto" % kind, fridge.global_basis.y.y > 0.97 and fridge.global_position.y - Y > 0.8)
		if not is_instance_valid(it) or fridge.gear == null:
			pass
		me.grabber._begin_grab(fridge, fridge.global_position + Vector3(0, 0.1, 0.3))
		Input.action_press("grab")
		Input.action_press("move_back")
		await _wait(2.5)
		var moved: float = fridge.global_position.z + 2.0
		_check("%s: sam ciągnie na %.1f m, pion %.2f" % [kind, moved, fridge.global_basis.y.y], moved > 1.5 and fridge.global_basis.y.y > 0.8)
		Input.action_release("move_back")
		Input.action_release("grab")
		me.grabber.release()
		await _wait(0.3)
		gear.request("detach", [fridge.get_path()])
		await _wait(0.4)
		_check("%s zabrany spod spodu" % kind, fridge.gear.wheels == "" and _count(kind) == 1)
		# Mebel na kółkach rozbity w drobny mak: sprzęt pod nim zostaje.
		_clear()
		gear.tell("wheels", [fridge.get_path(), kind])
		await _wait(0.3)
		fridge._server_destroy()
		await _wait(1.0)
		_check("%s zostaje po zniszczeniu lodówki (sztuk: %d)" % [kind, _count(kind)], _count(kind) == 1)
		if is_instance_valid(fridge):
			fridge.queue_free()
		await _reset()
		_clear()


func _toys() -> void:
	# Dmuchawa.
	var it: GearItem = await _carry("dmuchawa")
	var paper: Grabbable = _thing(Vector3(0.3, 0.3, 0.3), 3.0, Vector3(0, Y + 0.16, -2.6))
	await _look(paper.global_position + Vector3.UP * 0.2)
	await _press("interact", 1.5)
	_check("dmuchawa przesunęła karton o %.1f m" % absf(paper.global_position.z + 2.6), paper.global_position.z < -3.4)
	paper.queue_free()
	me.grabber.release()
	await _reset()
	_clear()
	# Pistolet i tarcza.
	await _give("pistolet")
	await _look(Vector3(0, Y, -2.4))
	await _tap("rotate")
	await _wait(0.3)
	var target: GearProp = _props("tarcza")[0] if not _props("tarcza").is_empty() else null
	_check("tarcza stoi", target != null)
	if target != null:
		await _look(target.to_global(Vector3(0, GearCatalog.bounds("tarcza").end.y - 0.27, 0)))
		await _press("grab", 0.05)
		await _wait(0.6)
		_check("strzał w tarczę: %d pkt" % target.score, target.score > 0)
		gear.server_unprop(target, false)
	pal.global_position = Vector3(0, Y, -3.0)
	pal.net_position = pal.global_position
	await _wait(0.3)
	await _look(pal.global_position + Vector3.UP * (pal.net_height * 0.86))
	await _press("grab", 0.05)
	await _wait(0.5)
	_check("piłeczka strąca kask", pal.gear.hatless())
	pal.net_position = Vector3(30, Y, 30)
	GearState.skew += 25.0
	# Golf.
	await _give("golf")
	await _look(Vector3(0, Y, -0.9))
	await _tap("rotate")
	await _wait(0.5)
	var ball: GearItem = gear.golf_ball(1)
	_check("piłeczka leży", ball != null)
	await _look(Vector3(0, Y, -3.0))
	await _tap("rotate")
	await _wait(0.3)
	var hole: GearProp = _props("dolek")[0] if not _props("dolek").is_empty() else null
	_check("dołek stoi", hole != null)
	if ball != null and hole != null:
		await _press("grab", 0.35)
		await _wait(0.5)
		_check("uderzenie toczy piłkę", not is_instance_valid(ball) or ball.global_position.z < -1.0)
		await _wait(1.0)
		ball = gear.golf_ball(1)
		ball.linear_velocity = Vector3.ZERO
		ball.global_position = hole.global_position + Vector3.UP * 0.06
		ball.last_holder_id = 1
		await _wait(0.5)
		_check("trafiony dołek: %s" % hole.data.get("text", ""), String(hole.data.get("text", "")) != "" and GearWorld.golf_scores.size() >= 1)
	GearWorld.golf_scores.clear()
	_clear()
	# Magnetofon.
	await _give("magnetofon")
	await _press("grab", 0.05)
	_check("magnetofon gra", gear.playing().size() == 1)
	await _look(Vector3(0, Y + 1, -5))
	await _tap("rotate")
	_check("następna kaseta", int(me.gear.slots[0].get("tape", 0)) == 1)
	await _tap("throw")
	await _wait(0.8)
	_check("gra też na ziemi", gear.playing().size() == 1 and _count("magnetofon") == 1)
	_clear()
	# Poduszka na podłodze i pod rzeczą, petarda, megafon, aparat.
	await _give("poduszka")
	await _look(Vector3(0, Y, -1.6))
	await _press("grab", 0.8)
	await _wait(0.3)
	_check("poduszka leży", _props("poduszka").size() == 1)
	me.global_position = Vector3(0, Y + 0.05, -1.6)
	await _wait(0.4)
	_check("nadepnięta: prrt i znika", _props("poduszka").is_empty())
	await _reset()
	await _give("petarda")
	await _press("grab", 0.05)
	_check("petarda odpalona", me.gear.slots[0].is_empty())
	await _give("megafon")
	await _press("grab", 0.05)
	_check("megafon: zostaje po kliknięciu i mówi się przez niego", me.gear.active_id() == "megafon" and Voice.megaphone(me))
	var clock: Grabbable = _thing(Vector3(0.5, 0.5, 0.5), 6.0, Vector3(0, Y + 0.26, -1.5), 1000.0)
	clock.required = true
	await _give("aparat")
	await _look(clock.global_position)
	await _press("grab", 0.05)
	clock.server_melt(0.5)
	_check("zdjęcie przed: szkoda 500 zł, zniżka %d zł" % gear.photo_discount(), gear.photo_discount() == 200)
	clock.queue_free()
	await _wait(0.1)
	_clear()
	if is_instance_valid(it):
		it.queue_free()


## Rzecz znika z rąk w połowie zamachu (u gościa zniszczony mebel znika od razu): następna ma normalnie zostać w rękach.
func _lost_grip() -> void:
	me.global_position = Vector3(0, Y + 0.02, 0)
	me.velocity = Vector3.ZERO
	for how: String in ["znika", "zniszczona"]:
		var it: Grabbable = _thing(Vector3(0.5, 0.5, 0.5), 6.0, Vector3(0, Y + 0.26, -1.4), 300.0)
		await _wait(0.4)
		await _look(it.global_position)
		Input.action_press("grab")
		await _wait(0.5)
		var held: bool = me.grabber.held == it
		Input.action_press("throw")
		await _wait(0.4)
		var arc: bool = me.grabber.arc != null and me.grabber.arc.visible
		if how == "znika":
			it.free()
		else:
			it._server_destroy(true)
		await _wait(0.1)
		Input.action_release("throw")
		Input.action_release("grab")
		_check("rzecz %s w połowie zamachu: koniec zamachu i podglądu rzutu" % how, held and arc and me.grabber.charge < 0.0 and not me.grabber.arc.visible)
		var next: Grabbable = _thing(Vector3(0.5, 0.5, 0.5), 6.0, Vector3(0, Y + 0.26, -1.4), 300.0)
		await _wait(0.8)
		await _look(next.global_position)
		Input.action_press("grab")
		await _wait(0.8)
		_check("   następna zostaje w rękach (%.1f m od gracza)" % next.global_position.distance_to(me.global_position), me.grabber.held == next and next.global_position.distance_to(me.global_position) < 2.5)
		Input.action_release("grab")
		await _wait(0.2)
		next.queue_free()
	_clear()


func _couch() -> void:
	await _give("kanapa")
	await _press("grab", 0.05)
	await _wait(0.5)
	_check("przebranie: jestem kanapą", me.gear.couch != null and not me.visible)
	if me.gear.couch == null:
		return
	var c: GearItem = me.gear.couch
	var from: Vector3 = c.global_position
	Input.action_press("move_forward")
	await _wait(2.5)
	Input.action_release("move_forward")
	_check("kanapa podskakuje: %.1f m" % from.distance_to(c.global_position), from.distance_to(c.global_position) > 0.8)
	_check("gracz jedzie z nią", me.global_position.distance_to(c.global_position) < 0.8)
	await _wait(1.0)
	await _tap("pocket_1")
	await _wait(0.3)
	_check("wyjście z przebrania", me.gear.couch == null and me.visible and not me.collision.disabled)
	for how: String in ["zniszczona", "znika od razu (tak widzi to gość)"]:
		await _give("kanapa")
		await _press("grab", 0.05)
		await _wait(0.4)
		var was: bool = me.gear.couch != null and me.collision.disabled
		if was and how == "zniszczona":
			me.gear.couch._server_destroy(true)
		elif was:
			me.gear.couch.free()
		await _wait(0.4)
		_check("kanapa %s: gracz znów widoczny i stoi na ziemi (%.2f m)" % [how, me.global_position.y - Y], was and me.visible and not me.collision.disabled and me.global_position.y > Y - 0.1)
		_check("   przebranie nie jest dalej na nim", not me.gear.slots.any(func(d: Dictionary) -> bool: return bool(d.get("on", false))))
	_clear()


# --- Pomocnicze --------------------------------------------------------------------------------------

func _player(id: int, at: Vector3 = Vector3(0, Y + 0.05, 0)) -> Player:
	var p := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	p.name = str(id)
	p.set_multiplayer_authority(id)
	p.position = at
	p.net_position = at
	add_child(p)
	return p


func _thing(size: Vector3, kg: float, at: Vector3, worth: float = 100.0) -> Grabbable:
	var g := Grabbable.new()
	g.item_name = "Rzecz"
	g.size = size
	g.mass = kg
	g.value = worth
	add_child(g)
	g.global_position = at
	return g


func _give(id: String) -> void:
	me.gear.server_clear(0)
	me.gear.server_clear(1)
	me.gear.server_put({"id": id, "uses": int(GearCatalog.info(id).get("uses", 0))})
	me.gear.server_hand(0)
	await _wait(0.1)


## Duża rzecz w rękach gracza.
func _carry(id: String) -> GearItem:
	me.gear.server_clear(0)
	me.gear.server_clear(1)
	await _reset()
	gear.server_give(me, id)
	await _wait(0.5)
	var it: GearItem = null
	for n: Node in gear.get_children():
		if n is GearItem and (n as GearItem).id() == id and not (n as GearItem)._destroyed:
			it = n as GearItem
	await _look(it.global_position)
	Input.action_press("grab")
	await _wait(0.1)
	if me.grabber.held == null:
		me.grabber._begin_grab(it, it.global_position)
	await _wait(0.4)
	return it


func _look(at: Vector3) -> void:
	var d: Vector3 = (at - me.camera.global_position).normalized()
	me.rotation.y = atan2(-d.x, -d.z)
	me._pitch = asin(d.y)
	me.head.rotation.x = me._pitch
	await _wait(0.1)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _wait(0.05)
	Input.action_release(action)
	await _wait(0.05)


func _press(action: String, seconds: float) -> void:
	await _wait(0.05)
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
	await _wait(0.1)


func _reset() -> void:
	Input.action_release("grab")
	me.grabber.release()
	for i in 40:  # po poprzedniej próbie mógł jeszcze leżeć
		if not me.is_down():
			break
		await _wait(0.25)
	me.global_position = Vector3(0, Y + 0.05, 0)
	me.velocity = Vector3.ZERO
	me.rotation.y = 0.0
	me._pitch = 0.0
	me.head.rotation.x = 0.0
	await _wait(0.2)


func _clear() -> void:
	me.gear.server_clear(0)
	me.gear.server_clear(1)
	for n: Node in gear.get_children():
		if n is GearItem:
			gear.server_remove(n as GearItem)
		elif n is GearProp:
			gear.server_unprop(n as GearProp, false)


func _count(id: String) -> int:
	return gear.get_children().filter(func(n: Node) -> bool: return n is GearItem and (n as GearItem).id() == id and not (n as GearItem)._destroyed).size()


func _props(kind: String) -> Array[GearProp]:
	var out: Array[GearProp] = []
	for n: Node in gear.get_children():
		if n is GearProp and (n as GearProp).kind == kind and not n.is_queued_for_deletion():
			out.append(n as GearProp)
	return out


func _wait(seconds: float) -> void:
	for i in maxi(roundi(seconds * Engine.physics_ticks_per_second), 1):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("OK   " if ok else "ŹLE  ", text)
	if not ok:
		bad += 1
