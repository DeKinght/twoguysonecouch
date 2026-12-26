class_name CarPick
extends HeistWork
## Wytrych do aut (tylko własna postać): zaparkowane auto na celowniku, zapadki jak przy zamkach w domach, a po otwarciu
## TrafficManager zamienia je na StolenCar i sadza nas za kierownicą. Pudło potrafi włączyć alarm.

## Czym da się otworzyć auto (wytrych ze sklepu w Siedzibie albo zestaw z darkwebu).
const TOOLS: Array[String] = ["wytrych", "lockpick"]
const REACH: float = 2.6

var player: Player
var aimed: TrafficCar = null


static func has_tool(who: Player) -> bool:
	return who != null and who.gear != null and TOOLS.any(func(id: String) -> bool: return who.gear.has(id))


## Co klatkę fizyki z Player._update_interaction: czy patrzymy z bliska na zaparkowane auto i nic innego nie jest w drodze.
func look() -> void:
	aimed = null
	var gear: GearHands = player.gear
	if active() or player.vehicle != null or player.is_down() or player.cuffed or player.grabber.is_holding() or player.grabber.is_dragging() \
			or gear == null or (gear.in_hand() and not gear.active_id() in TOOLS) \
			or (player.interactor != null and is_instance_valid(player.interactor.looked_at)) or is_instance_valid(player.grabber.looked_at):
		return
	var traffic: TrafficManager = TrafficManager.of(get_tree())
	if traffic == null:
		return
	var skip: Array[RID] = [player.get_rid()]
	aimed = traffic.parked_ahead(player.camera.global_position, -player.camera.global_basis.z, REACH, skip)


func ready_to_pick() -> bool:
	return has_tool(player)


func car_title() -> String:
	return ("Pożycz auto: %s" if ready_to_pick() else "Zamknięte: %s") % NpcCars.label(aimed.model_index)


func car_note() -> String:
	return "właściciel się nie obrazi, bo się nie dowie" if ready_to_pick() else "przydałby się wytrych do aut (sklep w Siedzibie)"


func begin() -> void:
	if aimed != null and ready_to_pick():
		start("car", aimed)


func _missed() -> void:
	var car := target as TrafficCar
	var traffic: TrafficManager = TrafficManager.of(get_tree())
	if car != null and traffic != null:
		traffic.request_fumble(car.id)


func _done() -> void:
	var car := target as TrafficCar
	var traffic: TrafficManager = TrafficManager.of(get_tree())
	cancel()
	aimed = null
	if car != null and traffic != null:
		traffic.request_steal(car.id)
