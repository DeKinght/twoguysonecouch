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

## Oferty na cały dzień losuje JobBoard z `board_seed` (host losuje ziarno co rano, trzyma je w zapisie firmy
## i rozsyła ze stanem komputera). Zasady wypłaty: JobCatalog.
## Pętla: Przyjmij -> miasto się generuje -> meble z domu klienta do pustego domu ->
## powrót do Siedziby -> "Zakończ zlecenie" (zamknięta brama, wszyscy w środku) -> rozliczenie,
## miasto znika, można przyjąć następne.

## Wolna jazda ("uruchom bez zlecenia"): w accepted_job zamiast id zlecenia. Miasto się generuje,
## brama się otwiera, ale nie ma domu klienta, mebli ani wypłaty. Kończy się tak jak zlecenie:
## przy komputerze, w Siedzibie, z zamkniętą bramą.
const FREE_ROAM: String = "free_roam"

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
## Ziarno tablicy ofert (losuje host; nowe każdego dnia - też dla kontraktów darkwebu).
var board_seed: int = 0
## Rynek: oferty na dziś i walka z konkurencją (RivalCatalog). Liczy host, rozsyła całość przy każdej zmianie.
##   [{id, left: po ilu naszych zleceniach zabierze ją konkurencja, taken: id firmy, która zabrała ("" = nikt),
##     done: czy już zrobiona, pay: ile za nią dostaliśmy}]
var market: Array = []

## Ustawia poziom: brama garażu (musi być zamknięta) i sprawdzanie "czy punkt jest w Siedzibie".
var gate: Door
var front_door: Door   ## drzwi biura na podwórko: zasady jak przy bramie
var inside_check: Callable
## Trwające zlecenie (ustawia poziom po wygenerowaniu miasta).
var session: JobSession
## Trwające włamanie (zamiast session).
var heist: HeistSession

var _glow: StandardMaterial3D
var _screen_ui: ComputerScreen       ## otwarty ekran (null = nikt u nas nie siedzi)
var _desks: Array[ComputerScreen] = [null, null]     ## te same ekrany, zbudowane raz i uśpione między siadaniami (drugi: dla drugiego gracza na podzielonym ekranie)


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
		_server_sync_board()
		Company.changed.connect(_server_sync_board)
		Net.peer_left.connect(_server_on_peer_left)


# --- Interakcja (Interactor szuka interact/interact_text w rodzicach trafionego ciała) ----

func interact_text() -> String:
	if user_id != 0 and user_id != multiplayer.get_unique_id():
		return "Computer in use (%s)" % Net.get_player_name(user_id)
	return "Check the jobs"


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


func is_heist() -> bool:
	return HeistCatalog.is_heist(accepted_job)


## Pusty tekst = nocną robotę można przyjąć; inaczej powód na przycisk (Darkweb).
func heist_blocker(job: Dictionary) -> String:
	if accepted_job != "":
		return "One job at a time"
	if Company.creative:
		return ""
	if Company.app_lock("darkweb") != "":
		return Company.app_lock("darkweb")
	if Company.night_done:
		return "You've made enough noise for today. Get some sleep"
	if Company.heist_rep < int(job.get("rep", 0)):
		return "Not enough trust"
	return ""


