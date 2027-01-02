extends Node
## Autoload "AwardTracker": statystyki graczy na zmianie - z nich ekran podsumowania
## przydziela nagrody "po imprezie" (definicje i przydział: AwardCatalog).
##
## SKĄD BIORĄ SIĘ STATYSTYKI:
##  - u WŁAŚCICIELA postaci (local_add): liczone w jego Player/Emotes, trzymane lokalnie i wysyłane
##    hostowi RAZ, na koniec zlecenia (server_finish prosi o nie wszystkich).
##      knockdowns (gleby, bez "padnij" na żądanie), down_time [s] (leżenie), wall_hits (wbiegnięcie
##      w ścianę / auto), head_jumps (skoki na głowę kumpla), emote_beer, emote_smoke (i inne
##      emote_<id>), emote_time [s], idle_time [s] (puste ręce, pieszo), drag_time [s] (ciągnie
##      leżącego), dragged_time [s] (ciągnięty), driver_time [s], passenger_time [s],
##      sprint_dist [m];
##  - u właściciela, ale o INNYM graczu (report - od razu RPC do hosta): stomped (ktoś skoczył
##    mu na głowę);
##  - na HOŚCIE (server_add / server_max - fizyka przedmiotów i aut jest u hosta):
##      kg_carried, kg_solo (Grabbable), partner_drops (puścił wspólny mebel, kumpel go nie
##      utrzyma), throw_dist [m], destroyed, van_crashes, drift_time [s], run_over (potrącony przez
##      auto / busa), shoves (popchnięcia B);
##  - przy rozliczeniu (host, server_finish): damage [zł] (Ledger), delivered, placed (JobSession -
##    ostatni trzymający przedmiot), wyliczane: trampoline (head_jumps + stomped), ninja (0 gleb,
##    0 szkód, min. 1 dowieziona).
##
## Cykl: reset() przy przyjęciu zlecenia (JobComputer, razem z Ledger.reset) -> liczenie ->
## server_finish(context) przed podsumowaniem -> host zbiera statystyki od klientów (czeka
## najwyżej SUBMIT_TIMEOUT), losuje remisy, przydziela nagrody i rozsyła wszystkim komplet
## (statystyki + nagrody + imiona) -> sygnał results_ready -> SummaryScreen pokazuje karty.

signal results_ready

## Ile host czeka na statystyki od klientów [s] (potem liczy bez spóźnialskich).
const SUBMIT_TIMEOUT: float = 1.5

## Czy zlecenie trwa (liczymy). Po server_finish - nie (gra toczy się dalej, ale się nie liczy).
var active: bool = false
## Statystyki własnej postaci (u każdego gracza): stat -> wartość.
var local: Dictionary = {}
## Tylko host: peer_id -> {stat: wartość}.
var server_stats: Dictionary = {}
## Wynik (u wszystkich, po rozesłaniu): {stats: {peer: {...}}, awards: [{peer, id, value}],
## team: [id], names: {peer: imię}}.
var results: Dictionary = {}
var has_results: bool = false

# Host: czekanie na statystyki klientów.
var _pending: Dictionary = {}
var _context: Dictionary = {}
var _finish_token: int = 0
var _collecting: bool = false


func reset() -> void:
	active = true
	local.clear()
	server_stats.clear()
	results = {}
	has_results = false
	_pending.clear()
	_collecting = false
	_finish_token += 1


# --- Zbieranie ---------------------------------------------------------------------------

## U właściciela postaci: dopisuje do własnych statystyk (wysyłane hostowi na koniec).
func local_add(stat: String, amount: float = 1.0) -> void:
	if not active:
		return
	var mine: Dictionary = _stats_of(2) if Couch.who == Couch.TWO else local      # drugi gracz przy tym samym ekranie
	mine[stat] = float(mine.get(stat, 0.0)) + amount


## U dowolnego gracza: zdarzenie dotyczące gracza peer_id - od razu do hosta.
func report(peer_id: int, stat: String, amount: float = 1.0) -> void:
	if not active:
		return
	if multiplayer.is_server():
		server_add(peer_id, stat, amount)
	else:
		_rpc_report.rpc_id(1, peer_id, stat, amount)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_report(peer_id: int, stat: String, amount: float) -> void:
	if multiplayer.is_server():
		server_add(peer_id, stat, clampf(amount, -1000.0, 1000.0))


## Tylko host: dopisuje graczowi peer_id (0 = nikt - pomijamy).
func server_add(peer_id: int, stat: String, amount: float = 1.0) -> void:
	if not active or peer_id <= 0 or not multiplayer.is_server():
		return
	var s: Dictionary = _stats_of(peer_id)
	s[stat] = float(s.get(stat, 0.0)) + amount


