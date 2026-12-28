class_name Wardrobe
extends StaticBody3D
## Garderoba w pokoju pracowniczym (E): otwiera edycję postaci (OutfitScreen). Ekran jest tylko u tego gracza,
## więc może z niej korzystać kilka osób naraz.

var size: Vector3 = Vector3.ONE
var _screen: OutfitScreen


func _init() -> void:
	collision_layer = Door.INTERACT_LAYER  # widzi ją tylko promień E, blokują bryły mebla
	collision_mask = 0


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	add_child(cs)


func interact_text() -> String:
	return "Change clothes"


func interact() -> void:
	var player: Player = Net.get_player(multiplayer.get_unique_id())
	if player == null or is_instance_valid(_screen):
		return
	_screen = OutfitScreen.new()
	_screen.player = player
	add_child(_screen)
