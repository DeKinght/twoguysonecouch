class_name Mediator
extends Area3D
## Mediator na krześle sędziego tenisowego (rozwód): zapytany z meblem w rękach podnosi tabliczkę JEJ albo JEGO i uderza młotkiem,
## a z pustymi rękami liczy, ile rzeczy każdej strony zostało jeszcze w domu. Siedzisko w (0, 0, 0), przód = -Z, jej strona po lewej (-X).

const TIME: float = 3.2
const SAY_HER: Array = ["Jej! Sąd podatkowy potwierdza.", "To jej. Miała paragon. I świadków.", "Jej strona taśmy, jej adres. Następny!"]
const SAY_HIS: Array = ["Jego! Nie pytam, po co mu to.", "To jego. Nikt inny by się nie przyznał.", "Jego adres. Ostrożnie z emocjami i narożnikami."]

## Dłoń po jego stronie z tabliczką opuszczoną i podniesioną; jej jest lustrzana.
const REST := Vector3(0.31, 0.30, -0.28)
const RAISED := Vector3(0.35, 0.53, -0.22)
const REST_TILT: float = -1.0             ## opuszczona: pochylona do przodu
const DESK := Vector3(-0.52, 0.341, 0.10) ## koniec trzonka młotka; główka leży na podkładce pulpitu
const DESK_TURN: float = 2.43
const DESK_TILT: float = -0.08

@export var her: PackedScene
@export var his: PackedScene
@export var gavel: PackedScene

const HOLD: float = 0.035                  ## dłoń trzyma tyle nad końcem trzonka

var show_: float = 0.0
var side: int = -1                        ## 0 = jej, 1 = jego, -1 = obie tabliczki (liczenie)
var _boards: Array[Node3D] = []
var _hammer: Node3D


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.80, 1.10, 0.80)
	cs.shape = box
	cs.position.y = 0.40
	add_child(cs)
	for i in 2:
		var b: Node3D = [her, his][i].instantiate()
		add_child(b)
		WalkinShell.dress(b)
		for s: float in [-1.0, 1.0]:
			var t := Label3D.new()
			t.text = ["HERS", "HIS"][i]
			t.font_size = 64
			t.pixel_size = 0.0011
			t.modulate = [Color(0.75, 0.12, 0.35), Color(0.12, 0.25, 0.55)][i]
			t.outline_size = 0
			t.position = Vector3(0, 0.30, 0.0155 * s)      # przed deską, inaczej pół napisu w niej znika
			t.rotation.y = 0.0 if s > 0.0 else PI
			b.add_child(t)
		_boards.append(b)
	_hammer = gavel.instantiate()
	add_child(_hammer)
	WalkinShell.dress(_hammer)
	_hammer.position = DESK
	_hammer.rotation.y = DESK_TURN
	_pose(0.0, 0.0)
	_arms.call_deferred()


## Tabliczki trzyma postać na krześle (HouseGuest obok w tym samym domu).
func _arms() -> void:
	for guest: Node in get_parent().find_children("*", "HouseGuest", false, false):
		if (guest as Node3D).global_position.distance_to(global_position) < 0.3:
			for sk: Node in guest.find_children("*", "Skeleton3D", true, false):
				var arms := MediatorArms.new()
				arms.desk = self
				sk.add_child(arms)


## Gdzie jest trzonek tabliczki `i` (układ mediatora; Y = wzdłuż trzonka, w stronę tarczy).
func grip(i: int) -> Transform3D:
	return _boards[i].transform * Transform3D(Basis.IDENTITY, Vector3(0, HOLD, 0))


## Nocne włamanie: nikogo tu nie ma.
func night() -> void:
	queue_free()


func interact_text() -> String:
	return "" if show_ > 0.0 else "Zapytaj mediatora, czyje to"


func interact() -> void:
	if show_ > 0.0:
		return
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var item: Grabbable = me.grabber.held if me != null and me.grabber != null else null
	var which: int = int(item.get_meta("side", -1)) if item != null else -1
	var text: String = ""
	if which >= 0:
		text = ([SAY_HER, SAY_HIS][which] as Array).pick_random()
	else:
		var left := [0, 0]
		for node in get_tree().get_nodes_in_group("grabbables"):
			var it := node as Grabbable
			if it != null and it.required and int(it.get_meta("side", -1)) >= 0 and it.global_position.distance_to(global_position) < 16.0 and not it.is_in_cargo():
				left[int(it.get_meta("side"))] += 1
		text = "Zostało do wyniesienia: jej %d, jego %d. Moja stawka: 300 za godzinę." % left if left[0] + left[1] > 0 else "Podział zakończony. Wystawiam rachunek. Dwa rachunki."
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_judge(which, text)
	else:
		_rpc_judge.rpc(which, text)


@rpc("any_peer", "call_local", "reliable")
func _rpc_judge(which: int, text: String) -> void:
	show_ = TIME
	side = which
	get_tree().call_group("live", "react", "toy")
	await get_tree().create_timer(0.35).timeout
	GearFx.sound(get_tree(), "res://assets/audio/items/wieko_trzask.wav", global_position, 1.0, 1.7, 18.0)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 8.0:
		get_tree().call_group("hud", "show_alert", text, "CartoonPanel")


func _process(delta: float) -> void:
	if show_ <= 0.0:
		return
	show_ = maxf(show_ - delta, 0.0)
	_pose(smoothstep(0.0, 0.25, TIME - show_) * smoothstep(0.0, 0.4, show_), TIME - show_)


func _pose(k: float, age: float) -> void:
	for i in 2:
		var up: float = k if side == i or side == -1 else 0.0
		_boards[i].rotation = Vector3(lerpf(REST_TILT, 0.0, up), 0.0, (0.35 if i == 0 else -0.35) * up + 0.10 * sin(age * 9.0) * up)
		_boards[i].position = REST.lerp(RAISED, up) * Vector3(-1.0 if i == 0 else 1.0, 1.0, 1.0)
	var knock: float = maxf(sin(clampf((age - 0.10) / 0.5, 0.0, 1.0) * TAU * 1.5), 0.0) if k > 0.0 else 0.0
	_hammer.rotation.x = DESK_TILT - 0.9 * knock
