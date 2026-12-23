class_name JobComputer
extends Node3D
## Komputer ze zleceniami (Siedziba, biurko). E = usiądź do komputera.
##
## Z komputera korzysta jedna osoba naraz: kto go używa, wie host (`user_id`) i rozsyła
## to wszystkim. Pozostali widzą "Komputer zajęty". Przyjęte zlecenie też trzyma host.
## Węzeł musi mieć tę samą nazwę/ścieżkę u każdego gracza (tworzy go skrypt poziomu).

signal state_changed
## Zlecenie rozliczone (u każdego gracza) - dane z JobCatalog.compute_result.
signal job_finished(result: Dictionary)
## Komunikat rynku (konkurencja zabrała ofertę, wynik przetargu) - u każdego gracza.
signal market_notice(text: String, style: String)

## Zlecenia na liście losuje JobBoard z `board_seed` (host losuje ziarno, rozsyła je razem ze
## stanem komputera; po każdym zakończonym zleceniu - nowa tablica). Zasady wypłaty: JobCatalog.
## Pętla: Przyjmij -> miasto się generuje -> meble z domu klienta do pustego domu ->
## powrót do Siedziby -> "Zakończ zlecenie" (zamknięta brama, wszyscy w środku) -> rozliczenie,
## miasto znika, można przyjąć następne.

## Wolna jazda ("uruchom bez zlecenia"): w accepted_job zamiast id zlecenia. Miasto się generuje,
## brama się otwiera, ale nie ma domu klienta, mebli ani wypłaty. Kończy się tak jak zlecenie:
## przy komputerze, w Siedzibie, z zamkniętą bramą.
const FREE_ROAM: String = "free_roam"
## Po ilu sekundach w miejsce zabranej oferty wpada nowa.
const MARKET_REFILL := Vector2(45.0, 90.0)

## Wymiary ekranu monitora (lokalnie: środek, szerokość, wysokość) - do świecenia i kamery.
var screen_center: Vector3 = Vector3(0, 0.3, 0.02)
var screen_size: Vector2 = Vector2(0.6, 0.36)

## peer_id osoby przy komputerze (0 = wolny) i przyjęte zlecenie (id + kto przyjął).
var user_id: int = 0
var accepted_job: String = ""
var accepted_by: int = 0
## Ziarno losowego świata dla przyjętego zlecenia (losuje host, 0 = brak).
var world_seed: int = 0
## Ilu graczy było w firmie przy przyjęciu zlecenia - od tego zależą wagi mebli
## (JobCatalog.for_crew), takie same u wszystkich.
var crew_size: int = 1
## Ziarno tablicy ofert (losuje host; nowe po każdym zleceniu - też dla kontraktów darkwebu).
var board_seed: int = 0
## Rynek: oferty na tablicy i walka z konkurencją (RivalCatalog). Liczy host, rozsyła całość
## przy każdej zmianie; u klientów czasy tylko odliczają się do wyświetlania.
##   [{id, left: s do przepadnięcia, taken: id firmy, która zabrała ("" = wolna), back: s do
##     nowej oferty w tym miejscu}]
## Czas leci tylko, gdy nie trwa zlecenie (w trakcie roboty i tak jest stara tablica).
var market: Array = []

## Ustawia poziom: brama garażu (musi być zamknięta) i sprawdzanie "czy punkt jest w Siedzibie".
var gate: Door
var inside_check: Callable
## Trwające zlecenie (ustawia poziom po wygenerowaniu miasta).
var session: JobSession

var _glow: StandardMaterial3D
var _screen_ui: ComputerScreen


