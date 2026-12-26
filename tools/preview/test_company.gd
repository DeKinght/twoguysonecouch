class_name TestCompany
extends RefCounted
## Firma na czas testu: osobny zapis (nie rusza slotów gracza) i tryb "Wszystko otwarte", żeby test sprawdzał swoją rzecz, a nie
## to, co otwiera ranga. Progresję sprawdza progress_check. Woła się na początku _ready.

static func open(career: bool = false) -> void:
	Company.save_path = "user://test_%x.cfg" % hash("%s %s" % [OS.get_cmdline_args(), OS.get_cmdline_user_args()])
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.set_mode(career)
	Company._save()
