class_name SafeConfig
extends RefCounted
## Zapis, którego nie psuje zawieszenie gry ani brak prądu: najpierw cały plik ląduje obok (.tmp), dopiero potem podmienia
## właściwy, a poprzedni zostaje jako .bak. Odczyt sięga po zapas tylko wtedy, gdy właściwego pliku nie da się wczytać.

const TMP: String = ".tmp"
const BAK: String = ".bak"


static func write(cfg: ConfigFile, path: String) -> void:
	if Couch.role == Couch.GUEST and path != Settings.GUEST_PATH:
		return  # drugie okno podzielonego ekranu: zapisy należą do pierwszego
	if cfg.save(path + TMP) != OK:
		return  # np. pełny dysk - stary zapis zostaje nietknięty
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + BAK)
	DirAccess.rename_absolute(path + TMP, path)


## null = nie ma zapisu. Sam .bak (ktoś ręcznie skasował plik) to też brak zapisu.
static func read(path: String) -> ConfigFile:
	if not exists(path):
		return null
	for at: String in [path, path + TMP, path + BAK]:
		if not FileAccess.file_exists(at):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(at) == OK and not cfg.get_sections().is_empty():  # pusty plik wczytuje się „dobrze”
			return cfg
	return null


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + TMP)


static func wipe(path: String) -> void:
	if Couch.role == Couch.GUEST:
		return
	for at: String in [path, path + TMP, path + BAK]:
		if FileAccess.file_exists(at):
			DirAccess.remove_absolute(at)
