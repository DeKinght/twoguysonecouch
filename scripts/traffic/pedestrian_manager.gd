class_name PedestrianManager
extends Node3D
## Piesi na chodnikach całego miasta: najwięcej w śródmieściu, najmniej w dzielnicy przemysłowej. W każdej dzielnicy
## widać kogo innego (DISTRICT_TASTE): robotnik kręci się po przemysłowej, turysta po śródmieściu, babcia po przedmieściach.
##
## Jak ruch uliczny (TrafficManager): HOST liczy wszystko, pojawia pieszych poza wzrokiem graczy
## (SPAWN_MIN..SPAWN_MAX od któregoś z nich) i zabiera tych, których nikt nie widzi i są daleko.
## Klienci dostają pojawienie / zniknięcie i migawki stanu 15x/s (interpolacja z opóźnieniem).
##
## PASY: pieszy czeka przy krawężniku (zebra_join), kierowcy, którzy zdążą spokojnie wyhamować,
## stają przed pasami (TrafficCar._zebra_speed), a pieszy wchodzi na jezdnię dopiero, gdy każde
## nadjeżdżające auto stoi / hamuje albo jest jeszcze daleko (crossing_clear). Na jezdni pieszy
## jest przeszkodą dla aut (add_obstacles) - jak gracz.
##
## ZDERZENIA (gracz -> pieszy) wykrywa gracz u siebie i zgłasza hostowi (request_*), host
## przewraca pieszego u wszystkich (_rpc_knock). Auta i van przewracają pieszych na hoście.

const SNAP_INTERVAL: float = 1.0 / 15.0
const RENDER_DELAY: float = 0.12
const SNAP_CHUNK: int = 24
const SPAWN_MIN: float = 22.0
const SPAWN_MAX: float = 65.0
static var VIS_FAR: float:         ## dalej pieszego i tak nie widać - znika
	get:
		return Settings.fog_far - 20.0
const KEEP_NEAR: float = 16.0      ## bliżej gracza pieszy nigdy nie znika
const UNSEEN_TIME: float = 3.0
const RECYCLE_DIST: float = 75.0   ## niewidoczny dalej niż to znika po UNSEEN_TIME...
const UNSEEN_MAX: float = 15.0     ## ...a bliżej (ale > KEEP_NEAR) po tylu sekundach
## Wbiegnięcie w pieszego z taką prędkością zbliżania [m/s] go przewraca (wolniej - odpycha).
const KNOCK_CLOSING: float = 5.5
## Lżejsze otarcie (wolniej niż tyle) pieszego nie przesuwa - tylko blokuje gracza.
const SHOVE_MIN: float = 1.2
## Wejście w leżącego: największy impuls na kawałek ciała [N*s] i ułamek prędkości gracza,
## jaki dostają kawałki pod nogami (ragdoll pieszego jest ciężki - nie odfruwa).
const RAG_PUSH_MAX: float = 3.5
const RAG_KICK_SCALE: float = 0.2
## Przewracanie łańcuchowe (host): świeżo przewrócone ciało (pieszy albo gracz) wpada w stojącego
## pieszego. Tak długo po upadku ciało jeszcze przewraca [s]; kawałek szybciej niż CHAIN_KNOCK
## [m/s] i razem pęd >= CHAIN_MOMENTUM [kg*m/s] - przewraca, wolniej - tylko odpycha.
const CHAIN_AGE: float = 2.0
const CHAIN_KNOCK: float = 1.5
const CHAIN_MOMENTUM: float = 22.0
const CHAIN_SHOVE: float = 0.5
## Stojący gracz, w którego wpada ciało: potknięcie / gleba od tej prędkości kawałka [m/s].
const CHAIN_PLAYER_STUMBLE: float = 2.2
const CHAIN_PLAYER_KNOCK: float = 4.5
## Pasy: połowa szerokości zebry wzdłuż jezdni [m] i zapas czasu na przejście [s].
const ZEBRA_HALF: float = 1.6
const CROSS_MARGIN: float = 2.5

static var instance: PedestrianManager = null

var gen: WorldGenerator
var traffic: TrafficManager
var graph := SidewalkGraph.new()
var peds: Dictionary = {}          ## id -> Pedestrian
var time: float = 0.0
var _zebra: Dictionary = {}        ## moduł z pasami -> {pieszy: true} (czekają albo idą)
var _spawn_nodes := PackedInt32Array()
var _node_busy := PackedByteArray()  ## węzeł chodnika -> 2 śródmieście, 1 przedmieścia, 0 przemysłowa
## Poza śródmieściem limit pieszych jest mniejszy (ułamek), a nowi rzadziej pojawiają się poza nim.
const QUIET_SHARE: float = 0.65
const QUIET_SPAWN_SKIP: float = 0.4
## Dzielnica przemysłowa: jeszcze mniej pieszych (hale, place, płoty - nikt tam nie spaceruje), głównie drogowcy.
const INDUSTRY_SHARE: float = 0.38
const INDUSTRY_SPAWN_SKIP: float = 0.7
## Kogo gdzie widać: [przemysłowa, przedmieścia, śródmieście] (kolejność jak w _node_busy) - tyle razy częściej niż wynika
## z Pedestrian.VARIANTS "share". 0 = ten rodzaj się tam nie pojawia i sam tam nie wchodzi.
const DISTRICT_TASTE: Dictionary = {
	"ziomek": [0.8, 1.0, 1.0],
	"kark": [1.2, 0.9, 0.9],
	"babcia": [0.0, 1.6, 0.7],
	"grubas": [0.5, 1.4, 0.8],
	"nerd": [0.0, 1.0, 1.2],
	"tonya": [0.15, 1.1, 1.1],
	"boss": [0.7, 0.7, 1.1],
	"taryfiarz": [0.6, 0.7, 1.4],
	"turysta": [0.0, 0.4, 1.9],
	"wazniak": [0.15, 0.6, 1.7],
	"janusz": [1.3, 0.8, 1.1],
	"influ": [0.0, 0.5, 1.7],
	"mafiozo": [1.0, 0.6, 1.1],
	"dziadek": [0.0, 1.3, 0.9],
	"diler": [1.3, 1.0, 0.8],
	"zul": [1.2, 0.7, 1.1],
	"robotnik": [6.0, 0.7, 0.25],
	"brygadzista": [4.0, 0.45, 0.15],
	"kamerdyner": [0.0, 0.0, 0.0],
	"pimp": [0.0, 0.0, 0.45],
	"moherowa": [0.0, 1.6, 0.7],
	"profesor": [0.0, 1.2, 1.2],
	"listonosz": [0.0, 1.6, 0.12],
	"gliniarz": [0.8, 0.6, 1.4],
}
var _graph_ready: bool = false
var _rng := RandomNumberGenerator.new()
var _next_id: int = 1
var _peers: Array[int] = []
var _snap_timer: float = 0.0
var _vis_timer: float = 0.12   ## nie w tym samym kroku fizyki, co widoczność aut
var _spawn_timer: float = 0.0
var _push_last: Dictionary = {}    ## id pieszego -> czas ostatniego zgłoszenia (gracz)
var _chain_last: Dictionary = {}   ## [kto, w kogo, rodzaj] -> czas ostatniego zderzenia (przewracanie łańcuchowe)
var _clock_offset: float = -INF
var _synced: bool = false
var _request_timer: float = 0.5
## Złodziej-przechodzień (PedThief) - raz na jakiś czas kradnie małą rzecz z ulicy.
var thief: PedThief
## Rozmowy i humory przechodniów (gadanie z ekipą, złość po popchnięciu, oddawanie, komentarze).
var social: PedSocial


