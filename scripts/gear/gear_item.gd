class_name GearItem
extends Grabbable
## Sprzęt leżący w świecie: łapie się go, rzuca i podaje jak każdą rzecz. Małe wkłada się do kieszeni (E albo 1 / 2),
## duże (GearCatalog.is_big) rozkłada się klawiszem E, trzymając je w rękach (GearHands).
## data: {id, uses, tape, play, active, by}. Ten sam słownik wędruje do kieszeni i z powrotem.

const BALL: String = "golf_ball"
const COUCH: String = "kanapa_gracz"

var data: Dictionary = {}
var left: float = 0.0                ## [s] do końca działania (kaczka, suchy lód, banknoty)
var rider: int = 0                   ## peer przebrany za tę kanapę
var _music: AudioStreamPlayer3D
var _fog: CPUParticles3D
var _beat: float = 0.0


func id() -> String:
	return String(data.get("id", ""))


func active() -> bool:
	return bool(data.get("active", false))


func _ready() -> void:
	var kind: String = id()
	var info: Dictionary = GearCatalog.info(kind)
	match kind:
		BALL:
			item_name = "Piłeczka do minigolfa"
			mass = 0.25
			model = GearCatalog.scene("minigolf_pileczka")
			roller = true
			linear_damp = 0.35
			angular_damp = 0.6
		COUCH:
			item_name = "Kanapa"
			mass = 35.0
			model = GearCatalog.scene("przebranie_kanapy")
			angular_damp = 1.5
		_:
			item_name = info["name"]
			mass = info["mass"]
			model = GearCatalog.scene(info["model"])
	value = 0.0
	model_scale = 1.0
	super()
	remove_from_group("grabbables")  # nie należy do zlecenia
	add_to_group("gear")
	if active():
		match kind:
			"suchy_lod":
				left = GearWorld.ICE_TIME
				add_to_group("suchy_lod")
				_fog = GearFx.cloud(Color(0.92, 0.96, 1.0, 0.34), 46, 0.9, 0.26, 3.4, 0.25, Vector3.UP, 85.0)
				add_child(_fog)
			"kaczka":
				left = GearWorld.DUCK_TIME
				add_to_group("kaczka")
			"banknoty":
				left = 3.0


func _physics_process(delta: float) -> void:
	super(delta)
	_play_tape()
	if not active():
		return
	left -= delta
	if id() == "kaczka":
		_beat -= delta
		if _beat <= 0.0:
			_beat = 1.05
			HeistSession.noise(global_position, 0.20, "kaczka")
			GearFx.sound(get_tree(), "kaczka", global_position, 2.0, randf_range(0.92, 1.1), 45.0)
	if not multiplayer.is_server():
		return
	if id() == "banknoty" and (left < 0.0 or (left < 2.7 and get_contact_count() > 0)):
		data["active"] = false
		GearWorld.of(get_tree()).server_bills(self)
	elif left <= 0.0:
		GearWorld.of(get_tree()).server_remove(self)


func _play_tape() -> void:
	if id() != "magnetofon":
		return
	_music = tape_player(self, _music, data)


## Magnetofon: ten sam odtwarzacz w ręku, w kieszeni i na ziemi.
static func tape_player(parent: Node3D, p: AudioStreamPlayer3D, d: Dictionary) -> AudioStreamPlayer3D:
	if not bool(d.get("play", false)):
		if p != null:
			p.queue_free()
		return null
	var t: int = int(d.get("tape", 0))
	if p != null and int(p.get_meta("tape")) == t:
		return p
	if p != null:
		p.queue_free()
	p = GearFx.loop("kaseta_%d" % (t + 1), -3.0, 32.0)
	p.set_meta("tape", t)
	parent.add_child(p)
	p.play()
	return p


func interact_text() -> String:
	if active() or rider != 0 or id() == BALL:
		return ""
	if GearCatalog.is_big(id()):
		return ""
	return "Do kieszeni"


func interact() -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null:
		me.gear.take(self)
