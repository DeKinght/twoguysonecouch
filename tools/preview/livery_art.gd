extends "res://tools/preview/poster_art.gd"
## Postacie i scenki na okleiny busa -> tools/liveries/art/<nazwa>.png i <nazwa>_ksztalt.png (z nich tools/liveries/cel.py robi komiks).
## xvfb-run godot --path . res://tools/preview/livery_art.tscn -- <katalog> [nazwa ...]

const SUN: Vector3 = Vector3(-38, 38, 0)
const WARM: Color = Color(1, 0.92, 0.8)
const BUST: Vector2i = Vector2i(1100, 1200)


func _init() -> void:
	shapes = true
	ART = {
		"babcia": _bust("npc:babcia:Phone_Conversation:1.6", 1.0, 1.75),
		"babcia_zla": _bust("npc:babcia:Stand_Talking_Angry:1.2", 0.95, 2.0),
		"kark": _bust("npc:kark:Talk_with_Left_Hand_on_Hip:1.0", 1.12, 2.1),
		"tonya": _bust("npc:czarnababa:Talk_with_Left_Hand_on_Hip:1.0", 1.0, 2.1),
		"boss": _bust("npc:czarnygruby:Talk_with_Left_Hand_on_Hip:1.0", 1.12, 2.15),
		"ziomek": _bust("npc:ziomek:Talk_Passionately:1.2", 1.05, 2.0),
		"taryfiarz": _bust("npc:meksykanin:Talk_with_Right_Hand_Open:1.2", 1.05, 2.0),
		"para": [[["robotnik:emote_logo_l:0.5", Vector3(-1.23, 0, 0), Vector3(0, -90, 0), 0.0], ["robotnik:emote_logo_p:0.5:1", Vector3(1.23, 0, 0), Vector3(0, 90, 0), 0.0], ["ekipa/kanapa_weteran", Vector3(0, 0.44, 0), Vector3(0, 0, 0), 0.0]],
				Vector3(0, 1.15, 6.4), Vector3(0, 0.76, 0), 30.0, SUN, WARM, 0.65, Vector2i(2000, 1200)],
		"chomik": [[["meble/klatka_chomik_zwierz", Vector3.ZERO, Vector3(0, 30, 0), 1.0]],
				Vector3(0, 0.9, 4.0), Vector3(0, 0.5, 0), 26.0, SUN, WARM, 0.6, Vector2i(1200, 1200)],
	}


func _bust(who: String, y: float, dist: float) -> Array:
	var turn: float = 180.0 if who.begins_with("robotnik") else 0.0
	return [[[who, Vector3.ZERO, Vector3(0, turn + 18.0, 0), 0.0]],
			Vector3(0, y + 0.05, dist * 1.15), Vector3(0, y, 0), 30.0, SUN, WARM, 0.55, BUST]