func _ready() -> void:
	instance = self
	_warm()
	_rng.randomize()
	prepare_refs()
	traffic.peds = self
	thief = PedThief.new()
	thief.name = "Thief"
	thief.manager = self
	add_child(thief)
	social = PedSocial.new()
	social.name = "Social"
	social.manager = self
	add_child(social)
	if multiplayer.is_server():
		Net.peer_left.connect(func(peer: int) -> void: _peers.erase(peer))
	if is_host():
		graph.build(gen)
		# Kolizje miasta trafiają do świata fizyki z opóźnieniem - sprawdzamy chodniki chwilę później.
		await get_tree().physics_frame
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		graph.prune(get_world_3d().direct_space_state, 1 | GardenProps.PROP_LAYER)
		_spawn_nodes = graph.spawn_nodes()
		_node_busy.resize(graph.pos.size())
		for i in graph.pos.size():
			var q: Vector3 = graph.pos[i]
			match gen._district_at(Vector2(q.x, q.z)):
				WorldGenerator.COMMERCIAL:
					_node_busy[i] = 2
				WorldGenerator.INDUSTRIAL:
					_node_busy[i] = 0
				_:
					_node_busy[i] = 1
		_merge_pockets()
		_find_benches()
		_find_mailboxes()
		_graph_ready = true


## Skrawek dzielnicy krótszy niż POCKET (dwa domy między sklepami) liczy się do sąsiedniej. Kto pasuje tylko do takiego skrawka, chodził
## po nim tam i z powrotem bez końca, bo na każdej granicy zawracał (pick_next).
const POCKET: float = 110.0        ## [m] chodnika

func _merge_pockets() -> void:
	var seen := PackedByteArray()
	seen.resize(graph.pos.size())
	for i in graph.pos.size():
		if seen[i] != 0 or (graph.adj[i] as Array).is_empty():
			continue
		var kind: int = _node_busy[i]
		var spot := PackedInt32Array([i])
		var around: Array[int] = [0, 0, 0]
		var long: float = 0.0
		seen[i] = 1
		var k: int = 0
		while k < spot.size():
			var a: int = spot[k]
			k += 1
			for b: int in graph.adj[a]:
				if _node_busy[b] != kind:
					around[_node_busy[b]] += 1
					continue
				long += graph.pos[a].distance_to(graph.pos[b]) * 0.5
				if seen[b] == 0:
					seen[b] = 1
					spot.append(b)
		var most: int = around.max()
		if long < POCKET and most > 0:
			for a: int in spot:
				_node_busy[a] = around.find(most)


## Teczki, reklamówki, telefony i kapelusze w każdym kolorze budują się raz. Bez tego robił to pierwszy przechodzień, który takie
## miał - w środku gry, po kilkanaście milisekund (przycięcie). Tu przykrywa to ekran wczytywania.
static func _warm() -> void:
	for c: Color in Briefcase.COLORS:
		Briefcase._mesh_for(c)
	for i in CarrierBag.PAINTS.size():
		CarrierBag._bag_mesh(i)
	for i in CarrierBag.CANS.size():
		CarrierBag._can_mesh(i)
	for i in ShoppingNet.STRINGS.size():
		ShoppingNet._net_mesh(i)
	for i in ShoppingNet.FRUIT.size():
		ShoppingNet._fruit_mesh(i)
	PedMail.mesh_of(0)
	PedCop.warm()
	for c: Color in SelfiePhone.CASES + SelfiePhone.PLAIN:
		SelfiePhone._mesh_for(c)
	SelfiePhone._flash_mesh()
	for v in Pedestrian.VARIANTS.size():
		if Pedestrian.VARIANTS[v].get("rare", false):
			continue
		if Pedestrian.VARIANTS[v].has("cane"):
			WalkingCane.warm(float(Pedestrian.VARIANTS[v]["height"]) * Pedestrian.SCALE, Pedestrian.VARIANTS[v]["cane"])
		for look in 24 if Pedestrian.VARIANTS[v]["name"] in PedLook.HATS else 8:
			var model: Node3D = Pedestrian.make_visual(v)
			PedLook.apply(model, v, look)
			model.free()


func _exit_tree() -> void:
	if instance == self:
		instance = null


func is_host() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()


## Pozy odniesienia do wstawania (pierwsze klatki animacji) i stania (Pedestrian.refs). Rzadkich (kamerdyner) dopiero, gdy któryś się zjawi.
func prepare_refs(rare: bool = false) -> void:
	for variant in Pedestrian.VARIANTS.size():
		if Pedestrian.refs.has(variant) or Pedestrian.VARIANTS[variant].get("rare", false) and not rare:
			continue
		var refs: Dictionary = {}
		var v: Node3D = Pedestrian.make_visual(variant)
		v.visible = false
		add_child(v)
		var sk := v.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var ap := v.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var hb: int = sk.find_bone("mixamorig_Hips")
		var hd: int = sk.find_bone("mixamorig_Head")
		var inv: Transform3D = global_transform.affine_inverse()
		for kind in Pedestrian.GETUP.size():
			var g: Array = Pedestrian.getup_clip(variant, kind)
			ap.play(g[0])
			ap.seek(g[1], true)
			var hips: Vector3 = inv * (sk.global_transform * sk.get_bone_global_pose(hb).origin)
			var head: Vector3 = inv * (sk.global_transform * sk.get_bone_global_pose(hd).origin)
			refs[kind] = [hips, Vector2(head.x - hips.x, head.z - hips.z)]
		ap.play(Pedestrian.CLIP_IDLE)
		ap.seek(0.0, true)
		var ht: Transform3D = inv * sk.global_transform * sk.get_bone_global_pose(hb)
		refs["stand"] = [ht.origin, Vector2(ht.basis.z.x, ht.basis.z.z)]
		Pedestrian.refs[variant] = refs
		v.queue_free()


