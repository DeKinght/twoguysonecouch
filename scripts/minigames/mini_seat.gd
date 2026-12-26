class_name MiniSeat
extends StaticBody3D
## Miejsce na E, przy którym siada się do minigierki (MiniGame). Gra ma ich tyle, ile rzeczy do wzięcia.

var game: MiniGame
var seat: int = -1        ## -1 = pierwsze wolne


static func make(p_game: MiniGame, at: Vector3, size: Vector3, p_seat: int = -1, solid: bool = false) -> MiniSeat:
	var s := MiniSeat.new()
	s.game = p_game
	s.seat = p_seat
	s.collision_layer = Door.INTERACT_LAYER | (1 if solid else 0)
	s.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	s.add_child(cs)
	s.position = at
	p_game.add_child(s)
	return s


func interact_text() -> String:
	return game.seat_text(seat)


func interact() -> void:
	game.join(seat)