## Wołane przez poziom po ustawieniu pozycji: strefa na E i świecący ekran.
func setup(size: Vector2, center: Vector3) -> void:
	add_to_group("job_computer")
	screen_size = size
	screen_center = center
	var body := StaticBody3D.new()
	body.name = "UseArea"
	body.collision_layer = Door.INTERACT_LAYER  # widzi go tylko promień E, nie blokuje ruchu
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x + 0.1, size.y + 0.15, 0.2)
	shape.shape = box
	shape.position = center
	body.add_child(shape)
	add_child(body)

	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	quad.mesh = mesh
	quad.position = center + Vector3(0, 0, 0.004)
	_glow = StandardMaterial3D.new()
	_glow.emission_enabled = true
	_glow.albedo_color = Color(0.05, 0.06, 0.1)
	mesh.material = _glow
	add_child(quad)
	_refresh_glow()

	add_to_group("job_computer")
	if multiplayer.is_server():
		board_seed = randi_range(1, 2147483646)
		_server_new_board()
		Net.peer_left.connect(_server_on_peer_left)


# --- Interakcja (Interactor szuka interact/interact_text w rodzicach trafionego ciała) ----

func interact_text() -> String:
	if user_id != 0 and user_id != multiplayer.get_unique_id():
		return "Komputer zajęty (%s)" % Net.get_player_name(user_id)
	return "Sprawdź zlecenia"


func interact() -> void:
	if user_id != 0:
		return  # zajęty (albo już go używamy)
	if multiplayer.is_server():
		_server_request_use(multiplayer.get_unique_id())
	else:
		_rpc_request_use.rpc_id(1)


func request_leave() -> void:
	if multiplayer.is_server():
		_server_leave(multiplayer.get_unique_id())
	else:
		_rpc_request_leave.rpc_id(1)


func is_free_roam() -> bool:
	return accepted_job == FREE_ROAM


func request_free_roam() -> void:
	if multiplayer.is_server():
		_server_free_roam(multiplayer.get_unique_id())
	else:
		_rpc_request_free_roam.rpc_id(1)


## Przyjmij ofertę (przetarg: złóż ofertę - _server_tender).
func request_accept(job_id: String) -> void:
	if multiplayer.is_server():
		_server_request_job(multiplayer.get_unique_id(), job_id)
	else:
		_rpc_request_accept.rpc_id(1, job_id)


func get_job(job_id: String) -> Dictionary:
	return JobCatalog.get_job(job_id)


## Wolne oferty na tablicy (bez tych, które zabrała konkurencja).
func offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in market:
		if e["taken"] == "":
			var job: Dictionary = JobBoard.get_offer(e["id"])
			if not job.is_empty():
				out.append(job)
	return out


## Wpis rynku dla oferty (left, taken, back) albo {}.
func market_entry(job_id: String) -> Dictionary:
	for e: Dictionary in market:
		if e["id"] == job_id:
			return e
	return {}


## Wyślij stan komputera graczowi, który właśnie wczytał poziom.
func server_send_to(peer_id: int) -> void:
	if not multiplayer.is_server() or peer_id == multiplayer.get_unique_id():
		return
	_rpc_set_state.rpc_id(peer_id, user_id, accepted_job, accepted_by, world_seed, board_seed, crew_size)
	_rpc_market.rpc_id(peer_id, market)


func _process(delta: float) -> void:
	if accepted_job != "" or market.is_empty() or Company.day_over():
		return  # w trakcie zlecenia i po robocie giełda stoi
	for e: Dictionary in market:
		if e["taken"] == "":
			e["left"] = maxf(0.0, float(e["left"]) - delta)
		else:
			e["back"] = maxf(0.0, float(e["back"]) - delta)
	if not multiplayer.is_server():
		return
	var changed: bool = false
	for i in market.size():
		var e: Dictionary = market[i]
		if e["taken"] == "" and float(e["left"]) <= 0.0:
			var job: Dictionary = JobBoard.get_offer(e["id"])
			var rival: String = String(job.get("rival", RivalCatalog.RIVALS[0]["id"]))
			_server_take(i, rival)
			_server_notice("%s zgarnęła zlecenie „%s”. Za wolno!" % [RivalCatalog.display_name(rival),
					job.get("title", "przeprowadzka")], "CartoonRed")
			changed = true
		elif e["taken"] != "" and float(e["back"]) <= 0.0:
			market[i] = _entry("b%d_0" % randi_range(1, 2147483646))
			changed = true
	if changed:
		_server_broadcast_market()