func _physics_process(delta: float) -> void:
	time += delta
	if not is_host():
		_client_tick(delta)
		return
	if not _graph_ready:
		return
	_build_grid()
	for ped: Pedestrian in peds.values():
		ped.paced_tick(delta)
	_chain_hits()
	thief.host_tick(delta)
	social.host_tick(delta)
	_vis_timer -= delta
	if _vis_timer <= 0.0:
		_vis_timer = 0.25
		_update_visibility(0.25)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var limit: int = _limit()
		_spawn_timer = 0.15 if peds.size() < limit * 0.5 else 0.5
		if peds.size() < limit:
			_try_spawn()
	_snap_timer -= delta
	if _snap_timer <= 0.0:
		_snap_timer = SNAP_INTERVAL
		_send_snapshot()


# --- Siatka sąsiedztwa (omijanie się pieszych bez sprawdzania wszystkich par) ------------------

const GRID_CELL: float = 2.0
var _grid: Dictionary = {}  ## Vector2i(komórka) -> Array[Pedestrian] (stojący)


func _build_grid() -> void:
	_grid.clear()
	for ped: Pedestrian in peds.values():
		if not ped.is_standing():
			continue
		var c := Vector2i(floori(ped.global_position.x / GRID_CELL), floori(ped.global_position.z / GRID_CELL))
		if not _grid.has(c):
			_grid[c] = []
		(_grid[c] as Array).append(ped)


## Stojący piesi w okolicy `p` (komórki 3x3 - co najmniej 2 m w każdą stronę).
func peds_near(p: Vector3) -> Array:
	var out: Array = []
	var c := Vector2i(floori(p.x / GRID_CELL), floori(p.z / GRID_CELL))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell: Array = _grid.get(c + Vector2i(dx, dz), [])
			if not cell.is_empty():
				out.append_array(cell)
	return out


# --- Pojawianie się i znikanie (host) -----------------------------------------------------------

static func _points(p: Vector3) -> Array[Vector3]:
	return [p + Vector3(0, 0.6, 0), p + Vector3(0, 1.3, 0)]


func _try_spawn() -> void:
	if traffic._views.is_empty() or _spawn_nodes.is_empty():
		return
	var anchor: Vector3 = traffic._views[_rng.randi_range(0, traffic._views.size() - 1)][0]
	if _rng.randf() < BENCH_SPAWN and _spawn_seated(anchor):
		return
	for attempt in 16:
		var n: int = _spawn_nodes[_rng.randi_range(0, _spawn_nodes.size() - 1)]
		if _rng.randf() < [INDUSTRY_SPAWN_SKIP, QUIET_SPAWN_SKIP, 0.0][_node_busy[n]]:
			continue
		var p: Vector3 = graph.pos[n]
		var d: float = Vector2(p.x - anchor.x, p.z - anchor.z).length()
		if d < SPAWN_MIN or d > SPAWN_MAX or traffic._nearest_player_dist(p) < SPAWN_MIN * 0.8:
			continue
		var free: bool = true
		for o: Pedestrian in peds.values():
			if o.global_position.distance_squared_to(p) < 9.0:
				free = false
				break
		if not free or traffic.seen_by_anyone(_points(p)):
			continue
		_spawn(n)
		return


## Jak chętnie ten rodzaj bywa w dzielnicy (0 przemysłowa, 1 przedmieścia, 2 śródmieście).
static func taste(variant: int, place: int) -> float:
	return DISTRICT_TASTE[Pedestrian.VARIANTS[variant]["name"]][place]


## Numer dla nowego przechodnia. Rodzaj wynika z numeru (Pedestrian.variant_for), więc pasującego do dzielnicy szukamy,
## przeskakując kolejne numery - dzięki temu w sieci nie trzeba nic dosyłać.
func _take_id(place: int) -> int:
	var most: float = 0.0
	for v in Pedestrian.VARIANTS.size():
		most = maxf(most, taste(v, place))
	var id: int = _next_id
	for attempt in 200:
		id = _next_id
		_next_id += 1
		var v: int = Pedestrian.variant_for(id)
		if Night.active and Pedestrian.VARIANTS[v].get("mail", false):
			continue                          # po nocy poczty nikt nie roznosi
		if _rng.randf() * most < taste(v, place):
			break
	return id


## Czy ten pieszy pójdzie w stronę węzła `n` (nie wychodzi z siebie do dzielnicy, w której go nie widać).
func fits(ped: Pedestrian, n: int) -> bool:
	return n >= _node_busy.size() or taste(ped.variant, _node_busy[n]) > 0.0


func _spawn(n: int) -> Pedestrian:
	var id: int = _take_id(_node_busy[n])
	var p: Vector3 = graph.pos[n]
	var ped: Pedestrian = _create(id, p, 0.0)
	# Każdy idzie trochę innym tempem i trochę inaczej trzyma się chodnika.
	ped.speed_base = _rng.randf_range(0.8, 1.2) * Pedestrian.WALK_SPEED * ped.pace()
	ped.side = _rng.randf_range(0.2, 0.45)
	ped.node_a = n
	ped.node_b = ped.pick_next(-1, n)
	ped.node_c = ped.pick_next(n, ped.node_b)
	var y: float = ped.ground_at(p + Vector3.UP * 0.5)
	if y > -INF:
		ped.global_position.y = y
		ped._ground_y = y
	if ped.node_b >= 0:
		var dir: Vector3 = graph.pos[ped.node_b] - p
		ped.rotation.y = atan2(-dir.x, -dir.z)
	for peer in _peers:
		_rpc_spawn.rpc_id(peer, id, ped.global_position, ped.rotation.y, time)
	return ped


# --- Ławki (host) ---------------------------------------------------------------------------------

const BENCH_SPAWN: float = 0.2     ## tak często nowy przechodzień od razu siedzi na ławce
const BENCH_CELL: float = 8.0
var _benches: Dictionary = {}      ## Vector2i(komórka) -> Array[ParkBench]
var _all_benches: Array[ParkBench] = []


func _find_benches() -> void:
	for b: ParkBench in gen.props.benches.values():
		var c := Vector2i(floori(b.global_position.x / BENCH_CELL), floori(b.global_position.z / BENCH_CELL))
		if not _benches.has(c):
			_benches[c] = []
		(_benches[c] as Array).append(b)
		_all_benches.append(b)


var _boxes: Dictionary = {}        ## Vector2i(komórka) -> Array: [numer w GardenProps, gdzie stanąć, skrzynka]
var _mail_edge: Dictionary = {}    ## Vector2i(węzeł, węzeł) odcinka chodnika -> numery skrzynek przy nim
var mail_done: Dictionary = {}     ## numer skrzynki -> kiedy listonosz tam był
const MAIL_HOPS: int = 40          ## tyle odcinków naprzód szuka czekających skrzynek


