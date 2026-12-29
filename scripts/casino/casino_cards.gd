class_name CasinoCards
extends Node3D
## Karty na stole: przylatują z sabota i odwracają się w locie. Klucz = miejsce na stole, wartość 0-51 albo -1 (rewers).

const SIZE := Vector2(0.112, 0.157)
const FLY: float = 0.38

static var _mat: StandardMaterial3D

var shoe := Vector3(0.78, 0.86, -0.10)
var game: CasinoGame
var big: float = 1.0                           ## karty większe niż zwykle
var _cards: Dictionary = {}                    ## klucz -> {node, face, card, to, t, from, up}


static func make(p_game: CasinoGame) -> CasinoCards:
	var c := CasinoCards.new()
	c.game = p_game
	p_game.add_child(c)
	return c


## Prostokąt obrazka karty w atlasie karty.png (13 x 5; piąty wiersz = rewers).
static func uv(card: int) -> Rect2:
	var cell := Vector2(1.0 / 13.0, 0.2)
	return Rect2(Vector2(card / 4 if card >= 0 else 0, card % 4 if card >= 0 else 4) * cell, cell)


static func _quad(card: int, back: bool) -> ArrayMesh:
	if _mat == null:
		_mat = CasinoGame.paper("karty")
		_mat.roughness = 0.55
	var r: Rect2 = uv(card)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y: float = -0.0006 if back else 0.0006
	for k: Vector2 in ([Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)] if back else [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]):
		st.set_normal(Vector3.DOWN if back else Vector3.UP)
		st.set_uv(r.position + Vector2(1.0 - k.x if back else k.x, k.y) * r.size)
		st.add_vertex(Vector3((k.x - 0.5) * SIZE.x, y, (k.y - 0.5) * SIZE.y))
	st.set_material(_mat)
	return st.commit()


## Kładzie kartę `card` na miejscu; ta sama karta drugi raz nic nie robi, odkryta zakryta się odwraca.
func lay(id: Variant, card: int, at: Vector3, delay: float = 0.0) -> void:
	if _cards.has(id):
		var old: Dictionary = _cards[id]
		old["to"] = at
		if old["card"] != card:
			old["card"] = card
			(old["face"] as MeshInstance3D).mesh = _quad(card, false)
			old["t"] = FLY * 0.45 - delay
			old["from"] = at
			game.play("karta", at, -6.0)
		return
	var n := Node3D.new()
	n.scale = Vector3(big, 1.0, big)
	add_child(n)
	var face := MeshInstance3D.new()
	face.mesh = _quad(card, false)
	n.add_child(face)
	var back := MeshInstance3D.new()
	back.mesh = _quad(-1, true)
	n.add_child(back)
	n.position = shoe
	n.visible = delay <= 0.0
	_cards[id] = {"node": n, "face": face, "card": card, "to": at, "from": shoe, "t": -delay, "said": false}


func clear() -> void:
	for id: Variant in _cards:
		_cards[id]["node"].queue_free()
	_cards.clear()


func _process(delta: float) -> void:
	for id: Variant in _cards:
		var c: Dictionary = _cards[id]
		if c["t"] >= FLY and c["node"].position == c["to"]:
			continue
		c["t"] += delta
		var n: Node3D = c["node"]
		n.visible = c["t"] >= 0.0
		if not n.visible:
			continue
		if not c["said"]:
			c["said"] = true
			game.play("karta", c["to"], -7.0, randf_range(0.92, 1.1))
		var k: float = clampf(c["t"] / FLY, 0.0, 1.0)
		var s: float = 1.0 - pow(1.0 - k, 2.0)
		n.position = (c["from"] as Vector3).lerp(c["to"], s) + Vector3.UP * 0.09 * sin(k * PI)
		n.rotation = Vector3(0, (1.0 - s) * 1.3, PI * (1.0 - smoothstep(0.45, 0.95, k)))
		n.scale = Vector3(big, 1.0, big)
		if k >= 1.0:
			n.position = c["to"]
