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
		return "Go to sleep (%s short for the loan payment)" % ComputerScreen._money(Company.rate_short())
	var left: int = Company.jobs_left()
	return "Go to sleep" if left == 0 else "Go to sleep (%d %s left today)" % [left, "zlecenie" if left == 1 else "zlecenia"]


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
		way = " The bank can push the date back one more time."
	elif not Company.loot.is_empty() or Company.cash > 0:
		way = " You've still got goods to sell on the dark web."
	return "You're %s short for the loan payment! Fall asleep without it, and you'll wake up without a company.%s" % [ComputerScreen._money(Company.rate_short()), way]