func _find_mailboxes() -> void:
	for b: Array in gen.props.frames_of(PedMail.BOXES):
		var t: Transform3D = b[1]
		var stand: Vector3 = t.origin + t.basis.z.normalized() * PedMail.STAND     # przodem do ulicy
		var c := Vector2i(floori(stand.x / BENCH_CELL), floori(stand.z / BENCH_CELL))
		if not _boxes.has(c):
			_boxes[c] = []
		(_boxes[c] as Array).append([b[0], stand, t.origin])
	for a in graph.pos.size():
		for b: int in graph.adj[a]:
			if b < a or graph.is_crossing(a, b):
				continue
			var p: Vector3 = graph.pos[a]
			var q: Vector3 = graph.pos[b]
			var n: int = maxi(1, ceili(p.distance_to(q) / BENCH_CELL))
			var on: Array[int] = []
			for i in n + 1:
				for m: Array in mailboxes_near(p.lerp(q, float(i) / n)):
					if not on.has(m[0]) and Geometry3D.get_closest_point_to_segment(m[1], p, q).distance_to(m[1]) < PedMail.SEEK:
						on.append(m[0])
			if not on.is_empty():
				_mail_edge[Vector2i(a, b)] = on


## Listonosz na rogu `at` (przyszedł z `prev`): w którą stronę najbliżej do skrzynki, w której jeszcze nie ma listu; -1 - nigdzie.
## Po drodze może przejść przez każdą dzielnicę. Zawraca tylko wtedy, gdy przed nim nie ma już nic.
func mail_way(prev: int, at: int) -> int:
	var on: int = _mail_ahead(at, prev, -1)
	return on if on >= 0 or prev < 0 else _mail_ahead(at, -1, prev)


## Szuka wszerz od `at`: bez `skip`, a gdy podane `only` - tylko w tamtą stronę.
func _mail_ahead(at: int, skip: int, only: int) -> int:
	var seen: Dictionary = {at: true}
	var line: Array = []                                    # [skąd, dokąd, pierwszy krok]
	for n: int in graph.adj[at]:
		if n != skip and (only < 0 or n == only):
			line.append([at, n, n])
	for hop in MAIL_HOPS:
		var next: Array = []
		for s: Array in line:
			for box: int in _mail_edge.get(Vector2i(mini(s[0], s[1]), maxi(s[0], s[1])), []):
				if not mail_served(box):
					return s[2]
		for s: Array in line:
			if seen.has(s[1]):
				continue
			seen[s[1]] = true
			for n: int in graph.adj[s[1]]:
				if not seen.has(n):
					next.append([s[1], n, s[2]])
		if next.is_empty():
			break
		line = next
	return -1


## Zegar hosta (u gościa z poprawką) - dla rzeczy, które mają być u wszystkich takie same.
func host_now() -> float:
	return time + (_clock_offset if _clock_offset > -INF else 0.0)


## Skrzynki na listy w okolicy (komórki 3x3).
func mailboxes_near(p: Vector3) -> Array:
	var out: Array = []
	var c := Vector2i(floori(p.x / BENCH_CELL), floori(p.z / BENCH_CELL))
	for x in range(-1, 2):
		for z in range(-1, 2):
			out.append_array(_boxes.get(c + Vector2i(x, z), []))
	return out


func mail_served(box: int) -> bool:
	return mail_done.has(box) and time - float(mail_done[box]) < PedMail.SERVED


## Ławki w okolicy (komórki 3x3 - co najmniej 8 m w każdą stronę).
func benches_near(p: Vector3) -> Array:
	var out: Array = []
	var c := Vector2i(floori(p.x / BENCH_CELL), floori(p.z / BENCH_CELL))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append_array(_benches.get(c + Vector2i(dx, dz), []))
	return out


## Jaka część przechodniów siedzi albo właśnie idzie usiąść.
func seated_share() -> float:
	var n: int = 0
	for ped: Pedestrian in peds.values():
		if ped.sit.bench != null:
			n += 1
	return float(n) / maxf(peds.size(), 6.0)


func _spawn_seated(anchor: Vector3) -> bool:
	if _all_benches.is_empty() or seated_share() >= PedSit.MOST:
		return false
	for attempt in 12:
		var b: ParkBench = _all_benches[_rng.randi_range(0, _all_benches.size() - 1)]
		var p: Vector3 = b.global_position
		var d: float = Vector2(p.x - anchor.x, p.z - anchor.z).length()
		if d < SPAWN_MIN or d > SPAWN_MAX or traffic._nearest_player_dist(p) < SPAWN_MIN * 0.8 or traffic.seen_by_anyone(_points(p)):
			continue
		var n: int = graph.nearest(p, 40.0)
		if n < 0:
			return false
		var id: int = _take_id(_node_busy[n])
		var ped: Pedestrian = _create(id, p, 0.0)
		if not ped.sit.take(b, false):
			_despawn(id)
			return false
		ped.speed_base = _rng.randf_range(0.8, 1.2) * Pedestrian.WALK_SPEED * ped.pace()
		ped.side = _rng.randf_range(0.2, 0.45)
		ped.node_b = n
		ped.node_c = ped.pick_next(-1, n)
		var y: float = ped.ground_at(b.to_global(b.front(ped.sit.seat)) + Vector3.UP * 0.5)
		ped._ground_y = y if y > -INF else p.y
		ped.sit.start()
		for peer in _peers:
			_rpc_spawn.rpc_id(peer, id, ped.global_position, ped.rotation.y, time)
		return true
	return false


## Pieszy "na zamówienie" (klient zlecenia - JobClient): nie znika sam, nie chodzi chodnikami,
## nie zostanie złodziejem. Rodzaj i wzrost z id, jak u każdego pieszego.
func spawn_special(id: int, p: Vector3, yaw: float) -> Pedestrian:
	if peds.has(id):
		_despawn(id)
	var ped: Pedestrian = _create(id, p, yaw)
	ped.persistent = true
	ped.busy = true
	ped.has_goal = true
	ped.goal = p
	var y: float = ped.ground_at(p + Vector3.UP * 0.5)
	if y > -INF:
		ped.global_position.y = y
		ped._ground_y = y
	for peer in _peers:
		_rpc_spawn.rpc_id(peer, id, ped.global_position, yaw, time)
	return ped


## Host: robotnik drogowy (RoadSite) - zwykły przechodzień, z którym można pogadać, ale pilnuje swojej budowy.
func spawn_worker(id: int, p: Vector3, yaw: float) -> Pedestrian:
	if peds.has(id):
		_despawn(id)
	var ped: Pedestrian = _create(id, p, yaw)
	ped.works = true
	ped.busy = true
	ped.has_goal = true
	ped.goal = p
	for peer in _peers:
		_rpc_spawn.rpc_id(peer, id, p, yaw, time)
	return ped


func despawn(id: int) -> void:
	_despawn(id)


func _create(id: int, p: Vector3, yaw: float) -> Pedestrian:
	if not Pedestrian.refs.has(Pedestrian.variant_for(id)):
		prepare_refs(true)
	var ped := Pedestrian.new()
	ped.name = "Ped%d" % id
	ped.id = id
	ped.manager = self
	ped.position = p
	ped.rotation.y = yaw
	add_child(ped)
	peds[id] = ped
	return ped