func _entry(job_id: String) -> Dictionary:
	var job: Dictionary = JobBoard.get_offer(job_id)
	var left: float = float(job.get("offer_time", JobBoard.OFFER_TIME.y))
	if Company.rival_value(String(job.get("rival", "")), "slow") > 0:
		left *= SabotageCatalog.SLOW_MULT  # przebite opony - konkurencja nie nadąża
	return {"id": job_id, "left": left, "taken": "", "back": 0.0}


## Host: konkurencja ma przebite opony - jej oferty, które już wiszą na giełdzie, też czekają dłużej.
func server_slow_rival(rival_id: String) -> void:
	if not multiplayer.is_server():
		return
	for e: Dictionary in market:
		if e["taken"] == "" and String(JobBoard.get_offer(e["id"]).get("rival", "")) == rival_id:
			e["left"] = float(e["left"]) * SabotageCatalog.SLOW_MULT
	_server_broadcast_market()


## Host (odwet konkurencji): firma podkupuje klienta - zabiera losową wolną ofertę z giełdy.
## false = nie było czego zabrać (albo trwa zlecenie).
func server_rival_steal(rival_id: String) -> bool:
	if not multiplayer.is_server() or accepted_job != "":
		return false
	var free: Array[int] = []
	for i in market.size():
		if market[i]["taken"] == "":
			free.append(i)
	if free.is_empty():
		return false
	var i: int = free[randi() % free.size()]
	var job: Dictionary = JobBoard.get_offer(market[i]["id"])
	_server_take(i, rival_id)
	_server_notice("%s podkupiła wam klienta: „%s”. Zemsta za sabotaż?" % [RivalCatalog.display_name(rival_id),
			job.get("title", "przeprowadzka")], "CartoonRed")
	_server_broadcast_market()
	return true


## Host: nowa tablica (board_seed) - wszystkie oferty od nowa.
func _server_new_board() -> void:
	market.clear()
	for job: Dictionary in JobBoard.generate(board_seed):
		market.append(_entry(job["id"]))
	_server_broadcast_market()


## Host: oferta przechodzi do konkurencji; za chwilę w jej miejsce wpadnie nowa.
func _server_take(index: int, rival: String) -> void:
	var e: Dictionary = market[index]
	e["taken"] = rival
	e["left"] = 0.0
	e["back"] = randf_range(MARKET_REFILL.x, MARKET_REFILL.y)
	Company.server_rival_took(rival)


func _server_broadcast_market() -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_market(market)
	else:
		_rpc_market.rpc(market)


@rpc("authority", "call_local", "reliable")
func _rpc_market(entries: Array) -> void:
	if not multiplayer.is_server():
		market = entries.duplicate(true)
	state_changed.emit()


func _server_notice(text: String, style: String) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_notice(text, style)
	else:
		_rpc_notice.rpc(text, style)


@rpc("authority", "call_local", "reliable")
func _rpc_notice(text: String, style: String) -> void:
	get_tree().call_group("hud", "show_alert", text, style)
	market_notice.emit(text, style)