## Tylko host: zapamiętuje rekord (np. najdalszy rzut).
func server_max(peer_id: int, stat: String, value: float) -> void:
	if not active or peer_id <= 0 or not multiplayer.is_server():
		return
	var s: Dictionary = _stats_of(peer_id)
	s[stat] = maxf(float(s.get(stat, 0.0)), value)


func _stats_of(peer_id: int) -> Dictionary:
	if not server_stats.has(peer_id):
		server_stats[peer_id] = {}
	return server_stats[peer_id]


# --- Rozliczenie ---------------------------------------------------------------------------

## Tylko host, tuż przed rozesłaniem podsumowania. context:
##   delivered, placed: {peer: liczba} (JobSession.credit_by_peer), late: bool, total_pay: int.
func server_finish(context: Dictionary) -> void:
	if not multiplayer.is_server() or _collecting:
		return
	_context = context
	_collecting = true
	_merge(multiplayer.get_unique_id(), local)
	active = false
	_pending.clear()
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer or Couch.split()):
		for id: int in multiplayer.get_peers():
			_pending[id] = true
	if _pending.is_empty():
		_complete()
		return
	_rpc_request_locals.rpc()
	_finish_token += 1
	var token: int = _finish_token
	get_tree().create_timer(SUBMIT_TIMEOUT).timeout.connect(func() -> void:
		if token == _finish_token and _collecting:
			_complete())


@rpc("authority", "call_remote", "reliable")
func _rpc_request_locals() -> void:
	active = false
	_rpc_submit_locals.rpc_id(1, local)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit_locals(stats: Dictionary) -> void:
	if not multiplayer.is_server() or not _collecting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	_merge(sender, stats)
	_pending.erase(sender)
	if _pending.is_empty():
		_complete()


func _merge(peer_id: int, stats: Dictionary) -> void:
	var s: Dictionary = _stats_of(peer_id)
	for key in stats:
		var v = stats[key]
		if key is String and (v is float or v is int):
			s[key] = float(s.get(key, 0.0)) + clampf(float(v), 0.0, 1.0e6)


func _complete() -> void:
	_collecting = false
	_finish_token += 1
	# Gracze na zmianie: wszyscy obecni + ci, którzy coś zdobyli (i może już wyszli).
	var peers: Dictionary = {}
	for id: int in Net.players:
		peers[id] = true
	for id: int in server_stats:
		peers[id] = true
	if peers.is_empty():
		peers[multiplayer.get_unique_id()] = true
	var damage: Dictionary = Ledger.totals_by_peer()
	var delivered: Dictionary = _context.get("delivered", {})
	var placed: Dictionary = _context.get("placed", {})
	var stats: Dictionary = {}
	var names: Dictionary = {}
	for id: int in peers:
		var s: Dictionary = (server_stats.get(id, {}) as Dictionary).duplicate()
		s["damage"] = float(damage.get(id, 0))
		s["delivered"] = float(delivered.get(id, 0))
		s["placed"] = float(placed.get(id, 0))
		s["trampoline"] = float(s.get("head_jumps", 0.0)) + float(s.get("stomped", 0.0))
		s["ninja"] = 1.0 if s.get("knockdowns", 0.0) == 0.0 and s["damage"] == 0.0 \
				and s["delivered"] >= 1.0 else 0.0
		stats[id] = s
		names[id] = Net.get_player_name(id)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var awards: Array[Dictionary] = AwardCatalog.assign(stats, rng)
	var team: Array[String] = []
	for t: Dictionary in AwardCatalog.TEAM_AWARDS:
		if _team_check(t["check"], stats):
			team.append(t["id"])
	var packet: Dictionary = {"stats": stats, "awards": awards, "team": team, "names": names}
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_results(packet)
	else:
		_rpc_results.rpc(packet)


func _team_check(check: String, stats: Dictionary) -> bool:
	var damage: int = Ledger.total_lost()
	match check:
		"late":
			return _context.get("late", false)
		"no_damage":
			var delivered: float = 0.0
			for id: int in stats:
				delivered += float(stats[id].get("delivered", 0.0))
			return damage == 0 and delivered > 0.0
		"damage_over_pay":
			# Szkody większe niż to, co zostałoby z wypłaty bez nich (wypłata na minusie).
			return damage > 0 and damage > int(_context.get("total_pay", 0)) + damage
	return false


@rpc("authority", "call_local", "reliable")
func _rpc_results(packet: Dictionary) -> void:
	active = false
	results = packet
	has_results = true
	results_ready.emit()