func _despawn(id: int) -> void:
	if not peds.has(id):
		return
	var ped: Pedestrian = peds[id]
	ped._drop_errand()
	zebra_leave(ped)
	peds.erase(id)
	traffic._still.erase(ped)
	traffic._by_node.erase(ped)
	traffic.obstacles = traffic.obstacles.filter(func(o: Array) -> bool: return o[4] != ped)
	_push_last.erase(id)
	thief.ped_removed(ped)
	social.ped_removed(ped)
	ped.queue_free()
	if is_host():
		for peer in _peers:
			_rpc_despawn.rpc_id(peer, id)


## Ilu pieszych naraz: pełny limit z ustawień, gdy ktoś jest w śródmieściu (wieżowce, sklepy),
## mniej na przedmieściach, a najmniej, gdy wszyscy są w dzielnicy przemysłowej.
func _limit() -> int:
	var full: int = roundi(Settings.pedestrians() * (0.3 if Night.active else 1.0))
	var share: float = INDUSTRY_SHARE
	for v: Array in traffic._views:
		var e: Vector3 = v[0]
		match gen._district_at(Vector2(e.x, e.z)):
			WorldGenerator.COMMERCIAL:
				return full
			WorldGenerator.SUBURBAN:
				share = QUIET_SHARE
	return int(full * share)


func _update_visibility(dt: float) -> void:
	for id: int in peds.keys():
		var ped: Pedestrian = peds[id]
		if ped.persistent or ped.works:
			ped.unseen = 0.0  # klient zlecenia - znika tylko z JobClient, drogowcy z RoadSite
			continue
		var p: Vector3 = ped.global_position
		var near: float = traffic._nearest_player_dist(p)
		if near > VIS_FAR or p.y < -10.0:
			_despawn(id)
			continue
		if ped == thief.ped and thief.phase != PedThief.FLEE:
			ped.unseen = 0.0  # złodziej znika sam (PedThief - z łupem albo bez)
			continue
		if near < KEEP_NEAR or ped.awaited or traffic.seen_by_anyone(_points(p)):
			ped.unseen = 0.0
			continue
		ped.unseen += dt
		if (ped.unseen > UNSEEN_TIME and near > RECYCLE_DIST) or (ped.unseen > UNSEEN_MAX and not traffic.all_inside):
			_despawn(id)
	# Mniejszy limit (ustawienia) - znikają niewidoczni.
	var limit: int = _limit()
	if peds.size() > limit:
		for id: int in peds.keys():
			if peds.size() <= limit:
				break
			if (peds[id] as Pedestrian).unseen > 0.0 and not (peds[id] as Pedestrian).persistent:
				_despawn(id)


# --- Pasy dla pieszych --------------------------------------------------------------------------

## Czy przy pasach w module `m` ktoś czeka albo idzie (kierowcy przepuszczają).
func zebra_busy(m: Vector2i) -> bool:
	return _zebra.has(m)


func zebra_join(ped: Pedestrian) -> void:
	if not _zebra.has(ped.zebra):
		_zebra[ped.zebra] = {}
	(_zebra[ped.zebra] as Dictionary)[ped] = true


func zebra_leave(ped: Pedestrian) -> void:
	if _zebra.has(ped.zebra):
		var waiting: Dictionary = _zebra[ped.zebra]
		waiting.erase(ped)
		if waiting.is_empty():
			_zebra.erase(ped.zebra)


## Czas przejścia przez jezdnię [s].
func _cross_time(ped: Pedestrian) -> float:
	return SidewalkGraph.CURB * 2.0 / maxf(ped.speed_base * 1.15, 0.5)


## Czy można wejść na pasy: każde auto, które jedzie przez nie, stoi / hamuje przed nimi albo
## dojedzie dopiero po przejściu. Na zebrze nie stoi żadne auto ani van.
func crossing_clear(m: Vector2i, ped: Pedestrian) -> bool:
	var c: Vector3 = gen._center(m)
	var need: float = _cross_time(ped) + CROSS_MARGIN
	for car: TrafficCar in traffic.cars.values():
		if car.parked or car.global_position.distance_squared_to(c) > 70.0 * 70.0:
			continue
		var gap: float = car.zebra_gap(m)
		if gap == INF:
			continue
		if gap <= 0.3:
			return false  # stoi albo jedzie po pasach
		var v: float = maxf(car.speed(), 0.0)
		if car.yields_zebra(m) and (v < 0.5 or gap > v * v / (2.0 * car.brake_comfort * 2.0) + 0.5):
			continue  # przepuszcza nas (zdąży stanąć)
		if v < 0.5 and gap > 4.0:
			continue
		if gap / maxf(v, 0.5) < need:
			return false
	return _vans_clear(c, need)


## Czy pieszy może wejść na jezdnię w `p` (obchodząc przeszkodę, idąc w `fwd`): żadne auto
## ani van nie stoi tuż obok (poza samą przeszkodą `ignore`) i nic nie nadjeżdża tak, że
## byłoby tu w ciągu ROAD_SAFE_TIME s.
const ROAD_SAFE_TIME: float = 6.0
const ROAD_SAFE_NEAR: float = 7.0


func road_clear(p: Vector3, _fwd: Vector3, ignore: Object = null, crossing: bool = false) -> bool:
	var movers: Array = []
	for car: TrafficCar in traffic.cars.values():
		if car != ignore and not car.parked:
			movers.append(car)
	for node in get_tree().get_nodes_in_group("vehicles"):
		if node != ignore:
			movers.append(node)
	for body: Node3D in movers:
		var rel: Vector3 = p - body.global_position
		rel.y = 0.0
		if rel.length_squared() > 90.0 * 90.0:
			continue
		var v: Vector3 = (body as RigidBody3D).linear_velocity
		v.y = 0.0
		var spd: float = v.length()
		if spd < 0.6:
			if not crossing and rel.length() < ROAD_SAFE_NEAR:  # (na pasach stojące auta nas przepuszczają)
				return false  # stoi tuż obok - może zaraz ruszyć
			continue
		var dir: Vector3 = v / spd
		var along: float = rel.dot(dir)
		if along < -4.0:
			continue  # już nas minął
		var lateral: float = (rel - dir * along).length()
		if lateral < 4.0 and along / spd < ROAD_SAFE_TIME:
			return false
	return true


## W trakcie przechodzenia: czy coś na nas jedzie i nie zdąży (albo nie chce) stanąć.
func crossing_danger(m: Vector2i, ped: Pedestrian) -> bool:
	var c: Vector3 = gen._center(m)
	for car: TrafficCar in traffic.cars.values():
		if car.parked or car.global_position.distance_squared_to(c) > 50.0 * 50.0:
			continue
		var gap: float = car.zebra_gap(m)
		var v: float = car.speed()
		if gap < INF and gap > 0.3 and v > 2.0 and gap < v * v / (2.0 * car.brake_comfort * 1.6) + 4.0:
			return true
	return not _vans_clear(c, 3.0)


