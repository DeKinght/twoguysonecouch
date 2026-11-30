extends Node
## Autoload "Company": konto firmy i ulepszenia dostawczaka.
##
## Stan trzyma i zapisuje host (user://company.cfg), a każdą zmianę rozsyła wszystkim
## (tak jak Ledger). Klient ma tylko kopię do wyświetlania - jego własny zapis wraca,
## gdy sam zostanie hostem (poziom woła load_save() u hosta).
##   money    - konto firmy [zł]; wpływa tu wypłata za każde zakończone zlecenie
##   owned    - {kategoria: [kupione poziomy]} (poziom 0 = fabryczny, jest zawsze)
##   equipped - {kategoria: zamontowany poziom}
## Kupno/montaż zgłasza stół warsztatowy (Workbench), który pilnuje, kto przy nim stoi.

signal changed

const PATH: String = "user://company.cfg"
const START_MONEY: int = 2000

var money: int = START_MONEY
var owned: Dictionary = {}
var equipped: Dictionary = {}


func _ready() -> void:
	load_save()


func owns(cat_id: String, lvl: int) -> bool:
	return lvl == 0 or lvl in (owned.get(cat_id, []) as Array)


func equipped_level(cat_id: String) -> int:
	return int(equipped.get(cat_id, 0))


## Parametry auta z zamontowanymi częściami.
func van_params() -> Dictionary:
	return UpgradeCatalog.params(equipped)


## Pusty tekst = można kupić; inaczej powód, dla którego nie.
func buy_blocker(cat_id: String, lvl: int) -> String:
	var info: Dictionary = UpgradeCatalog.level(cat_id, lvl)
	if info.is_empty():
		return "Nie ma takiej części"
	if owns(cat_id, lvl):
		return "Już kupione"
	if UpgradeCatalog.category(cat_id)["tiered"] and not owns(cat_id, lvl - 1):
		return "Najpierw kup: %s" % UpgradeCatalog.level(cat_id, lvl - 1)["name"]
	if money < int(info["price"]):
		return "Za mało pieniędzy (brakuje %d zł)" % (int(info["price"]) - money)
	return ""


# --- Tylko host ----------------------------------------------------------------------------

## Kupno od razu montuje część.
func server_buy(cat_id: String, lvl: int) -> bool:
	if not multiplayer.is_server() or buy_blocker(cat_id, lvl) != "":
		return false
	money -= int(UpgradeCatalog.level(cat_id, lvl)["price"])
	var list: Array = owned.get(cat_id, []).duplicate()
	list.append(lvl)
	owned[cat_id] = list
	equipped[cat_id] = lvl
	_server_commit()
	return true


func server_equip(cat_id: String, lvl: int) -> bool:
	if not multiplayer.is_server() or not owns(cat_id, lvl) or UpgradeCatalog.level(cat_id, lvl).is_empty():
		return false
	equipped[cat_id] = lvl
	_server_commit()
	return true


## Wypłata za zlecenie (może być ujemna - kary za szkody).
func server_add_money(amount: int) -> void:
	if not multiplayer.is_server() or amount == 0:
		return
	money += amount
	_server_commit()


## Wyślij stan graczowi, który właśnie wczytał poziom.
func server_send_to(peer_id: int) -> void:
	if multiplayer.is_server() and peer_id != multiplayer.get_unique_id():
		_rpc_set_state.rpc_id(peer_id, money, owned, equipped)


func _server_commit() -> void:
	_save()
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		changed.emit()
	else:
		_rpc_set_state.rpc(money, owned, equipped)
		changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_set_state(new_money: int, new_owned: Dictionary, new_equipped: Dictionary) -> void:
	money = new_money
	owned = new_owned
	equipped = new_equipped
	changed.emit()


# --- Zapis ---------------------------------------------------------------------------------

func load_save() -> void:
	var cfg := ConfigFile.new()
	var ok: bool = cfg.load(PATH) == OK
	money = int(cfg.get_value("company", "money", START_MONEY)) if ok else START_MONEY
	owned = cfg.get_value("van", "owned", {}) if ok else {}
	equipped = cfg.get_value("van", "equipped", {}) if ok else {}
	# Zapis z innej wersji gry: wyrzucamy części, których już nie ma w katalogu.
	for cat_id: String in equipped.keys():
		if UpgradeCatalog.level(cat_id, int(equipped[cat_id])).is_empty() or not owns(cat_id, int(equipped[cat_id])):
			equipped.erase(cat_id)
	changed.emit()


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("company", "money", money)
	cfg.set_value("van", "owned", owned)
	cfg.set_value("van", "equipped", equipped)
	cfg.save(PATH)