func request_heist(job_id: String) -> void:
	if multiplayer.is_server():
		_server_heist(multiplayer.get_unique_id(), job_id)
	else:
		_rpc_request_heist.rpc_id(1, job_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_heist(job_id: String) -> void:
	if multiplayer.is_server():
		_server_heist(multiplayer.get_remote_sender_id(), job_id)


func _server_heist(peer_id: int, job_id: String) -> void:
	var job: Dictionary = HeistCatalog.get_job(job_id)
	if user_id != peer_id or Company.bankrupt or job.is_empty() or heist_blocker(job) != "" or not HeistCatalog.contracts(maxi(1, board_seed)).any(func(j: Dictionary) -> bool: return j["id"] == job_id):
		return
	crew_size = maxi(1, Net.players.size())
	_broadcast(user_id, job_id, peer_id, randi_range(1, 2147483646))


## Host: koniec nocy (z komputera albo z komisariatu).
func server_heist_over(busted: bool) -> void:
	if not multiplayer.is_server() or heist == null or not is_instance_valid(heist):
		return
	if busted:
		for peer: int in Net.players:
			heist._send("_rpc_cuff", [peer, false])
		_send_home()
	var result: Dictionary = heist.server_settle(busted)
	Company.server_end_night()
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_job_finished(result)
	else:
		_rpc_job_finished.rpc(result)
	_broadcast(0, "", 0, 0)


func _send_home() -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_home()
	else:
		_rpc_home.rpc()


## Każdy wraca przed komputer (noc na komisariacie skończyła się nad ranem).
@rpc("authority", "call_local", "reliable")
func _rpc_home() -> void:
	Couch.each(func() -> void:
		var me: Player = Net.me(self)
		if me == null:
			return
		var i: int = Net.players.keys().find(multiplayer.get_unique_id())
		me.send_to(global_position + global_basis.z.normalized() * 1.3 + global_basis.x.normalized() * (0.7 * i - 0.5)))


func get_job(job_id: String) -> Dictionary:
	return JobCatalog.get_job(job_id)


## Wolne oferty na tablicy (bez zrobionych i tych, które zabrała konkurencja).
func offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in market:
		if _is_free(e):
			var job: Dictionary = JobBoard.get_offer(e["id"])
			if not job.is_empty():
				out.append(job)
	return out


static func _is_free(entry: Dictionary) -> bool:
	return entry["taken"] == "" and not entry["done"]


## Czy poza tą ofertą nie ma już nic, co ekipa mogłaby dziś wziąć (VIP przy za niskiej ocenie albo randze się nie liczy).
func _is_last(index: int) -> bool:
	for i in market.size():
		if i != index and _is_free(market[i]) and Company.offer_blocker(JobBoard.get_offer(market[i]["id"])) == "":
			return false
	return true


## Pusty tekst = ofertę można wziąć (albo złożyć w przetargu); inaczej powód na przycisk.
func offer_blocker(job_id: String) -> String:
	var e: Dictionary = market_entry(job_id)
	if e.is_empty():
		return "Expired"
	if e["done"]:
		return "Done"
	if e["taken"] != "":
		return "Taken"
	if accepted_job != "":
		return "You're in free roam" if is_free_roam() else "You're on a job"
	if Company.day_over():
		return "That's It for Today"
	return Company.offer_blocker(JobBoard.get_offer(job_id))


## Wpis rynku dla oferty (left, taken, done, pay) albo {}. Zlecenie z wybranego budynku (tryb kreatywny) nie wisi na tablicy i jest zawsze wolne.
func market_entry(job_id: String) -> Dictionary:
	if JobBoard.is_test(job_id):
		return {"id": job_id, "left": JobBoard.ALL_DAY, "taken": "", "done": false, "pay": 0} if Company.creative and not JobBoard.get_offer(job_id).is_empty() else {}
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


func _entry(job_id: String) -> Dictionary:
	var job: Dictionary = JobBoard.get_offer(job_id)
	var left: int = int(job.get("wait", JobBoard.ALL_DAY))
	if Company.rival_value(String(job.get("rival", "")), "slow") > 0:
		left += SabotageCatalog.SLOW_WAIT  # przebite opony - konkurencja nie nadąża
	return {"id": job_id, "left": left, "taken": "", "done": false, "pay": 0}


## Host: konkurencja ma przebite opony - jej oferty, które już wiszą na giełdzie, też czekają dłużej.
func server_slow_rival(rival_id: String) -> void:
	if not multiplayer.is_server():
		return
	for e: Dictionary in market:
		if _is_free(e) and String(JobBoard.get_offer(e["id"]).get("rival", "")) == rival_id:
			e["left"] = int(e["left"]) + SabotageCatalog.SLOW_WAIT
	_server_broadcast_market()


## Host (odwet konkurencji): firma podkupuje klienta - zabiera losową wolną ofertę z giełdy (nie pierwszą,
## ona zawsze czeka na ekipę). false = nie było czego zabrać (albo trwa zlecenie).
func server_rival_steal(rival_id: String) -> bool:
	if not multiplayer.is_server() or accepted_job != "":
		return false
	var free: Array[int] = []
	for i in range(1, market.size()):
		if _is_free(market[i]):
			free.append(i)
	if free.is_empty():
		return false
	var i: int = free[randi() % free.size()]
	if _is_last(i):
		return false
	var job: Dictionary = JobBoard.get_offer(market[i]["id"])
	_server_take(i, rival_id)
	_server_notice("%s poached your client: \"%s.\" Payback for the sabotage?" % [RivalCatalog.display_name(rival_id),
			job.get("title", "moving job")], "CartoonRed")
	_server_broadcast_market()
	return true


## Host: tablica z zapisu firmy, a rano (Company.server_sleep czyści ją) całkiem nowa.
func _server_sync_board() -> void:
	if Company.board.is_empty():
		board_seed = randi_range(1, 2147483646)
		market.clear()
		# Ranga jest zamrożona w id ofert na cały dzień, więc awans w południe nie podmienia tablicy.
		var rank: int = Company.rank() if Company.career else JobBoard.ALL
		for job: Dictionary in JobBoard.generate(board_seed, rank, mini(Company.board_rank, rank) if Company.career else rank):
			market.append(_entry(job["id"]))
		Company.board_rank = rank
	elif int(Company.board["seed"]) != board_seed:
		board_seed = int(Company.board["seed"])
		market = (Company.board["market"] as Array).duplicate(true)
	else:
		return
	_broadcast(user_id, accepted_job, accepted_by, world_seed)
	_server_broadcast_market()


## Host: zlecenie rozliczone - zostaje na tablicy jako zrobione, a konkurencja zabiera to, na co przyszła pora.
func _server_after_job(job_id: String, pay: int) -> void:
	if JobBoard.is_test(job_id):
		return                             # spoza tablicy: niczego na niej nie zmienia
	var gone: PackedStringArray = []
	var mine: Dictionary = market_entry(job_id)
	if not mine.is_empty():
		mine["done"] = true
		mine["pay"] = pay
	for i in market.size():
		var e: Dictionary = market[i]
		if _is_free(e):
			e["left"] = int(e["left"]) - 1
			if int(e["left"]) <= 0 and _is_last(i):
				e["left"] = JobBoard.ALL_DAY  # ostatniej, którą ekipa może wziąć, nikt nie zabiera
			elif int(e["left"]) <= 0:
				var job: Dictionary = JobBoard.get_offer(e["id"])
				_server_take(i, String(job["rival"]))
				gone.append("\"%s\" (%s)" % [job["title"], RivalCatalog.display_name(job["rival"])])
	if not gone.is_empty():
		_server_notice("The competition took off the board: %s" % ", ".join(gone), "CartoonRed")
	_server_broadcast_market()


## Host: oferta przechodzi do konkurencji.
func _server_take(index: int, rival: String) -> void:
	var e: Dictionary = market[index]
	e["taken"] = rival
	e["left"] = 0
	Company.server_rival_took(rival)


func _server_broadcast_market() -> void:
	Company.server_save_board({"seed": board_seed, "market": market})
	WorldGenerator.tell_crew(self, &"_rpc_market", [market])


@rpc("authority", "call_local", "reliable")
func _rpc_market(entries: Array) -> void:
	if not multiplayer.is_server():
		market = entries.duplicate(true)
	state_changed.emit()


func _server_notice(text: String, style: String) -> void:
	WorldGenerator.tell_crew(self, &"_rpc_notice", [text, style])


@rpc("authority", "call_local", "reliable")
func _rpc_notice(text: String, style: String) -> void:
	get_tree().call_group("hud", "tell", text, style)
	market_notice.emit(text, style)


## Host: przetarg - klient wybiera między nami a konkurencją (szansa z różnicy ocen, w trybie kreatywnym zawsze nas).
func _server_tender(peer_id: int, job_id: String) -> void:
	if user_id != peer_id or accepted_job != "":
		return
	var index: int = -1
	for i in market.size():
		if market[i]["id"] == job_id and _is_free(market[i]):
			index = i
	var job: Dictionary = JobBoard.get_offer(job_id)
	if index < 0 or not job.get("tender", false):
		return
	var rival: String = String(job.get("rival", ""))
	var theirs: float = float(Company.rival_state(rival)["rep"])
	var ours: float = Company.rating()
	var won: bool = Company.creative or randf() < RivalCatalog.tender_chance(ours, theirs)
	var score: String = "your %s★ vs %s★" % [RivalCatalog.fmt(ours), RivalCatalog.fmt(theirs)]
	if Company.rival_value(rival, "fix") > 0:
		won = true  # telefon do skarbówki: konkurencja nie złożyła oferty
		score = "%s is being audited" % RivalCatalog.display_name(rival)
		Company.server_use_fix(rival)
	if won:
		_server_notice("You won the bid! The client picked you (%s)." % score, "CartoonGreen")
		_server_accept(peer_id, job_id)
	else:
		_server_take(index, rival)
		_server_notice("You lost the bid. The client picked %s (%s)." % [RivalCatalog.display_name(rival), score],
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
		return "No job accepted"
	if gate != null and gate.is_open:
		return "Close the garage gate"
	if front_door != null and front_door.is_open:
		return "Close the office door to the yard"
	var outside: PackedStringArray = outside_names()
	if not outside.is_empty():
		return "Everybody has to be at HQ (missing: %s)" % ", ".join(outside)
	return ""


## Kto jest jeszcze poza Siedzibą.
func outside_names() -> PackedStringArray:
	var outside: PackedStringArray = []
	for id: int in Net.players:
		var p := Net.players[id] as Player
		if p != null and is_instance_valid(p) and inside_check.is_valid() and not inside_check.call(p.global_position):
			outside.append(Net.get_player_name(id))
	return outside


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
	if Company.bankrupt or offer_blocker(job_id) != "":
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
	if is_heist():
		server_heist_over(false)
		return
	# Co konkurencja ma jeszcze w swoim busie, przepadło (przed rozliczeniem - to strata).
	if session != null and is_instance_valid(session) and session.rivals() != null:
		session.rivals().server_settle()
	# Lepkie ręce: co pojechało do Siedziby / auta / kieszeni i czy klient się doliczył braków
	# (kara wchodzi do wypłaty). Gotówka i fanty do kryjówki - na konto "brudne" firmy.
	var loot: LootTracker = session.loot_tracker() if session != null and is_instance_valid(session) else null
	if loot != null:
		var outcome: Dictionary = loot.server_settle(session.client_state(), func(p: Vector3) -> bool:
			return WorldGenerator.HQ_RECT.grow(1.0).has_point(Vector2(p.x, p.z)))
		Company.server_add_loot(outcome)
	var result: Dictionary = session.result() if session != null and is_instance_valid(session) \
			else JobCatalog.compute_result(get_job(accepted_job), {}, 0, 1.0)
	_server_ride(result)
	Company.server_add_money(int(result.get("total_pay", 0)),  # wypłata na konto firmy
			"Job: %s" % result.get("title", "moving job"))
	Company.server_count_job()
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
	var job_id: String = accepted_job
	_broadcast(0, "", 0, 0)
	_server_after_job(job_id, int(result.get("total_pay", 0)))


## Plansza trasy (DriveStyle) do podsumowania i rekordy firmy: result["ride"] + "new" = pobite rekordy.
func _server_ride(result: Dictionary) -> void:
	var drive: DriveStyle = session.drive() if session != null and is_instance_valid(session) else null
	if drive == null or float(drive.record["way"]) < 150.0:
		return
	var ride: Dictionary = drive.stats()
	ride["pace"] = float(ride["way"]) / maxf(float(ride["time"]), 1.0) * 3.6
	ride["whole"] = clampf(1.0 - Ledger.total_lost() / maxf(JobCatalog.cargo_value(session.job), 1.0), 0.0, 1.0)
	var best: Dictionary = (Company.extras.get("ride", {}) as Dictionary).duplicate()
	var fresh: Array[String] = []
	for key: String in DriveStyle.RECORDS:
		if float(ride[key]) > float(best.get(key, 0.0)) and float(ride[key]) >= float(DriveStyle.RECORDS[key]):
			if best.has(key):
				fresh.append(key)      # pierwszy przejazd ustala poprzeczkę, nie bije rekordu
			best[key] = ride[key]
	ride["new"] = fresh
	Company.extras["ride"] = best
	result["ride"] = ride


## Host: co działo się na zleceniu (ReviewWriter) - póki zlecenie i miasto jeszcze istnieją.
func _review_context(result: Dictionary) -> Dictionary:
	var live: bool = session != null and is_instance_valid(session)
	var ctx: Dictionary = {"job": session.job if live else get_job(accepted_job), "result": result,
			"time_left": session.time_left if live else 0.0, "events": session.events.duplicate() if live else {},
			"client": session.client_state() if live else {}}
	var damage: int = 0
	var per_item: Dictionary = {}
	var stolen: Array = []
	var rivals_took: Array = []
	for r: Dictionary in Ledger.records:
		if int(r["peer"]) == Ledger.THIEF:
			stolen.append(r["item"])
			continue
		if int(r["peer"]) == Ledger.RIVAL:
			rivals_took.append(r["item"])
			continue
		damage += int(r["loss"])
		per_item[r["item"]] = int(per_item.get(r["item"], 0)) + int(r["loss"])
	var worst: String = ""
	for item: String in per_item:
		if worst == "" or int(per_item[item]) > int(per_item[worst]):
			worst = item
	var destroyed: Array = []
	if live:
		var left_stolen: Array = stolen + rivals_took
		for st: Dictionary in session.item_states():
			if st["destroyed"]:
				if st["name"] in left_stolen:
					left_stolen.erase(st["name"])  # ukradziony, nie rozbity
				else:
					destroyed.append(st["name"])
	ctx["damage"] = damage
	ctx["worst"] = worst
	ctx["stolen"] = stolen
	ctx["rivals_took"] = rivals_took
	ctx["rival_firm"] = session.rivals().firm_name() if live and session.rivals() != null else ""
	ctx["destroyed"] = destroyed
	ctx["theft"] = result.get("theft", {})  # lepkie ręce (LootTracker.outcome)
	var dares: Dictionary = session.stunts().stats() if live and session.stunts() != null else {}
	ctx["dares"] = int(dares.get("dares", 0))
	ctx["dares_of"] = int(dares.get("of", 0))
	ctx["fast"] = live and session.stunts() != null and "fast" in session.stunts().dares and session.stunts().is_done("fast")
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
	Company.server_add_review(ReviewWriter.write(ctx, rng), ctx)


@rpc("authority", "call_local", "reliable")
func _rpc_job_finished(result: Dictionary) -> void:
	close_screen()
	_let_go()
	var summary := SummaryScreen.new()
	summary.data = result
	var scene: Node = get_tree().current_scene
	(scene if scene != null else get_tree().root).add_child(summary)
	job_finished.emit(result)


@rpc("authority", "call_local", "reliable")
func _rpc_free_roam_finished() -> void:
	close_screen()
	_let_go()


## Każdy przy tym ekranie puszcza to, co niesie: rzeczy ze zlecenia i z ulicy zaraz znikną razem z miastem.
func _let_go() -> void:
	Couch.each(func() -> void:
		var me: Player = Net.me(self)
		if me != null:
			me.grabber.release())


func _server_accept(peer_id: int, job_id: String) -> void:
	var on_board: bool = offers().any(func(o: Dictionary) -> bool: return o["id"] == job_id) or JobBoard.is_test(job_id) and not market_entry(job_id).is_empty()
	if user_id == peer_id and accepted_job == "" and on_board:
		crew_size = maxi(1, Net.players.size())
		_broadcast(user_id, job_id, peer_id, randi_range(1, 2147483646))


func _server_on_peer_left(peer_id: int) -> void:
	_server_leave(peer_id)


func _broadcast(user: int, job: String, by: int, new_seed: int) -> void:
	WorldGenerator.tell_crew(self, &"_rpc_set_state", [user, job, by, new_seed, board_seed, crew_size])


@rpc("authority", "call_local", "reliable")
func _rpc_set_state(user: int, job: String, by: int, new_seed: int, board: int, crew: int = 1) -> void:
	board_seed = board
	crew_size = crew
	var was: int = user_id
	if job != "" and job != FREE_ROAM and accepted_job == "":
		Ledger.reset()  # nowe zlecenie - szkody liczone od zera
		AwardTracker.reset()  # i statystyki do nagród
	user_id = user
	accepted_job = job
	accepted_by = by
	world_seed = new_seed
	if user_id != 0 and user_id != was and Net.mine(user_id):
		Couch.as_peer(user_id, _open_screen)
	_refresh_glow()
	state_changed.emit()


# --- Ekran ------------------------------------------------------------------------------

## Zamyka ekran u gracza, który siedzi przy komputerze (koniec dnia, bankructwo, spłacony kredyt).
func close_screen() -> void:
	if _screen_ui != null:
		Couch.as_owner(_screen_ui, _screen_ui.close)


func _open_screen() -> void:
	var player: Player = Net.me(self)
	if player == null or _screen_ui != null:
		request_leave()
		return
	_make_desk()
	_screen_ui = _desks[Couch.slot()]
	_screen_ui.sit(player)


func _make_desk() -> void:
	var i: int = Couch.slot()
	if _desks[i] != null:
		return
	_desks[i] = ComputerScreen.new()
	_desks[i].computer = self
	_desks[i].closed.connect(func() -> void:
		_screen_ui = null
		request_leave())
	(get_parent() if i == 0 else Couch.view).add_child(_desks[i])  # do poziomu - znika razem z nim przy zmianie sceny


## Pod ekranem wczytywania (Net): buduje komputer zawczasu, żeby pierwsze siadanie nie zacinało gry.
func prepare() -> void:
	if _desks[0] != null or DisplayServer.get_name() == "headless":
		return
	_make_desk()
	await _desks[0].prepare()


func _refresh_glow() -> void:
	if _glow == null:
		return
	var busy: bool = user_id != 0
	# Włączony: kolor tła aplikacji (przejazd kamery płynnie przechodzi w ekran), wyłączony: ciemny.
	_glow.emission = Color(0.2, 0.16, 0.32) if busy else Color(0.06, 0.07, 0.12)
	_glow.emission_energy_multiplier = 1.0 if busy else 0.5