func _vans_clear(c: Vector3, need: float) -> bool:
	for node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as RigidBody3D
		if van == null:
			continue
		var rel: Vector3 = c - van.global_position
		rel.y = 0.0
		var dist: float = rel.length()
		if dist < 4.0:
			return false  # stoi na pasach albo tuż obok
		if dist > 45.0:
			continue
		var closing: float = van.linear_velocity.dot(rel / dist) if multiplayer.is_server() else 0.0
		if closing > 1.0 and (dist - 4.0) / closing < need:
			return false
	return true


## Piesi na jezdni (na pasach, po potrąceniu) to przeszkody dla aut - jak gracze.
func add_obstacles(dt: float) -> void:
	for ped: Pedestrian in peds.values():
		var p: Vector3 = ped.global_position
		if ped.state != Pedestrian.CROSS and gen.surface_at(p) != Surfaces.ASPHALT:
			continue
		if ped.works and ped.fenced:
			continue      # za pachołkami: auta omijają cały zastawiony pas (TrafficManager.blocks)
		var v: Vector3 = ped.vel
		traffic._add_obstacle([p, 0.45, v, TrafficManager.OBS_PED, ped, Vector2(0.45, 0.45), Vector3.FORWARD,
				traffic._still_time(ped, v, dt)])


# --- Przewracanie (host) ------------------------------------------------------------------------

## Potrącenie pojazdem (pieszy albo gracz): impuls z prędkości zbliżania `closing` [m/s] wzdłuż
## `away` (od auta do człowieka). Pojazd zabiera ciało ze sobą, a nie wystrzeliwuje go jak z
## procy: wolno (wózek, parkowanie) - podcięte nogi i upadek tuż przed autem, szybko - lot, ale
## w poziomie najwyżej ~0,8 prędkości auta i niewielki podrzut.
static func vehicle_impulse(v: Vector3, away: Vector3, closing: float) -> Vector3:
	var vh := Vector3(v.x, 0.0, v.z)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else vh.normalized()
	var c: float = maxf(closing, 0.0)
	var dir: Vector3 = (vh.normalized() * 0.7 + away * 0.3).normalized() if vh.length() > 0.2 else away
	var k: float = lerpf(0.55, 0.8, clampf((c - 3.0) / 9.0, 0.0, 1.0))
	var up: float = clampf(0.1 * c + 0.1, 0.2, 1.5)
	return dir * c * k + Vector3.UP * up


## Przewracanie łańcuchowe: świeżo przewrócone ciała (piesi i gracze - u hosta ich kopie) wpadają
## w stojących pieszych (ragdoll przez nich przenika, więc liczymy to sami) i graczy.
func _chain_hits() -> void:
	var hitters: Array = []  ## [Ragdoll, właściciel]
	for ped: Pedestrian in peds.values():
		if ped.is_down() and ped.ragdoll.is_simulating() and ped.ragdoll.sim_age() < CHAIN_AGE:
			hitters.append([ped.ragdoll, ped])
	for id: int in Net.players:
		var pl := Net.players[id] as Player
		if pl == null or not is_instance_valid(pl) or not pl.is_down():
			continue
		var rag: Ragdoll = pl.get_ragdoll()
		if rag != null and rag.is_simulating() and rag.sim_age() < CHAIN_AGE:
			hitters.append([rag, pl])
	if hitters.is_empty():
		return
	for h: Array in hitters:
		var rag: Ragdoll = h[0]
		var pel: Vector3 = rag.pelvis_position()
		for ped: Pedestrian in peds.values():
			if ped == h[1] or not ped.is_standing():
				continue
			var d: Vector3 = ped.global_position - pel
			if absf(d.y) > 2.0 or Vector2(d.x, d.z).length() > 2.4:
				continue
			var c: Dictionary = rag.contact(ped.global_position, Pedestrian.RADIUS * ped.size,
					Pedestrian.CAPSULE_H * ped.size + 0.3, ped.vel)
			_chain_ped(h, ped, c)
		for id: int in Net.players:
			var pl := Net.players[id] as Player
			if pl == null or not is_instance_valid(pl) or pl == h[1] or pl.is_down() or pl.vehicle != null:
				continue
			var d: Vector3 = pl.global_position - pel
			if absf(d.y) > 2.0 or Vector2(d.x, d.z).length() > 2.4:
				continue
			# Kapsuła gracza zatrzymuje kawałki ciała - patrzymy trochę naprzód (zanim się odbiją).
			var c: Dictionary = rag.contact(pl.global_position, 0.35, 1.8, Vector3.ZERO, 0.06)
			_chain_player(h, pl, c)


## Odstęp między zderzeniami tej samej pary (osobno dla każdego rodzaju: lekkie odepchnięcie
## ramieniem nie blokuje przewrócenia tułowiem chwilę później).
func _chain_ready(hitter: Object, victim: Object, kind: int, cd: float) -> bool:
	var key: Array = [hitter.get_instance_id(), victim.get_instance_id(), kind]
	if time - float(_chain_last.get(key, -10.0)) < cd:
		return false
	_chain_last[key] = time
	if _chain_last.size() > 200:
		for k: Array in _chain_last.keys():
			if time - float(_chain_last[k]) > 5.0:
				_chain_last.erase(k)
	return true


func _chain_ped(h: Array, ped: Pedestrian, c: Dictionary) -> void:
	var closing: float = c["closing"]
	if closing < CHAIN_SHOVE:
		return
	var rag: Ragdoll = h[0]
	var dir: Vector3 = c["dir"]
	if closing >= CHAIN_KNOCK and float(c["momentum"]) >= CHAIN_MOMENTUM:
		if not _chain_ready(h[1], ped, 0, 0.5):
			return
		# Leci na niego ciało: przewraca się od miejsca trafienia, lekko (bez procy), a lecący
		# oddaje mu część pędu.
		knock(ped, dir * clampf(closing * 0.55, 1.0, 2.8) + Vector3.UP * 0.3,
				clampf(float(c["height"]), 0.2, 1.6))
		rag.slow_parts(c["parts"], 0.6)
	elif _chain_ready(h[1], ped, 1, 0.15):
		ped.shove_aside(dir * minf(closing * 0.5 + 0.2, Pedestrian.PUSH_MAX))


