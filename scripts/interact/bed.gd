class_name Bed
extends StaticBody3D
## Łóżko w pokoju pracowniczym (E): kończy dzień całej ekipie (Company.server_sleep), byle nie w trakcie zlecenia. W nocy przed terminem bank
## ściąga ratę, więc gdy brakuje kasy, pierwsze E tylko ostrzega - dopiero drugie zaraz po nim naprawdę kładzie spać.

const CONFIRM_MS: int = 6000

var size: Vector3 = Vector3.ONE
var _warned_at: int = -CONFIRM_MS


func _init() -> void:
	collision_layer = Door.INTERACT_LAYER  # widzi je tylko promień E, blokują bryły mebla
	collision_mask = 0


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	add_child(cs)


func interact_text() -> String:
	var why: String = Company.sleep_blocker()
	if why != "":
		return why
	if Company.rate_short() > 0:
		return "Idź spać (na ratę brakuje %s)" % ComputerScreen._money(Company.rate_short())
	var left: int = Company.jobs_left()
	return "Idź spać" if left == 0 else "Idź spać (dziś jeszcze %d %s)" % [left, "zlecenie" if left == 1 else "zlecenia"]


func interact() -> void:
	if Company.sleep_blocker() != "":
		return
	if Company.rate_short() > 0 and Time.get_ticks_msec() - _warned_at > CONFIRM_MS:
		_warned_at = Time.get_ticks_msec()
		get_tree().call_group("hud", "show_alert", warning(), "CartoonRed")
		return
	Company.request_sleep()


static func warning() -> String:
	var way: String = ""
	if not Company.delay_used:
		way = " Bank może jeszcze raz odroczyć termin."
	elif not Company.loot.is_empty() or Company.cash > 0:
		way = " Macie jeszcze fanty do opchnięcia na darkwebie."
	return "Brakuje %s na ratę! Zaśniecie bez niej, obudzicie się bez firmy.%s" % [ComputerScreen._money(Company.rate_short()), way]
