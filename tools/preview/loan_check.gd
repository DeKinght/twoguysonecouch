extends Node
## Kredyt przez sieć: 3 zlecenia dziennie, raty, usługi banku, bankructwo, nowa firma, spłata do zera.
## godot --headless --path . --audio-driver Dummy res://tools/preview/loan_check.tscn -- host|join <port>
## Klient klika (request_*), host liczy; po każdym kroku obaj sprawdzają ten sam stan.

var bad: int = 0
var host: bool
var nights: Array[int] = []
var won: int = 0
var _step: int = 0
var _other: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "LoanCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	Company.save_path = "user://test_loan_%s.cfg" % a[0]
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()  # w pamięci jest jeszcze slot gracza
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	Company.day_started.connect(func(paid: int) -> void: nights.append(paid))
	Company.loan_paid_off.connect(func() -> void: won += 1)
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(1.5)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	await _sec(1.0)
	var pc: JobComputer = get_tree().get_first_node_in_group("job_computer")
	var sum: int = 0
	for r: int in Company.LOAN_RATES:
		sum += r
	_check("raty składają się na cały kredyt", sum == Company.LOAN_TOTAL)
	_check("i cały kredyt jest na coś wydany", Company.LOAN_PARTS.reduce(func(n: int, p: Array) -> int: return n + int(p[1]), 0) == Company.LOAN_TOTAL)
	# zapis z dawnym kredytem 100 000 zł: spłacone zostaje spłacone
	for q: Array in [[100000, null, 94000], [75000, null, 69000], [30000, null, 24000], [0, null, 0], [69000, 94000, 69000]]:
		var old := ConfigFile.new()
		old.set_value("loan", "debt", q[0])
		if q[1] != null:
			old.set_value("loan", "total", q[1])
		_check("zapis z długiem %d: teraz %d" % [q[0], Company._debt_in(old)], Company._debt_in(old) == q[2])
	_check("start: dzień 1, rata 10000 za 2 dni", Company.day == 1 and Company.rate_due() == 10000 and Company.days_to_rate() == 2)

	# W trakcie zlecenia nie ma spania, poza tym wolno zawsze; po trzech zleceniach nie ma nowych.
	await _sync()
	if host:
		pc.accepted_job = pc.market[0]["id"]
	await _sync()
	if not host:
		Company.request_sleep()
	await _sec(0.5)
	_check("w trakcie zlecenia nie ma spania", Company.day == 1 and (not host or Company.sleep_blocker() != ""))
	await _sync()
	if host:
		pc.accepted_job = ""
	_check("łóżko przed robotą: %s" % _bed().interact_text(), not host or _bed().interact_text() == "Idź spać (dziś jeszcze 3 zlecenia)")
	await _sleep(2)
	_check("rata bliżej o dzień", Company.days_to_rate() == 1)
	await _sync()
	if host:  # reszta testu od dnia 1
		Company.day = 1
		Company._server_commit()
	await _until(func() -> bool: return Company.day == 1, 3.0)
	await _jobs()
	_check("po 3 zleceniach koniec dnia", Company.day_over() and Company.sleep_blocker() == "")
	if host:
		pc.user_id = 1
		pc._server_request_job(1, pc.market[0]["id"])
		_check("czwartego zlecenia nie da się wziąć", pc.accepted_job == "")
		pc.user_id = 0
		Company.server_add_money(18000)
	await _until(func() -> bool: return Company.money == 20000, 3.0)
	_check("łóżko: %s" % _bed().interact_text(), _bed().interact_text() == "Idź spać")
	# lokata od klienta, dwie noce, 8%
	await _sync()
	if not host:
		Company.request_service("deposit", 6000)
	await _until(func() -> bool: return Company.money == 14000, 3.0)
	_check("lokata 6000 założona", Company.money == 14000 and int(Company.deposit.get("amount", 0)) == 6000 and Company.funds() == 20000)
	await _sleep(2)
	await _jobs()
	await _sleep(3)
	_check("lokata wróciła rano dnia 3 z odsetkami: %d zł" % Company.money, Company.money == 20480 and Company.deposit.is_empty())
	_check("dziś termin", Company.days_to_rate() == 0 and Company.rate_due() == 10000)
	# wpłata części przed terminem i pobranie reszty w nocy
	await _jobs()
	await _sync()
	if not host:
		Company.request_repay(4000)
	await _until(func() -> bool: return Company.debt == Company.LOAN_TOTAL - 4000, 3.0)
	_check("po wpłacie 4000 zostało 6000 raty", Company.rate_due() == 6000)
	await _sleep(4)
	_check("bank pobrał resztę: konto %d, dług %d" % [Company.money, Company.debt], Company.money == 10480 and Company.debt == Company.LOAN_TOTAL - 10000 and nights == [0, 0, 0, 6000])
	_check("następna rata 15000 za 2 dni", Company.rate_due() == 15000 and Company.days_to_rate() == 2)

	# Polisa: połowa szkód, znika po zleceniu.
	await _sync()
	if not host:
		Company.request_service("policy")
	await _until(func() -> bool: return Company.policy, 3.0)
	var job: Dictionary = JobBoard.get_offer(pc.market[0]["id"])
	var none: int = JobCatalog.compute_result(job, {}, 200, 1.0)["total_pay"]
	var back: int = roundi((200 - JobCatalog.insurance(JobCatalog.perfect_pay(job), 200)) * Company.POLICY_PART)
	_check("polisa oddaje %d zł z 200" % back, back > 0 and JobCatalog.compute_result(job, {"policy": true}, 200, 1.0)["total_pay"] == none + back)
	await _jobs()
	_check("polisa zużyta, konto %d" % Company.money, not Company.policy and Company.money == 10080)
	await _sleep(5)
	await _jobs()
	await _sleep(6)
	# dzień raty bez kasy: łóżko ostrzega, odroczenie ratuje raz
	await _jobs()
	_check("brakuje %d" % Company.rate_short(), Company.rate_short() == 4920)
	await _sync()
	if not host:
		_bed().interact()
	await _sec(0.6)
	_check("pierwsze E tylko ostrzega", Company.day == 6 and not Company.bankrupt)
	await _sync()
	if not host:
		Company.request_service("delay")
	await _until(func() -> bool: return Company.delay_used, 3.0)
	_check("odroczone za 1500: konto %d" % Company.money, Company.money == 8580 and Company.days_to_rate() == 1 and Company.service_blocker("delay") != "")
	await _sleep(7)
	await _jobs()
	_check("drugi raz się nie da, brakuje %d" % Company.rate_short(), Company.rate_short() == 6420)
	await _sync()
	if not host:
		_bed().interact()
		await _sec(0.3)
		_bed().interact()
	await _until(func() -> bool: return Company.bankrupt, 4.0)
	await _sec(0.5)
	_check("bankructwo: pismo u gracza", Company.bankrupt and get_tree().get_nodes_in_group("loan_screen").size() == 1 and Net.input_locked)

	# Nowa firma: poziom od nowa, wszystko od zera.
	await _sync()
	if host:
		Company.server_new_company()
	await _until(func() -> bool: return not Company.bankrupt, 20.0)
	await _sec(1.0)
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	await _sec(1.5)
	_check("nowa firma: %d zł, dług %d, dzień %d" % [Company.money, Company.debt, Company.day], Company.money == Company.START_MONEY
			and Company.debt == Company.LOAN_TOTAL and Company.day == 1 and Company.day_jobs == 0 and Company.rate_no == 0 and not Company.delay_used)
	_check("można znowu grać", not Net.input_locked and get_tree().get_nodes_in_group("loan_screen").is_empty() and Net.players.size() == 2)

	# Spłata do zera przed czasem.
	await _sync()
	if host:
		Company.server_add_money(120000)
	await _until(func() -> bool: return Company.money > 100000, 3.0)
	if not host:
		Company.request_repay(Company.debt)
	await _until(func() -> bool: return won > 0, 4.0)
	await _sec(0.5)
	_check("spłacone: konto %d, pismo z banku" % Company.money, won == 1 and Company.debt == 0 and Company.money == Company.START_MONEY + 120000 - Company.LOAN_TOTAL
			and get_tree().get_nodes_in_group("loan_screen").size() == 1)
	(get_tree().get_first_node_in_group("loan_screen") as LoanScreen)._close()
	await _jobs()
	_check("gramy dalej bez limitu zleceń", not Company.day_over() and not Net.input_locked)
	var today: int = Company.day
	await _sleep(today + 1)
	_check("po spłacie noc jest zwykłą nocą, bez drugiego listu", get_tree().get_first_node_in_group("loan_screen") == null and Company.debt == 0)
	Company.load_save() if host else null
	_check("zapis pamięta spłatę", Company.debt == 0)
	await _sync()
	await _sec(0.5)
	print("WYNIK: %s" % ("OK" if bad == 0 else "%d ŹLE" % bad))
	get_tree().quit(bad)


## Bariera: obaj doszli do tego samego miejsca (inaczej wolniejsza gra gubi kroki drugiej).
func _sync() -> void:
	_step += 1
	_rpc_step.rpc(_step)
	await _until(func() -> bool: return _other >= _step, 25.0)
	await _sec(0.15)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_step(n: int) -> void:
	_other = n


## Trzy rozliczone zlecenia (bez wypłat - kwoty w teście mają być równe).
func _jobs() -> void:
	await _sync()
	if host:
		for i in 3:
			Company.server_count_job()
	await _until(func() -> bool: return Company.day_jobs == 3 or Company.debt == 0, 4.0)
	await _sync()


func _sleep(morning: int) -> void:
	await _sync()
	if not host:
		Company.request_sleep()
	await _until(func() -> bool: return Company.day == morning, 4.0)
	await _sec(0.4)
	_check("dzień %d" % morning, Company.day == morning and Company.day_jobs == 0)


func _bed() -> Bed:
	for n: Node in get_tree().root.find_child("StaffRoom", true, false).get_children():
		if n is Bed:
			return n
	return null


func _check(what: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + what)
	bad += 0 if ok else 1


func _sec(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _until(f: Callable, limit: float) -> void:
	var end: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while not f.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