func _chain_player(h: Array, pl: Player, c: Dictionary) -> void:
	var closing: float = c["closing"]
	if closing < CHAIN_PLAYER_STUMBLE or float(c["momentum"]) < CHAIN_MOMENTUM:
		return
	if not _chain_ready(h[1], pl, 2, 1.0):
		return
	var dir: Vector3 = c["dir"]
	if closing >= CHAIN_PLAYER_KNOCK:
		pl.request_hit(dir * 1.4 + Vector3.UP * 0.4, pl.down_duration * 0.7,
				clampf(float(c["height"]), 0.2, 1.6))
	else:
		pl.request_stumble(dir)


## Przewraca pieszego u wszystkich. `flee`: po wstaniu ucieka biegiem (klient zlecenia; o reszcie decyduje
## PedSocial - z charakteru, `cause`: co go przewróciło, i `who`: który gracz).
func knock(ped: Pedestrian, impulse: Vector3, hit_height: float = -1.0, flee: bool = true,
		cause: String = "inne", who: int = 0, item: String = "") -> void:
	if not is_instance_valid(ped) or (ped.is_standing() and ped._immune_t > 0.0):
		return
	social.on_knock(ped, cause, who, item)
	ped.hit_by = who
	var base: Vector3 = ped.vel
	ped._flee = flee
	ped.knock(base, impulse, hit_height)
	for peer in _peers:
		_rpc_knock.rpc_id(peer, ped.id, base, impulse, hit_height)


## Dostał czymś lekkim (rzucona rzecz, piłka): zatacza się i łapie za głowę albo za brzuch, ale stoi.
func flinch(ped: Pedestrian, dir: Vector3, power: float, head: bool, cause: String, who: int, item: String) -> void:
	if not is_instance_valid(ped) or not ped.is_standing():
		return
	ped.hit_by = who
	ped.shove_aside(dir)
	ped._push = dir * lerpf(1.1, 2.4, power)      # krok w tył, mocniej niż od zwykłego napierania
	ped.flinch(dir, power)
	for peer in _peers:
		_rpc_flinch.rpc_id(peer, ped.id, dir, power)
	social.on_hit(ped, cause, who, head, item)


func start_getup(ped: Pedestrian) -> void:
	var pose: Array = ped.getup_pose()
	ped.begin_getup(pose[0], pose[1], pose[2])
	for peer in _peers:
		_rpc_getup.rpc_id(peer, ped.id, pose[0], pose[1], pose[2], time)


## Najbliższy stojący pieszy przed graczem (popchnięcie B) albo null.
func shove_target(from: Vector3, forward: Vector3, reach: float) -> Pedestrian:
	var best: Pedestrian = null
	var best_d: float = reach
	for ped: Pedestrian in peds.values():
		if not ped.is_standing():
			continue
		var to: Vector3 = ped.global_position - from
		if absf(to.y) > 1.5:
			continue
		to.y = 0.0
		var d: float = to.length()
		if d < best_d and d > 0.01 and forward.dot(to / d) > 0.5:
			best_d = d
			best = ped
	return best


## Gracz popycha pieszego (F). impulse - jak przy popchnięciu gracza.
func request_shove(ped: Pedestrian, impulse: Vector3, hit_height: float) -> void:
	if is_host():
		_server_shove(multiplayer.get_unique_id(), ped.id, impulse, hit_height)
	else:
		rpc_shove.rpc_id(1, ped.id, impulse, hit_height)


## Gracz wpadł na pieszego z prędkością zbliżania `v` (wektor): mocno - przewraca, lekko - odpycha.
func request_bump(ped: Pedestrian, v: Vector3) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_push_last.get(ped.id, -10.0)) < 0.1:
		return
	_push_last[ped.id] = now
	if is_host():
		_server_bump(multiplayer.get_unique_id(), ped.id, v)
	else:
		rpc_bump.rpc_id(1, ped.id, v)


## Ktoś wchodzi w leżącego pieszego: kopniak dla kawałków ciała przy jego nogach. Od razu
## u siebie, a u hosta - tam liczy się pozycja ciała.
func request_rag_kick(ped: Pedestrian, from: Vector3, dir: Vector3, speed: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_push_last.get(ped.id, -10.0)) < 0.1:
		return
	_push_last[ped.id] = now
	_apply_rag_kick(ped, from, dir, speed)
	if not is_host():
		rpc_rag_kick.rpc_id(1, ped.id, from, dir, speed)


func request_rag_push(ped: Pedestrian, part: String, impulse: Vector3) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_push_last.get(ped.id, -10.0)) < 0.1:
		return
	_push_last[ped.id] = now
	impulse = impulse.limit_length(RAG_PUSH_MAX)
	ped.ragdoll.push_part(part, impulse)
	if not is_host():
		rpc_rag_push.rpc_id(1, ped.id, part, impulse)


static func _apply_rag_kick(ped: Pedestrian, from: Vector3, dir: Vector3, speed: float) -> void:
	var rag: Ragdoll = ped.ragdoll
	if not rag.is_simulating():
		return
	dir.y = 0.0
	dir = dir.normalized()
	# Kawałki pod nogami dostają prędkość najwyżej RAG_KICK_SCALE x prędkość gracza (kolejne
	# kopniaki jej nie sumują) - ciało się przesuwa, ale nie sunie metrami po chodniku.
	var cap: float = speed * RAG_KICK_SCALE
	for part: String in rag.parts_near(from, 0.75, 0.9, dir):
		var rb: RigidBody3D = rag.body(part)
		var dv: float = minf(cap - rb.linear_velocity.dot(dir), cap * 0.6 + 0.1)
		if dv > 0.0:
			rag.push_part(part, (dir + Vector3.UP * 0.1) * rb.mass * dv)


func _sender_near(sender_id: int, p: Vector3, dist: float) -> bool:
	var sender: Player = Net.get_player(sender_id)
	return sender != null and sender.global_position.distance_to(p) < dist


func _server_shove(sender_id: int, id: int, impulse: Vector3, hit_height: float) -> void:
	var ped: Pedestrian = peds.get(id)
	if ped == null or not impulse.is_finite() or not _sender_near(sender_id, ped.global_position, 4.0):
		return
	knock(ped, impulse.limit_length(6.0), clampf(hit_height, -1.0, 2.0), true, "gracz", sender_id)


func _server_bump(sender_id: int, id: int, v: Vector3) -> void:
	var ped: Pedestrian = peds.get(id)
	if ped == null or not v.is_finite() or not _sender_near(sender_id, ped.global_position, 3.0):
		return
	v.y = 0.0
	v = v.limit_length(12.0)
	var closing: float = v.length()
	if ped.chasing != null and closing > 0.1:
		closing = maxf(0.0, closing + ped.vel.dot(v / closing))  # biegnie na gracza - liczy się tylko pęd gracza
		v = v.normalized() * maxf(closing, 0.01)
	if closing >= KNOCK_CLOSING:
		# Wbiegnięcie: przewraca się, ale nie odlatuje (sam pęd + lekkie pchnięcie).
		knock(ped, v / closing * clampf(closing * 0.35, 1.5, 2.5) + Vector3.UP * 0.5, 1.0, true, "gracz", sender_id)
	elif closing >= SHOVE_MIN and social.on_bump(ped, sender_id):
		# Napieranie: odsuwa się o tyle, o ile gracz pcha (zgłoszenia co 0,1 s) - pieszy się zapiera.
		ped.shove_aside(v / closing * minf((closing - SHOVE_MIN) * 0.45 + 0.4, Pedestrian.PUSH_MAX))


