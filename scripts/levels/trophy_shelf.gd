class_name TrophyShelf
extends Node3D
## Półka pamiątek w biurze (PLAN_PROGRESJI.md): figurka za pierwsze 5★ w każdym budynku (Company.chronicle["houses"]). Stoi od rangi 6
## ("rule:shelf"), ale liczy też opinie sprzed niej. Bez sieci: u każdego gracza wynika ze stanu firmy.
## Układ: środek deski przy ścianie, +X w prawo wzdłuż ściany, +Z do pokoju.

const MEBLE: String = "res://assets/models/meble/%s.glb"
const ZAB: String = "res://assets/models/zlecenia/%s.glb"
## budynek -> [katalog, model, nazwa figurki, obrót]. Kolejność na półce od lewej, taka jak rangi.
const TROPHIES: Array = [
	["babcia", ZAB, "zab_kot_rudy", "The Redhead From Number Seven", 0.5], ["mikro", MEBLE, "walizka", "An Apartment in a Suitcase", 0.3],
	["willa", MEBLE, "flaming", "Flamingo, 2M Followers", 0.6], ["klub", MEBLE, "kula_disco", "The Last Ball", 0.0],
	["zlomowisko", ZAB, "zab_magnes", "Junk Magnet", 0.4], ["galeria", MEBLE, "banan_na_tasmie", "Banana (Original)", 0.0],
	["startup", MEBLE, "jednorozec", "Unicorn, Post-Bankruptcy", 0.8], ["tesciowa", MEBLE, "krasnal", "The Mother-in-Law's Gnome", 0.2],
	["winda", MEBLE, "akordeon", "Chairman Lenny's Accordion", 0.3],
	["magazyn", MEBLE, "skrzynia_tykajaca", "Crate (Not Ticking)", 0.4], ["rozwod", MEBLE, "puchar", "Challenge Cup: Hers, His", 0.0],
	["chlodnia", MEBLE, "pingwin_roman", "Roman, to Scale", 0.2], ["fabryka_postep", MEBLE, "zloty_trybik", "Golden Cog, 1974", 0.0],
	["dom_pogrzebowy", MEBLE, "urna", "Urn (Not Coffee)", 0.0], ["sklep_zoologiczny", MEBLE, "klatka_chomik", "Retired Hamster", 0.3],
	["czwarte", MEBLE, "globus", "Globe From the Fourth Floor", 0.0], ["silownia", MEBLE, "kettlebell", "Kettlebell (Pocket-Sized)", 0.2],
	["stary_dwor", MEBLE, "kufer_mimik", "Mimic, Do Not Touch", 0.3],
]
const STEP: float = 0.22
const BOARDS: int = 3                  ## tyle desek obok siebie (assets/models/sklep/polka.glb, 1,6 m)
const BOARD: float = 0.825             ## skala deski: 3 x 1,32 m = 18 miejsc
const FIT := Vector3(0.2, 0.25, 0.24)
const INK := Color("2a2320")

var _things: Node3D
var _shown: Array = []


func _ready() -> void:
	Company.changed.connect(refresh)
	refresh()


## Ile figurek już stoi.
static func count() -> int:
	return TROPHIES.filter(func(t: Array) -> bool: return int(Company.house_log(t[0])["stars"]) >= 5).size()


func refresh() -> void:
	var now: Array = [Company.is_open("rule:shelf"), Company.rank()] + TROPHIES.map(func(t: Array) -> bool: return int(Company.house_log(t[0])["stars"]) >= 5)
	if now == _shown:
		return
	_shown = now
	if _things != null:
		_things.queue_free()
	_things = Node3D.new()
	add_child(_things)
	if not now[0]:
		return
	for k in BOARDS:
		var board: Node3D = (load("res://assets/models/sklep/polka.glb") as PackedScene).instantiate()
		_things.add_child(board)
		board.scale = Vector3.ONE * BOARD
		board.position.x = (k - (BOARDS - 1) * 0.5) * 1.6 * BOARD
	for i in TROPHIES.size():
		_place(i, now[i + 2])
	_sign("SOUVENIRS  %d of %d" % [count(), TROPHIES.size()])
	_join.call_deferred()   # półka dostaje swoje miejsce dopiero po wejściu do sceny


## Figurki to razem 150 powierzchni: wspólny cień i jedna siatka na materiał.
func _join() -> void:
	var parts: Array[MeshInstance3D] = []
	parts.assign(_things.find_children("*", "MeshInstance3D", true, false))
	RenderTuning.merge_shadow(_things, parts, 0.1, LampGate.room_layer)
	for mi: MeshInstance3D in parts:
		RenderTuning.set_range(mi, RenderTuning.INTERIOR_RANGE)
	RenderTuning.join(_things, parts, func(_at: Vector3) -> int: return 0)


func _place(i: int, have: bool) -> void:
	var t: Array = TROPHIES[i]
	var title: String = ProgressCatalog.HOUSES[t[0]]
	var spot := Spot.new()
	spot.position = Vector3((i - (TROPHIES.size() - 1) * 0.5) * STEP, 0.0, 0.15)
	_things.add_child(spot)
	if not have:
		spot.text = "Empty spot: 5★ for \"%s\"" % title if Company.is_open("house:" + String(t[0])) else "Empty spot: you don't know this address yet"
		var ring := MeshInstance3D.new()          # kółko w kurzu
		var disc := CylinderMesh.new()
		disc.top_radius = 0.07
		disc.bottom_radius = 0.07
		disc.height = 0.002
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.13, 0.08, 0.05, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		disc.material = mat
		ring.mesh = disc
		ring.position.y = 0.004
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spot.add_child(ring)
		return
	spot.text = "%s (%s, 5★)" % [t[3], title]
	var model: Node3D = (load(String(t[1]) % t[2]) as PackedScene).instantiate()
	spot.add_child(model)
	var b: AABB = GearFx.mesh_bounds(model)
	var turned: AABB = (Transform3D(Basis(Vector3.UP, t[4]), Vector3.ZERO) * b).abs()
	var k: float = minf(FIT.x / turned.size.x, minf(FIT.y / turned.size.y, FIT.z / turned.size.z))
	model.transform = Transform3D(Basis(Vector3.UP, t[4]).scaled(Vector3.ONE * k), -Vector3(turned.get_center().x, turned.position.y, turned.get_center().z) * k)


## Żółta tabliczka wisząca pod przednią krawędzią deski.
func _sign(text: String) -> void:
	var at := Vector3(0, -0.13, 0.35 * BOARD - 0.02)
	for part: Array in [[Vector3(0.94, 0.15, 0.02), INK, 0.0], [Vector3(0.9, 0.11, 0.02), Color("f2c230"), 0.004]]:
		var plate := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[1]
		mat.roughness = 0.75
		mesh.material = mat
		plate.mesh = mesh
		plate.position = at + Vector3(0, 0, float(part[2]))
		_things.add_child(plate)
	var l := Label3D.new()
	l.font = UITheme.hud_font(900)
	l.font_size = 60
	l.pixel_size = 0.0013
	l.outline_size = 0
	l.modulate = INK
	l.text = text
	l.position = at + Vector3(0, 0, 0.0155)
	_things.add_child(l)


## Miejsce na półce: podpis figurki po spojrzeniu na nią.
class Spot extends StaticBody3D:
	var text: String = ""

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.21, 0.26, 0.24)
		cs.shape = box
		cs.position.y = 0.13
		add_child(cs)

	func interact_text() -> String:
		return text

	func interact() -> void:
		pass
