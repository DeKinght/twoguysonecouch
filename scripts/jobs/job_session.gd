class_name JobSession
extends Node
## Trwające zlecenie: odliczanie czasu i liczenie mebli dowiezionych do nowego domu.
##
## Tworzy go poziom (Siedziba) razem z miastem, jako dziecko "World" o nazwie "Job" - ta sama
## ścieżka u wszystkich (RPC). Host co 0,5 s liczy przedmioty w strefie dostawy (nikt ich
## nie trzyma) i rozsyła stan; klienci odliczają czas sami, host ich koryguje.
## Zlecenie kończy się przy komputerze (JobComputer) - tu jest tylko stan i rozliczenie.

signal status_changed

var job: Dictionary = {}
var time_left: float = 0.0
var delivered_count: int = 0
var total_count: int = 0
var delivered_value: float = 0.0

var _zone: Area3D
var _items: Array[Grabbable] = []
var _poll: float = 0.0


func setup(job_data: Dictionary, delivery_zone: Area3D, items: Array[Grabbable]) -> void:
	job = job_data
	time_left = JobCatalog.time_limit(job)
	_zone = delivery_zone
	_items = items
	total_count = items.size()


func _ready() -> void:
	add_to_group("job")


func _physics_process(delta: float) -> void:
	time_left = maxf(0.0, time_left - delta)
	if not multiplayer.is_server():
		return
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.5
	_count()
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		status_changed.emit()
		return
	_rpc_status.rpc(time_left, delivered_count, total_count, delivered_value)
	status_changed.emit()


## Dowiezione = leży w nowym domu i nikt go nie trzyma. Zniszczone przedmioty znikają.
func _count() -> void:
	delivered_count = 0
	delivered_value = 0.0
	for entry in _items:  # bez typu w pętli - zniszczony przedmiot to już zwolniony obiekt
		if not is_instance_valid(entry) or (entry as Node).is_queued_for_deletion():
			continue
		var item := entry as Grabbable
		if _zone != null and item.holder_count == 0 and _zone.overlaps_body(item):
			delivered_count += 1
			delivered_value += _original_value(item)
	total_count = _items.size()


## Wartość z katalogu (bez szkód - szkody liczy Ledger osobno).
func _original_value(item: Grabbable) -> float:
	for row: Array in job.get("items", []):
		if row[0] == String(item.name):
			return float(row[4])
	return item.value


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_status(left: float, delivered: int, total: int, value: float) -> void:
	time_left = left
	delivered_count = delivered
	total_count = total
	delivered_value = value
	status_changed.emit()


## Rozliczenie (host): pozycje i suma - patrz JobCatalog.compute_result.
func result() -> Dictionary:
	if multiplayer.is_server():
		_count()
	return JobCatalog.compute_result(job, delivered_count, total_count, delivered_value,
			Ledger.total_lost(), time_left)


## Wypłata, gdyby zakończyć teraz (podgląd na komputerze i w HUD).
func projected_pay() -> int:
	return int(JobCatalog.compute_result(job, delivered_count, total_count, delivered_value,
			Ledger.total_lost(), time_left)["total_pay"])


static func format_time(seconds: float) -> String:
	var s: int = ceili(seconds)
	return "%d:%02d" % [floori(s / 60.0), s % 60]


## Tekst paska zlecenia w HUD.
func hud_text() -> String:
	var clock: String = format_time(time_left) if time_left > 0.0 else "PO CZASIE"
	return "%s    •    Dowiezione: %d / %d    •    Za zlecenie: %d zł" % [
		clock, delivered_count, total_count, projected_pay()]