## Host: przetarg - klient wybiera między nami a konkurencją (szansa z różnicy ocen).
func _server_tender(peer_id: int, job_id: String) -> void:
	if user_id != peer_id or accepted_job != "":
		return
	var index: int = -1
	for i in market.size():
		if market[i]["id"] == job_id and market[i]["taken"] == "":
			index = i
	var job: Dictionary = JobBoard.get_offer(job_id)
	if index < 0 or not job.get("tender", false):
		return
	var rival: String = String(job.get("rival", ""))
	var theirs: float = float(Company.rival_state(rival)["rep"])
	var ours: float = Company.rating()
	var won: bool = randf() < RivalCatalog.tender_chance(ours, theirs)
	var score: String = "wasze %s★ vs %s★" % [RivalCatalog.fmt(ours), RivalCatalog.fmt(theirs)]
	if Company.rival_value(rival, "fix") > 0:
		won = true  # telefon do skarbówki: konkurencja nie złożyła oferty
		score = "%s ma kontrolę skarbową" % RivalCatalog.display_name(rival)
		Company.server_use_fix(rival)
	if won:
		_server_notice("Przetarg wygrany! Klient wybrał was (%s)." % score, "CartoonGreen")
		_server_accept(peer_id, job_id)
	else:
		_server_take(index, rival)
		_server_notice("Przetarg przegrany - klient wybrał %s (%s)." % [RivalCatalog.display_name(rival), score],
				"CartoonRed")
		_server_broadcast_market()


func request_finish() -> void:
	if multiplayer.is_server():
		_server_finish(multiplayer.get_unique_id())
	else:
		_rpc_request_finish.rpc_id(1)


## Pusty tekst = można zakończyć; inaczej powód, dla którego jeszcze nie.
func finish_blocker() -> String:
	if accepted_job == "":
		return "Brak przyjętego zlecenia"
	if gate != null and gate.is_open:
		return "Zamknij bramę garażu"
	var outside: PackedStringArray = []
	for id: int in Net.players:
		var p := Net.players[id] as Player
		if p != null and is_instance_valid(p) and inside_check.is_valid() and not inside_check.call(p.global_position):
			outside.append(Net.get_player_name(id))
	if not outside.is_empty():
		return "Wszyscy muszą być w Siedzibie (brakuje: %s)" % ", ".join(outside)
	return ""


## Pozycja i kierunek kamery "przed ekranem" (w świecie).
func view_transform() -> Transform3D:
	var center: Vector3 = to_global(screen_center)
	var normal: Vector3 = global_basis.z.normalized()
	var distance: float = screen_size.y * 0.5 / tan(deg_to_rad(36.0)) * 1.08  # ekran wypełnia kadr
	var t := Transform3D(Basis.IDENTITY, center + normal * distance)
	return t.looking_at(center, Vector3.UP)


