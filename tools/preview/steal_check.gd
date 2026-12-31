extends Node3D
## Wytrych do aut: zaparkowane auto na celowniku, zapadki, alarm przy pudle, auto pod graczem, jazda każdym modelem z parkingu, policja i wysiadanie.
## godot --headless --path . --fixed-fps 60 res://tools/preview/steal_check.tscn -- [jazda] [zdjecia=<katalog>]
## jazda = tylko modele na placu; zdjecia = z oknem (xvfb), po ujęciu z każdego etapu

var bad: int = 0
var gen: WorldGenerator
var me: Player
var gear: GearWorld
var traffic: TrafficManager
var alerts: Array[String] = []
var out: String = ""


func _ready() -> void:
	seed(3)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("zdjecia="):
			out = a.trim_prefix("zdjecia=")
			DirAccess.make_dir_recursive_absolute(out)
			RenderingServer.render_loop_enabled = false     # rysujemy tylko same ujęcia
			_light()
	Company.save_path = "user://test_steal.cfg"
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	gen = WorldGenerator.new()
	gen.name = "World"
	gen.free_roam = true
	add_child(gen)
	gen.generate(7)
	traffic = gen.get_node("Traffic")
	gear = GearWorld.new()
	gear.name = "Gear"
	add_child(gear)
	me = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	me.name = "1"
	add_child(me)
	Net.players[1] = me
	add_to_group("hud")
	await _frames(10)
	_check("ruch w grupie", TrafficManager.of(get_tree()) == traffic)
	if not "jazda" in OS.get_cmdline_user_args():
		await _theft()
	if out == "":
		await _drive_all()
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 1))


func show_alert(text: String, _style: String = "") -> void:
	alerts.append(text)


func _theft() -> void:
	var road: Array = _straight()
	var at: Vector3 = gen.on_ground((road[0] as Vector3) + (road[1] as Vector3) * 30.0) + Vector3(0, 0.02, 0)
	traffic.set_physics_process(false)
	for id: int in traffic.cars.keys():
		traffic._despawn(id)
	var car: TrafficCar = traffic._create(501, NpcCars.names().find("sedan"), 4, Transform3D(Basis(Vector3.UP, PI * 0.5), at), -1, true)
	await _frames(20)
	# Bez wytrycha: widać, że zamknięte, a E nic nie robi.
	_stand(car, 2.0)
	await _frames(3)
	_check("auto na celowniku: %s" % (me.car_pick.car_title() if me.car_pick.aimed != null else "-"), me.car_pick.aimed == car and me.car_pick.car_title().begins_with("Locked"))
	await _shot("1_zamkniete")
	me._on_interact()
	_check("bez wytrycha nie ruszy", not me.car_pick.active())
	traffic.request_steal(501)
	_check("host też nie uwierzy na słowo", traffic.cars.has(501) and traffic.stolen.is_empty())
	# Z wytrychem.
	me.gear.server_put({"id": "wytrych"})
	await _frames(3)
	_check("z wytrychem: %s" % me.car_pick.car_title(), me.car_pick.ready_to_pick() and me.car_pick.car_title().begins_with("Borrow"))
	await _shot("2_wytrych")
	me._on_interact()
	_check("zapadki ruszyły (%d)" % me.car_pick.need, me.car_pick.active() and me.car_pick.need == 3 and HeistWork.busy(me) == me.car_pick)
	await _frames(20)
	await _shot("3_zapadki")
	for i in 12:                          # pudła aż do alarmu
		me.car_pick.progress = fmod(me.car_pick.zone.y + 0.1, 1.0)
		me.car_pick.tap()
		if traffic._alarms.has(501):
			break
	_check("pudło włącza alarm", traffic._alarms.has(501))
	for i in 30:
		traffic._tick_alarms(1.0 / 60.0)
	for i in 3:
		me.car_pick.progress = (me.car_pick.zone.x + me.car_pick.zone.y) * 0.5
		me.car_pick.tap()
	await _frames(6)
	var mine: StolenCar = traffic.stolen.get(501)
	_check("zaparkowane zniknęło, jest nasze", mine != null and not traffic.cars.has(501))
	if mine == null:
		return
	_check("siedzę za kierownicą, postaci nie widać", me.vehicle == mine and me.seat == Van.SEAT_DRIVER and not me.visible)
	_check("to nie jest firmowy bus: %s" % (me._nearest_van() == null), not mine.is_company_van() and me._nearest_van() == null and mine.crew == null)
	await _frames(60)
	await _shot("4_za_kierownica")
	await _frames(40)
	var set_: AudioStreamPlayer3D = mine.radio._music
	_check("w kabinie radio słychać wprost, bez względu na kamerę: %.0f dB" % set_.volume_db, set_.attenuation_model == AudioStreamPlayer3D.ATTENUATION_DISABLED
			and is_equal_approx(set_.volume_db, VanRadio.MUSIC_DB + VanRadio.INSIDE_DB))
	_check("silnik chodzi, radio gra", mine._engine != null and mine.net_radio.x > 0)
	# Policja: radiowóz obok jadącego auta.
	var cop: TrafficCar = traffic._create(777, NpcCars.names().find("policja"), 0, mine.global_transform.translated(mine.global_basis.x * 6.0))
	cop.freeze = true
	mine._calm = 0.0
	var money: int = Company.money
	for i in 60 * 14:
		cop.global_position = mine.global_position + mine.global_basis.x * 6.0
		mine._server_set_input(1, 0.5 if mine.linear_velocity.length() < 6.0 else 0.0, clampf(mine.global_basis.z.signed_angle_to(road[1], Vector3.UP) * 2.0, -1, 1), false)
		await get_tree().physics_frame
		if Company.money < money:
			break
	await _shot("5_kontrola")
	_check("kontrola i mandat: %d zł (%s)" % [Company.money - money, alerts.back() if not alerts.is_empty() else "-"], Company.money == money - StolenCar.FINE and alerts.size() >= 2)
	traffic._despawn(777)
	# Wysiadanie i drugi raz do środka już bez wytrycha.
	mine.linear_velocity = Vector3.ZERO
	await _frames(30)
	mine.request_exit()
	await _frames(5)
	_check("wysiadka obok auta: %.1f m" % me.global_position.distance_to(mine.global_position), me.vehicle == null and me.visible and me.global_position.distance_to(mine.global_position) < 3.5)
	await _frames(40)
	_check("na ulicy radio znów cichnie z odległością: %.0f dB" % mine.radio._music.volume_db, mine.radio._music.attenuation_model == AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			and mine.radio._music.max_distance > 0.0)
	me.gear.server_clear(0)
	mine.request_interact("seat0")
	await _frames(5)
	_check("wsiadam z powrotem bez wytrycha", me.vehicle == mine)
	mine.request_exit()
	await _frames(3)
	me.global_position += Vector3(StolenCar.FINE * 2.0, 0, 0)
	traffic._views = [[me.global_position, Vector3.FORWARD, 0.0]]
	traffic._update_stolen()
	_check("porzucone daleko znika", traffic.stolen.is_empty())
	await _frames(2)


