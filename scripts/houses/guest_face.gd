class_name GuestFace
extends PedFace
## Twarz gościa domu, klubu, siłowni albo kasyna (HouseGuest, ClubGuest, GymGuest): mruga i ma minę z tego, co właśnie robi.
## Mina = animacja (CLIPS), reakcja na tablicę albo grę (`act`), kwestia z dymka i podpisu. Zamrożeni i rzeźba nie mają twarzy - nie mrugają.

const TALK := Vector3(0.45, 0.15, 0.1)
const MOURNING := Vector3(-0.45, 0.6, 0.0)              ## publiczność na pogrzebie, dopóki nikt nie każe jej się śmiać
const CLIPS: Dictionary = {
	"Angry_Stomp": ANGRY, "Stand_Talking_Angry": ANGRY, "Talk_with_Left_Hand_on_Hip": Vector3(-0.3, -0.4, 0.0),
	"Talk_Passionately": Vector3(0.6, 0.3, 0.2), "Talk_with_Hands_Open": TALK, "Talk_with_Right_Hand_Open": TALK,
	"Phone_Conversation": Vector3(0.2, 0.25, 0.0), "Listening_Gesture": Vector3(0.05, 0.35, 0.0), "Agree_Gesture": Vector3(0.8, 0.2, 0.35),
}
const SPEAKING: Array = ["Stand_Talking_Angry", "Talk_with_Left_Hand_on_Hip", "Talk_Passionately", "Talk_with_Hands_Open", "Talk_with_Right_Hand_Open",
	"Phone_Conversation"]
## Mocniejsze niż na co dzień, bo część postaci ma na modelu namalowane groźne brwi albo wieczny uśmiech.
const ACTS: Dictionary = {
	"cry": Vector3(-1.0, 1.0, 0.4), "clap": Vector3(1.0, 0.75, 0.35), "gasp": Vector3(-1.0, 1.0, 0.0), "laugh": Vector3(1.0, 0.8, 0.6), "snore": CALM,
}
const AFTER: float = 7.0                               ## tyle [s] jeszcze widać, że się ucieszył albo zmartwił
const BESIDE: float = 0.7                              ## tak blisko gościa stoi zabawka do pogadania z nim (jak HouseGuest.night)

var act: String = "":                                  ## na co reaguje (CueSign, wygrana obok), "" = nic
	set(value):
		if act != "" and value == "":
			_was = ACTS.get(act, CALM)
			_was_t = AFTER
		act = value
var steady: bool = false                               ## animacja nie zmienia miny (tańczący, didżej)
var heavy: float = 0.0                                 ## opadnięte powieki (sauna)
var _anim: AnimationPlayer
var _was: Vector3 = CALM
var _was_t: float = 0.0


## `clips` = co robi na zmianę: kto wiecznie się kłóci, ten i w przerwie patrzy spode łba.
static func join(guest: Node3D, model: Node3D, anim: AnimationPlayer, clips: Array) -> GuestFace:
	var f := GuestFace.new()
	f.name = "Face"
	f.body = guest
	f._anim = anim
	f.pace = AnimPace.attach(guest, anim)
	for clip: String in clips:
		f.base += (CLIPS.get(clip, CALM) as Vector3) * 0.6 / clips.size()
	f._start(model)
	model.add_child(f)
	return f


## Zabawka albo rekwizyt mówi czyjąś kwestię: usta rusza ten, kto przy niej stoi.
static func speak(from: Node3D, line: String) -> void:
	for guest: HouseGuest in from.get_parent().find_children("*", "HouseGuest", false, false):
		var d: Vector3 = guest.global_position - from.global_position
		if guest.face != null and Vector2(d.x, d.z).length() < BESIDE and absf(d.y) < 1.6:
			guest.face.say("normal", length(line))


static func length(line: String) -> float:
	return clampf(1.6 + line.length() * 0.05, 2.0, 6.0)


func _process(delta: float) -> void:
	_was_t = maxf(0.0, _was_t - delta)
	super(delta)


func _lying() -> bool:
	return false


func _tipsy() -> bool:
	return false


## Mówi, gdy ma kwestię, a przy gadatliwym geście - z przerwami na oddech.
func _talks() -> bool:
	if _say_t > 0.8:
		return true
	return act == "" and _anim.current_animation in SPEAKING and sin(_t * 1.3) + 0.6 * sin(_t * 2.9) > -0.25


func _jaw() -> float:
	match act:
		"gasp":
			return 1.0
		"laugh":
			return 0.5 + 0.5 * sin(_t * 14.0)
	return super()


func _wanted() -> Vector3:
	if act != "":
		return ACTS.get(act, CALM)
	if _say_t > 0.0 and _tone != "normal":
		return ANGRY if _tone == "angry" else HAPPY
	var mina: Vector3 = base + Vector3(sin(_t * 0.31), sin(_t * 0.23 + 1.0), 0.0) * 0.12
	if not steady and CLIPS.has(_anim.current_animation):
		mina = mina.lerp(CLIPS[_anim.current_animation], 0.75)
	mina = mina.lerp(_was, 0.7 * minf(1.0, _was_t / (AFTER * 0.5)))
	return mina.lerp(ANGRY, 0.6 * minf(1.0, _grudge / (GRUDGE * 0.5)))


func _droop() -> float:
	return {"snore": 1.0, "cry": 0.55, "laugh": 0.3}.get(act, heavy)