# --- RPC (host) -------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_use() -> void:
	if multiplayer.is_server():
		_server_request_use(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_leave() -> void:
	if multiplayer.is_server():
		_server_leave(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_finish() -> void:
	if multiplayer.is_server():
		_server_finish(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_free_roam() -> void:
	if multiplayer.is_server():
		_server_free_roam(multiplayer.get_remote_sender_id())


func _server_free_roam(peer_id: int) -> void:
	if user_id == peer_id and accepted_job == "":
		_broadcast(user_id, FREE_ROAM, peer_id, randi_range(1, 2147483646))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_accept(job_id: String) -> void:
	if multiplayer.is_server():
		_server_request_job(multiplayer.get_remote_sender_id(), job_id)


func _server_request_job(peer_id: int, job_id: String) -> void:
	if Company.day_over() or Company.bankrupt:
		return
	if JobBoard.get_offer(job_id).get("tender", false):
		_server_tender(peer_id, job_id)
	else:
		_server_accept(peer_id, job_id)


func _server_request_use(peer_id: int) -> void:
	if user_id == 0:
		_broadcast(peer_id, accepted_job, accepted_by, world_seed)


func _server_leave(peer_id: int) -> void:
	if user_id == peer_id:
		_broadcast(0, accepted_job, accepted_by, world_seed)


## Rozliczenie u wszystkich, potem czyszczenie stanu (poziom usuwa miasto).
func _server_finish(peer_id: int) -> void:
	if user_id != peer_id or finish_blocker() != "":
		return
	if is_free_roam():
		# Bez rozliczenia i podsumowania: tylko zamykamy ekran i czyścimy stan (miasto znika).
		if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			_rpc_free_roam_finished()
		else:
			_rpc_free_roam_finished.rpc()
		_broadcast(0, "", 0, 0)
		return
	# Lepkie ręce: co pojechało do Siedziby / auta / kieszeni i czy klient się doliczył braków
	# (kara wchodzi do wypłaty). Gotówka i fanty do kryjówki - na konto "brudne" firmy.
	var loot: LootTracker = session.loot_tracker() if session != null and is_instance_valid(session) else null
	if loot != null:
		var outcome: Dictionary = loot.server_settle(session.client_state(), func(p: Vector3) -> bool:
			return WorldGenerator.HQ_RECT.grow(1.0).has_point(Vector2(p.x, p.z)))
		Company.server_add_loot(outcome)
	var result: Dictionary = session.result() if session != null and is_instance_valid(session) \
			else JobCatalog.compute_result(get_job(accepted_job), {}, 0, 1.0)
	Company.server_add_money(int(result.get("total_pay", 0)),  # wypłata na konto firmy
			"Zlecenie: %s" % result.get("title", "przeprowadzka"))
	Company.server_count_job()
	Company.server_restock()  # nowy towar na regale ze sprzętem
	# Nagrody "po imprezie": host zbiera statystyki i rozsyła przydział (dochodzi po podsumowaniu).
	var credit: Dictionary = session.credit_by_peer() if session != null and is_instance_valid(session) else {}
	# Opinia klienta: fakty ze zlecenia teraz (miasto zaraz zniknie), tekst - gdy host ma już
	# statystyki wszystkich graczy (piwo, potrącenia, dzwony...).
	var review_ctx: Dictionary = _review_context(result)
	AwardTracker.results_ready.connect(func() -> void: _server_review(review_ctx), CONNECT_ONE_SHOT)
	AwardTracker.server_finish({"delivered": credit.get("delivered", {}), "placed": credit.get("placed", {}),
			"late": result.get("late", false), "total_pay": int(result.get("total_pay", 0))})
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_job_finished(result)
	else:
		_rpc_job_finished.rpc(result)
	board_seed = randi_range(1, 2147483646)  # nowe oferty
	_broadcast(0, "", 0, 0)
	_server_new_board()


## Host: co działo się na zleceniu (ReviewWriter) - póki zlecenie i miasto jeszcze istnieją.
func _review_context(result: Dictionary) -> Dictionary:
	var live: bool = session != null and is_instance_valid(session)
	var ctx: Dictionary = {"job": session.job if live else get_job(accepted_job), "result": result,
			"time_left": session.time_left if live else 0.0, "events": session.events.duplicate() if live else {},
			"client": session.client_state() if live else {}}
	var damage: int = 0
	var per_item: Dictionary = {}
	var stolen: Array = []
	for r: Dictionary in Ledger.records:
		if int(r["peer"]) == Ledger.THIEF:
			stolen.append(r["item"])
			continue
		damage += int(r["loss"])
		per_item[r["item"]] = int(per_item.get(r["item"], 0)) + int(r["loss"])
	var worst: String = ""
	for item: String in per_item:
		if worst == "" or int(per_item[item]) > int(per_item[worst]):
			worst = item
	var destroyed: Array = []
	if live:
		var left_stolen: Array = stolen.duplicate()
		for st: Dictionary in session.item_states():
			if st["destroyed"]:
				if st["name"] in left_stolen:
					left_stolen.erase(st["name"])  # ukradziony, nie rozbity
				else:
					destroyed.append(st["name"])
	ctx["damage"] = damage
	ctx["worst"] = worst
	ctx["stolen"] = stolen
	ctx["destroyed"] = destroyed
	ctx["theft"] = result.get("theft", {})  # lepkie ręce (LootTracker.outcome)
	return ctx


## Host: opinia klienta (statystyki ekipy zsumowane) - zapis w firmie i u wszystkich.
func _server_review(ctx: Dictionary) -> void:
	var sum: Dictionary = {}
	for peer in (AwardTracker.results.get("stats", {}) as Dictionary).values():
		for key: String in peer:
			var v: float = float(peer[key])
			sum[key] = maxf(float(sum.get(key, 0.0)), v) if key == "throw_dist" else float(sum.get(key, 0.0)) + v
	ctx["stats"] = sum
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	Company.server_add_review(ReviewWriter.write(ctx, rng))


@rpc("authority", "call_local", "reliable")
func _rpc_job_finished(result: Dictionary) -> void:
	if _screen_ui != null:
		_screen_ui.close()
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null:
		me.grabber.release()  # rzeczy ze zlecenia zaraz znikną razem z miastem
	var summary := SummaryScreen.new()
	summary.data = result
	var scene: Node = get_tree().current_scene
	(scene if scene != null else get_tree().root).add_child(summary)
	job_finished.emit(result)


@rpc("authority", "call_local", "reliable")
func _rpc_free_roam_finished() -> void:
	if _screen_ui != null:
		_screen_ui.close()
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null:
		me.grabber.release()  # rzecz z miasta zaraz zniknie


func _server_accept(peer_id: int, job_id: String) -> void:
	var on_board: bool = offers().any(func(o: Dictionary) -> bool: return o["id"] == job_id)
	if user_id == peer_id and accepted_job == "" and on_board:
		crew_size = maxi(1, Net.players.size())
		_broadcast(user_id, job_id, peer_id, randi_range(1, 2147483646))


func _server_on_peer_left(peer_id: int) -> void:
	_server_leave(peer_id)


func _broadcast(user: int, job: String, by: int, new_seed: int) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_set_state(user, job, by, new_seed, board_seed, crew_size)
	else:
		_rpc_set_state.rpc(user, job, by, new_seed, board_seed, crew_size)


@rpc("authority", "call_local", "reliable")
func _rpc_set_state(user: int, job: String, by: int, new_seed: int, board: int, crew: int = 1) -> void:
	board_seed = board
	crew_size = crew
	var was_me: bool = user_id == multiplayer.get_unique_id()
	if job != "" and job != FREE_ROAM and accepted_job == "":
		Ledger.reset()  # nowe zlecenie - szkody liczone od zera
		AwardTracker.reset()  # i statystyki do nagród
	user_id = user
	accepted_job = job
	accepted_by = by
	world_seed = new_seed
	var is_me: bool = user_id != 0 and user_id == multiplayer.get_unique_id()
	if is_me and not was_me:
		_open_screen()
	_refresh_glow()
	state_changed.emit()


# --- Ekran ------------------------------------------------------------------------------

## Zamyka ekran u gracza, który siedzi przy komputerze (koniec dnia, bankructwo, spłacony kredyt).
func close_screen() -> void:
	if _screen_ui != null:
		_screen_ui.close()


func _open_screen() -> void:
	var player: Player = Net.get_player(multiplayer.get_unique_id())
	if player == null or _screen_ui != null:
		request_leave()
		return
	_screen_ui = ComputerScreen.new()
	_screen_ui.computer = self
	_screen_ui.player = player
	_screen_ui.closed.connect(func() -> void:
		_screen_ui = null
		request_leave())
	get_parent().add_child(_screen_ui)  # do poziomu - znika razem z nim przy zmianie sceny


func _refresh_glow() -> void:
	if _glow == null:
		return
	var busy: bool = user_id != 0
	# Włączony: kolor tła aplikacji (przejazd kamery płynnie przechodzi w ekran), wyłączony: ciemny.
	_glow.emission = Color(0.2, 0.16, 0.32) if busy else Color(0.06, 0.07, 0.12)
	_glow.emission_energy_multiplier = 1.0 if busy else 0.5
