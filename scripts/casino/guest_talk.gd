class_name GuestTalk
extends StaticBody3D
## Pole do zagadania gościa kasyna: [E] = coś powie (CasinoDecor.talk).

var guest: CasinoGuest


func interact_text() -> String:
	return "Pogadaj: %s" % CasinoLines.who(String(guest.name)) if guest != null and guest.shown else ""


func interact() -> void:
	(guest.get_parent() as CasinoDecor).talk(guest)
