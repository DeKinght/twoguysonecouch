extends Node
## Połączenie po IP przeżywa wczytywanie (dwa procesy): najpierw na 12 s staje host, potem klient. Zwykłe wyjście klienta host widzi od razu.
## godot --headless --path . res://tools/preview/net_silence_check.tscn -- host|join <port> [pad]
## pad = bez zatrzymań: klient ginie bez pożegnania, a host czeka, aż wypadnie (do ok. minuty)

const STALL: int = 12000   ## dłużej niż najwolniejsze zmierzone wczytywanie Siedziby (9 s) [ms]

var bad: int = 0
var host: bool
var _gone: int = 0         ## kiedy zniknęła druga strona [ms]
var _bye: int = 0          ## kiedy klient powiedział, że wychodzi [ms]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "NetSilence"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	var crash: bool = a.size() > 2
	multiplayer.peer_disconnected.connect(func(_id: int) -> void: _gone = Time.get_ticks_msec())
	if host:
		Net.host_game(int(a[1]))
	else:
		await _sec(1.0)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return not multiplayer.get_peers().is_empty(), 20.0)
	_check("połączeni", not multiplayer.get_peers().is_empty())
	if crash:
		await _sec(5.0)
		if not host:
			_rpc_bye.rpc_id(1)
			await _sec(0.5)
			OS.kill(OS.get_process_id())
		await _until(func() -> bool: return _gone > 0, 90.0)
		_check("klient zginął, host wie po %.0f s" % ((_gone - _bye) / 1000.0), _bye > 0 and _gone > 0 and _gone - _bye < 70000)
		_end()
		return
	await _sec(1.0)
	if host:
		OS.delay_msec(STALL)
	await _sec(3.0 if host else 3.0 + STALL / 1000.0)
	_check("po zatrzymaniu hosta", _gone == 0 and not multiplayer.get_peers().is_empty())
	if not host:
		OS.delay_msec(STALL)
		await _sec(3.0)
		_check("po zatrzymaniu klienta", _gone == 0 and not multiplayer.get_peers().is_empty())
		if _gone == 0:
			_rpc_bye.rpc_id(1)
			await _sec(0.5)
		_end()
		return
	await _until(func() -> bool: return _bye > 0 or _gone > 0, 30.0)
	_check("po zatrzymaniu klienta", _bye > 0 and _gone == 0)
	await _until(func() -> bool: return _gone > 0, 20.0)
	_check("klient wyszedł, host wie po %.1f s" % ((_gone - _bye) / 1000.0), _gone > 0 and _gone - _bye < 2000)
	_end()


func _end() -> void:
	print("KONIEC %s, błędów: %d" % ["host" if host else "klient", bad])
	get_tree().quit(mini(bad, 1))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_bye() -> void:
	_bye = Time.get_ticks_msec()


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", what)
	bad += int(not ok)
