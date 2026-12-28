extends Node
## Zapis firmy po zawieszeniu gry albo braku prądu: uszkodzony plik nie kasuje postępów, a skasowany slot nie wraca.
## godot --headless --path . --audio-driver Dummy res://tools/preview/save_check.tscn

const PATH: String = "user://proba_zapisu.cfg"
const HAD: int = 6321

var _bad: int = 0


func _ready() -> void:
	Company.save_path = PATH
	SafeConfig.wipe(PATH)
	Company.load_save()
	_store(HAD)
	Company.load_save()
	_check("zwykłe wczytanie", Company.money == HAD)
	var text: String = FileAccess.get_file_as_string(PATH)
	for part: float in [0.0, 0.7]:
		_store(HAD)
		_put(text.left(int(text.length() * part)))
		Company.load_save()
		_check("plik urwany na %d%%" % roundi(part * 100.0), Company.money == HAD)
	_store(HAD)
	DirAccess.rename_absolute(PATH, PATH + SafeConfig.TMP)
	Company.load_save()
	_check("przerwane przy podmianie pliku", Company.money == HAD)
	_store(HAD)
	DirAccess.remove_absolute(PATH)
	Company.load_save()
	_check("plik skasowany ręcznie = nowa firma", Company.money == Company.START_MONEY)
	_store(HAD)
	SafeConfig.wipe(PATH)
	Company.load_save()
	_check("skasowany slot nie wraca", Company.money == Company.START_MONEY and not SafeConfig.exists(PATH))
	_store(1)
	_put(text.replace("money=%d" % HAD, "money=9999"))
	Company.load_save()
	_check("nowszy zapis ze starszej wersji gry", Company.money == 9999)
	SafeConfig.wipe(PATH)
	print("WYNIK: ", "OK" if _bad == 0 else "BŁĘDY: %d" % _bad)
	get_tree().quit(_bad)


func _store(money: int) -> void:
	Company.money = money
	Company._save()
	Company._save()


func _put(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)


func _check(what: String, ok: bool) -> void:
	print("OK   " if ok else "ŹLE  ", what)
	_bad += 0 if ok else 1