@rpc("any_peer", "call_remote", "reliable")
func rpc_shove(id: int, impulse: Vector3, hit_height: float) -> void:
	if is_host():
		_server_shove(multiplayer.get_remote_sender_id(), id, impulse, hit_height)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_bump(id: int, v: Vector3) -> void:
	if is_host():
		_server_bump(multiplayer.get_remote_sender_id(), id, v)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_rag_kick(id: int, from: Vector3, dir: Vector3, speed: float) -> void:
	var ped: Pedestrian = peds.get(id)
	if is_host() and ped != null and from.is_finite() and dir.is_finite() \
			and _sender_near(multiplayer.get_remote_sender_id(), from, 4.0):
		_apply_rag_kick(ped, from, dir, clampf(speed, 0.0, 9.0))


@rpc("any_peer", "call_remote", "unreliable")
func rpc_rag_push(id: int, part: String, impulse: Vector3) -> void:
	var ped: Pedestrian = peds.get(id)
	if is_host() and ped != null and impulse.is_finite() \
			and _sender_near(multiplayer.get_remote_sender_id(), ped.global_position, 4.0):
		ped.ragdoll.push_part(part, impulse.limit_length(RAG_PUSH_MAX))


## Gracz ciągnie leżącego pieszego (co krok fizyki, jak Player.request_drag): siły od razu
## u siebie, a u hosta - tam liczy się ciało, a pozostali dostają jego pozycję.
func request_drag(ped: Pedestrian, part: String, point: Vector3, target: Vector3, k: float, c: float, f: float) -> void:
	ped.store_drag(multiplayer.get_unique_id(), part, point, target, k, c, f)
	if not is_host():
		rpc_drag.rpc_id(1, ped.id, part, point, target, k, c, f)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_drag(id: int, part: String, point: Vector3, target: Vector3, k: float, c: float, f: float) -> void:
	var ped: Pedestrian = peds.get(id)
	if not is_host() or ped == null or not ped.is_down() or not point.is_finite() or not target.is_finite():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _sender_near(sender, ped.ragdoll.pelvis_position(), 6.0):
		return  # za daleko (zapas na opóźnienie sieci)
	ped.store_drag(sender, part, point.limit_length(1.0), target,
			clampf(k, 0.0, 400.0), clampf(c, 0.0, 60.0), clampf(f, 0.0, 500.0))


# --- Synchronizacja -----------------------------------------------------------------------------

func _send_snapshot() -> void:
	if _peers.is_empty() or peds.is_empty():
		return
	var data := PackedFloat32Array()
	for ped: Pedestrian in peds.values():
		var p: Vector3 = ped.ragdoll.pelvis_position() if ped.state == Pedestrian.DOWN and ped.ragdoll.is_simulating() \
				else ped.global_position
		data.append_array(PackedFloat32Array([float(ped.id), p.x, p.y, p.z, ped.rotation.y,
				Vector2(ped.vel.x, ped.vel.z).length(), float(ped.state)]))
		if data.size() >= SNAP_CHUNK * 7:
			_send_chunk(data)
			data = PackedFloat32Array()
	if not data.is_empty():
		_send_chunk(data)


func _send_chunk(data: PackedFloat32Array) -> void:
	for peer in _peers:
		_rpc_state.rpc_id(peer, time, data)


func _client_tick(delta: float) -> void:
	if not _synced:
		_request_timer -= delta
		if _request_timer <= 0.0:
			_request_timer = 2.0
			_rpc_request_full.rpc_id(1)
	if _clock_offset == -INF:
		return
	var render_t: float = time + _clock_offset - RENDER_DELAY
	for ped: Pedestrian in peds.values():
		ped.client_update(render_t, delta)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_full() -> void:
	if not multiplayer.is_server():
		return
	var peer: int = multiplayer.get_remote_sender_id()
	if not peer in _peers:
		_peers.append(peer)
	_rpc_hello.rpc_id(peer, time)
	for ped: Pedestrian in peds.values():
		_rpc_spawn.rpc_id(peer, ped.id, ped.global_position, ped.rotation.y, time)


@rpc("authority", "call_remote", "reliable")
func _rpc_hello(host_time: float) -> void:
	_synced = true
	_clock_offset = maxf(_clock_offset, host_time - time)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn(id: int, p: Vector3, yaw: float, host_time: float) -> void:
	_synced = true
	if peds.has(id) or not p.is_finite():
		return
	var ped: Pedestrian = _create(id, p, yaw)
	ped.push_state(host_time, p, yaw, 0.0, Pedestrian.WALK)


@rpc("authority", "call_remote", "reliable")
func _rpc_despawn(id: int) -> void:
	_despawn(id)


## "unreliable", a nie "unreliable_ordered": Steam nie zna tego drugiego i wysyłał pozycje jak ważne wiadomości, więc po każdym
## zgubionym pakiecie wszystko inne czekało na jego powtórkę. Starsze paczki odrzuca push_state().
@rpc("authority", "call_remote", "unreliable")
func _rpc_state(host_time: float, data: PackedFloat32Array) -> void:
	var offset: float = host_time - time
	_clock_offset = offset if offset > _clock_offset else lerpf(_clock_offset, offset, 0.02)
	for k in range(0, data.size() - 6, 7):
		var ped: Pedestrian = peds.get(int(data[k]))
		if ped != null:
			ped.push_state(host_time, Vector3(data[k + 1], data[k + 2], data[k + 3]), data[k + 4], data[k + 5], int(data[k + 6]))


@rpc("authority", "call_remote", "reliable")
func _rpc_knock(id: int, base: Vector3, impulse: Vector3, hit_height: float) -> void:
	var ped: Pedestrian = peds.get(id)
	if ped != null and base.is_finite() and impulse.is_finite():
		ped.knock(base, impulse, hit_height)


@rpc("authority", "call_remote", "reliable")
func _rpc_flinch(id: int, dir: Vector3, power: float) -> void:
	var ped: Pedestrian = peds.get(id)
	if ped != null and dir.is_finite():
		ped.flinch(dir, clampf(power, 0.0, 1.0))


@rpc("authority", "call_remote", "reliable")
func _rpc_getup(id: int, kind: int, p: Vector3, yaw: float, host_time: float) -> void:
	var ped: Pedestrian = peds.get(id)
	if ped == null or not p.is_finite():
		return
	ped.mark_getup_time(host_time)
	ped._buf.clear()
	ped.begin_getup(kind, p, yaw)