func _light() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	RenderTuning.tune_sun(sun)
	RenderTuning.apply_mood(self)


func _shot(label: String) -> void:
	if out == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(label + ".png"))
	RenderingServer.render_loop_enabled = false


## Każdy model, który może stać na parkingu: stoi na kołach, przyspiesza, hamuje i skręca bez dachowania.
func _drive_all() -> void:
	traffic.set_physics_process(false)
	for id: int in traffic.cars.keys():
		traffic._despawn(id)
	var road: Array = _straight()
	var dir: Vector3 = road[1]
	me.global_position = (road[0] as Vector3) + Vector3(0, 60, 0)
	me.set_physics_process(false)
	var lane: int = 0
	var run: Array = []
	for n: String in NpcCars.names():
		if float(NpcCars.CARS[n][1]) <= 0.0:
			continue
		var t := Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), Vector3(0, 400.0, 0))
		var pad := StaticBody3D.new()       # płaski plac wysoko nad miastem, osobny dla każdego auta
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1200, 2, 500)
		cs.shape = box
		pad.add_child(cs)
		add_child(pad)
		pad.global_position = Vector3(500, 399, lane * 520.0)
		t.origin = Vector3(0, 400.05, lane * 520.0)
		var car: StolenCar = traffic._add_stolen(900 + lane, NpcCars.names().find(n), lane, t)
		run.append([n, car, t.origin])
		lane += 1
	await _frames(90)
	for r: Array in run:
		var c: StolenCar = r[1]
		r.append(c.global_position.y - 400.0)
		r.append(c.wheels_down())
	for i in 60 * 7:
		for r: Array in run:
			_push(r[1], 1.0, 0.0, dir)
		await get_tree().physics_frame
	for r: Array in run:
		r.append((r[1] as StolenCar).speed_kmh())
	for i in 60 * 3:                      # zakręt na pełnym gazie
		for r: Array in run:
			_push(r[1], 0.6, 0.8, Vector3.ZERO)
		await get_tree().physics_frame
	for r: Array in run:
		r.append((r[1] as StolenCar).global_basis.y.y)
	for i in 60 * 5:
		for r: Array in run:
			var c: StolenCar = r[1]
			_push(c, -1.0 if c.net_speed > 0.6 else 0.0, 0.0, Vector3.ZERO)
		await get_tree().physics_frame
	for r: Array in run:
		var c: StolenCar = r[1]
		var ok: bool = absf(r[3]) < 0.09 and r[4] == 4 and r[5] > 45.0 and r[5] < c.max_speed_kmh * 1.06 and r[6] > 0.8 and c.speed_kmh() < 4.0
		_check("%-11s stoi %+.2f m na %d kołach, po 7 s %3.0f km/h (maks. %3.0f), pion w zakręcie %.2f, po hamowaniu %.1f km/h, miejsc %d" % [r[0], r[3], r[4], r[5], c.max_speed_kmh, r[6], c.speed_kmh(), c.seat_count()], ok)


func _push(c: StolenCar, gas: float, steer: float, keep: Vector3) -> void:
	c.net_seats[0] = 2
	if keep != Vector3.ZERO:
		steer = clampf(c.global_basis.z.signed_angle_to(keep, Vector3.UP) * 2.0, -1.0, 1.0)
	c._server_set_input(2, gas, steer, false)


## Staje przy lewych drzwiach i patrzy na szybę.
func _stand(car: TrafficCar, d: float) -> void:
	var side: Vector3 = car.global_basis.x.normalized()
	me.global_position = car.global_position + side * (car.half_w + d * 0.55) + Vector3.UP * 0.1
	me.velocity = Vector3.ZERO
	me.rotation = Vector3(0, atan2(side.x, side.z), 0)
	me.head.rotation.x = -0.35
	me._pitch = -0.35


func _straight() -> Array:
	var best: Array = []
	var longest: int = 0
	for m: Vector2i in gen._road_mask:
		var n: int = 0
		while gen._road_mask.has(m + Vector2i(n, 0)) and gen.terrain.is_flat(m + Vector2i(n, 0)) and not gen.curves.at.has(m + Vector2i(n, 0)):
			n += 1
		if n > longest:
			longest = n
			best = [gen._center(m) + Vector3(0, 0, 1.4), Vector3(1, 0, 0)]
	return best


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", what)
	bad += int(not ok)
