class_name Interactor
extends Node3D
## "Użyj" (domyślnie E): patrzysz na coś z metodą interact() (drzwi, brama, później
## komputer, warsztat, sklep) i wciskasz klawisz. Dziecko Camera3D lokalnego gracza.
## Obiekt do użycia musi mieć metody interact() i interact_text() - może je mieć
## sam trafiony węzeł albo dowolny jego rodzic (np. zawias drzwi nad skrzydłem).

@export var reach: float = 2.6

var player: Player
## Na co teraz patrzymy (Node z interact()) albo null.
var looked_at: Node = null
var _spent: bool = false      ## to wciśnięcie E już czegoś użyło (np. skończyło minigierkę)

@onready var camera: Camera3D = get_parent() as Camera3D


func _physics_process(_delta: float) -> void:
	# E, które kończy grę na gitarze, nie może w tej samej klatce położyć nas do łóżka stojącego obok.
	if player != null and player.minigame != null:
		_spent = true
	elif not Input.is_action_pressed("interact"):
		_spent = false
	# W aucie E znaczy "wysiądź" (obsługuje to Player), więc niczego innego nie celujemy.
	if Settings.input_blocked() or (player != null and (player.is_down() or player.vehicle != null)):
		looked_at = null
		return
	var from: Vector3 = camera.global_position
	var to: Vector3 = from + (-camera.global_basis.z) * reach
	# świat + przedmioty + warstwa "do użycia" (np. otwarte drzwi, przez które się przechodzi)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | Door.INTERACT_LAYER)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	looked_at = null if hit.is_empty() else _find_interactable(hit["collider"])

	var on_item: Grabbable = null
	if player != null and player.grabber != null and is_instance_valid(player.grabber.looked_at):   # mógł się właśnie rozbić
		on_item = player.grabber.looked_at
	if looked_at == null and not (on_item != null and on_item.loot != ""):      # E na drobiazgu = do kieszeni
		looked_at = Storage.aim(get_tree(), from, (to - from).normalized(), reach,
				from.distance_to(hit["position"]) if not hit.is_empty() else reach)

	if looked_at == null and player != null and not player.grabber.is_holding():      # piłka: na celowniku albo przy nogach
		looked_at = on_item if on_item is KickBall else (KickBall.at_feet(player) if on_item == null else null)

	if player != null and player.gear != null and player.gear.couch != null:
		looked_at = null
	if player != null and (player.cuffed or player.minigame != null or HeistWork.busy(player) != null):
		looked_at = null
	if looked_at != null and not _spent and Input.is_action_just_pressed("interact"):
		looked_at.interact()
		if player != null:
			player.show_act("use")


func _find_interactable(collider: Object) -> Node:
	var node := collider as Node
	if node is Grabbable and (node as Grabbable).gear != null and (node as Grabbable).gear.interact_text() != "":
		return (node as Grabbable).gear  # taśma, wózek pod spodem
	while node != null and node != get_tree().current_scene:
		if node.has_method("interact") and node.has_method("interact_text"):
			return node if String(node.interact_text()) != "" else null
		node = node.get_parent()
	return null
