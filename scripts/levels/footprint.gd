class_name Footprint
extends RefCounted
## Kolizja budynku z jego prawdziwej siatki zamiast jednego prostopadłościanu (AABB).
##
## Prostopadłościan obejmował wszystko, co wystaje: ganki, kwietniki, markizy, schodki - i stał
## jako niewidzialna ściana tam, gdzie widać pusty chodnik czy trawnik. Tu liczymy "odcisk"
## budynku: trójkąty siatki przycięte do pasa wysokości rzutujemy na siatkę kratek 30 cm.
##   - pas WYSOKI (1,2 - 1,7 m): ściany - kratki zajęte + wnętrze budynku (wypełnione od środka)
##     dają prostopadłościany na całą wysokość budynku;
##   - pas NISKI (1,0 - 1,2 m): to, co jest tylko nisko (kwietniki, murki, schodki, ganek) -
##     niskie prostopadłościany (1,2 m).
## Wszystko wyżej niż 1,7 m nie blokuje: okapy dachów (wystają nad kwietnikami i gankami),
## daszki, sufity i belki nad wnękami i przejściami pod piętrem (w małych domach już od
## ~1,8 m - zamykały obrys i całe przejście stawało się ścianą), wiaty, markizy - pod nimi da się przejść i podjechać
## (van może lekko zahaczyć dachem o okap, ale nie ma niewidzialnej ściany). To, co niższe
## niż 1 m (rabaty, kwietniki przy domu z obrzeżem, krawężniki), też nie - da się po tym przejechać.
## Kratki łączymy w prostokąty.
## Wynik zapamiętujemy (ten sam model w tej samej skali liczy się raz na całą grę).
##
## Zieleń (krzaki w kwietnikach, żywopłoty - zielone piksele tekstury modelu) nie blokuje -
## można o nią otrzeć się vanem. Chyba że zielone jest dużo w pasie ścian (zielony dom) -
## wtedy to ściany i liczą się normalnie.

const CELL: float = 0.25
const LOW_FROM: float = 1.0
const SPLIT: float = 1.2
const HIGH_TO: float = 1.7
## Poziome powierzchnie (daszki, sufity wnęk) wyżej niż to nie blokują.
const CEILING_FROM: float = 1.7

static var _cache: Dictionary = {}


## Prostopadłościany kolizji w układzie modelu PRZESKALOWANEGO o `scale` (ale nie obróconego):
## [[środek Vector3, rozmiar Vector3], ...]. Puste = nie udało się (użyj zwykłego AABB).
static func boxes(path: String, scale: Vector3) -> Array:
	# Liczone raz na model (w skali pierwszego użycia), dla innych skal - przeskalowane:
	# w poziomie dokładnie, w pionie wysokie bryły rosną z budynkiem, niskie (murki) nie.
	if not _cache.has(path):
		_cache[path] = [scale, _compute(path, scale)]
	var entry: Array = _cache[path]
	var k: Vector3 = scale / (entry[0] as Vector3)
	var out: Array = []
	for b: Array in entry[1]:
		var c: Vector3 = b[0]
		var size: Vector3 = b[1]
		var ky: float = k.y if size.y > SPLIT + 0.05 else 1.0
		out.append([Vector3(c.x * k.x, c.y * ky, c.z * k.z), Vector3(size.x * k.x, size.y * ky, size.z * k.z)])
	return out


static func _compute(path: String, scale: Vector3) -> Array:
	if not ResourceLoader.exists(path):
		return []
	var model: Node3D = (load(path) as PackedScene).instantiate()
	var tris: PackedVector3Array = PackedVector3Array()
	var green := PackedByteArray()  ## 1 = trójkąt zielony (liście)
	var top: float = -INF
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var stack: Array[Node] = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var p: Node = mi
		while p != model and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		t = Transform3D(Basis.from_scale(scale), Vector3.ZERO) * t
		for s in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var img: Image = _albedo_image(mi.mesh.surface_get_material(s))
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				idx.resize(verts.size())
				for i in verts.size():
					idx[i] = i
			for i in range(0, idx.size() - 2, 3):
				for k in 3:
					var v: Vector3 = t * verts[idx[i + k]]
					tris.append(v)
					lo = lo.min(v)
					hi = hi.max(v)
				var g: int = 0
				if img != null and not uvs.is_empty():
					var uv: Vector2 = (uvs[idx[i]] + uvs[idx[i + 1]] + uvs[idx[i + 2]]) / 3.0
					var col: Color = img.get_pixel(clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1),
							clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1))
					g = 1 if _is_foliage(col) else 0
				green.append(g)
	model.free()
	if tris.is_empty():
		return []
	top = hi.y
	var origin := Vector2(lo.x - CELL, lo.z - CELL)
	var w: int = int(ceil((hi.x - lo.x) / CELL)) + 3
	var h: int = int(ceil((hi.z - lo.z) / CELL)) + 3
	var high := PackedByteArray()
	high.resize(w * h)
	var low := PackedByteArray()
	low.resize(w * h)
	# Ile zieleni jest w pasie ścian? Dużo = zielone ściany (nie liście) - wtedy liczymy wszystko.
	var green_area: float = 0.0
	var high_area: float = 0.0
	for i in range(0, tris.size(), 3):
		var ar: float = (tris[i + 1] - tris[i]).cross(tris[i + 2] - tris[i]).length()
		var tmin: float = minf(tris[i].y, minf(tris[i + 1].y, tris[i + 2].y))
		var tmax: float = maxf(tris[i].y, maxf(tris[i + 1].y, tris[i + 2].y))
		if tmax > SPLIT and tmin < HIGH_TO:
			high_area += ar
			if green[floori(i / 3.0)] != 0:
				green_area += ar
	var skip_green: bool = green_area < high_area * 0.15
	for i in range(0, tris.size(), 3):
		if skip_green and green[floori(i / 3.0)] != 0:
			continue
		var a: Vector3 = tris[i]
		var b: Vector3 = tris[i + 1]
		var c: Vector3 = tris[i + 2]
		# Daszek nad wejściem albo strop podcienia (poziomy, wyżej niż CEILING_FROM) nie zamyka
		# wnęki pod sobą - da się do niej wejść.
		var n: Vector3 = (b - a).cross(c - a)
		var flat: bool = absf(n.y) > n.length() * 0.7
		if not (flat and minf(a.y, minf(b.y, c.y)) > CEILING_FROM):
			_raster(_clip([a, b, c], SPLIT, HIGH_TO), high, w, h, origin)  # (bez sufitów nad przejściem)
		_raster(_clip([a, b, c], LOW_FROM, SPLIT), low, w, h, origin)
	_fill_inside(high, w, h)
	var out: Array = []
	var top_h: float = maxf(top, SPLIT + 0.1)
	for r: Rect2i in _rects(high, w, h):
		out.append(_box(r, origin, 0.0, top_h))
	# Nisko: tylko to, czego nie ma już w wysokiej części.
	for i in low.size():
		if high[i] != 0:
			low[i] = 0
	for r: Rect2i in _rects(low, w, h):
		out.append(_box(r, origin, 0.0, SPLIT))
	return out


static var _images: Dictionary = {}


## Kolor liści: zielony albo oliwkowy (zieleń >= czerwień, wyraźnie więcej niż niebieskiego,
## nasycony). Beżowe, żółte i pomarańczowe ściany tu nie wpadają.
static func _is_foliage(c: Color) -> bool:
	var mx: float = maxf(c.r, maxf(c.g, c.b))
	var mn: float = minf(c.r, minf(c.g, c.b))
	return c.g > 0.2 and c.g >= c.r * 0.97 and c.g > c.b * 1.3 and mx - mn > 0.15


## Obrazek tekstury materiału (do sprawdzania koloru trójkąta), zapamiętany.
static func _albedo_image(mat: Material) -> Image:
	var bm := mat as BaseMaterial3D
	if bm == null or bm.albedo_texture == null:
		return null
	var key: int = bm.albedo_texture.get_instance_id()
	if not _images.has(key):
		var img: Image = bm.albedo_texture.get_image()
		if img != null and img.is_compressed():
			img = img.duplicate()
			img.decompress()
		_images[key] = img
	return _images[key]


static func _box(r: Rect2i, origin: Vector2, y0: float, y1: float) -> Array:
	var size := Vector3(r.size.x * CELL, y1 - y0, r.size.y * CELL)
	var center := Vector3(origin.x + (r.position.x + r.size.x * 0.5) * CELL, (y0 + y1) * 0.5,
			origin.y + (r.position.y + r.size.y * 0.5) * CELL)
	return [center, size]


## Wielokąt trójkąta przycięty do pasa y0..y1 (Sutherland-Hodgman, dwie płaszczyzny).
static func _clip(poly: Array, y0: float, y1: float) -> Array:
	var p: Array = _clip_plane(poly, y0, 1.0)
	if p.size() < 2:
		return []
	return _clip_plane(p, y1, -1.0)


static func _clip_plane(poly: Array, y: float, sgn: float) -> Array:
	var out: Array = []
	for i in poly.size():
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[(i + 1) % poly.size()]
		var da: float = (a.y - y) * sgn
		var db: float = (b.y - y) * sgn
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## Zaznacza kratki pod rzutem wielokąta (wypukłego) - środek kratki w środku albo blisko krawędzi
## (ściany pionowe rzutują się na odcinek).
static func _raster(poly: Array, grid: PackedByteArray, w: int, h: int, origin: Vector2) -> void:
	if poly.is_empty():
		return
	var pts: PackedVector2Array = PackedVector2Array()
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for v: Vector3 in poly:
		var q := Vector2(v.x, v.z)
		pts.append(q)
		mn = mn.min(q)
		mx = mx.max(q)
	var area: float = 0.0
	for i in pts.size():
		area += pts[i].cross(pts[(i + 1) % pts.size()])
	var sgn: float = signf(area)
	var flat: bool = absf(area) < CELL * CELL * 0.2
	var near: float = CELL * 0.55
	var x0: int = maxi(0, int(floor((mn.x - origin.x) / CELL - 0.5)))
	var x1: int = mini(w - 1, int(ceil((mx.x - origin.x) / CELL + 0.5)))
	var z0: int = maxi(0, int(floor((mn.y - origin.y) / CELL - 0.5)))
	var z1: int = mini(h - 1, int(ceil((mx.y - origin.y) / CELL + 0.5)))
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var i: int = z * w + x
			if grid[i] != 0:
				continue
			var c := Vector2(origin.x + (x + 0.5) * CELL, origin.y + (z + 0.5) * CELL)
			var hit: bool = false
			if not flat:
				hit = true
				for k in pts.size():
					if (pts[(k + 1) % pts.size()] - pts[k]).cross(c - pts[k]) * sgn < 0.0:
						hit = false
						break
			if not hit:
				for k in pts.size():
					var a: Vector2 = pts[k]
					var ab: Vector2 = pts[(k + 1) % pts.size()] - a
					var t: float = clampf((c - a).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
					if c.distance_to(a + ab * t) <= near:
						hit = true
						break
			if hit:
				grid[i] = 1


## Wnętrze budynku: wszystko, do czego nie da się dojść od brzegu siatki, też jest pełne.
static func _fill_inside(grid: PackedByteArray, w: int, h: int) -> void:
	var outside := PackedByteArray()
	outside.resize(w * h)
	var queue: Array[int] = []
	for x in w:
		queue.append(x)
		queue.append((h - 1) * w + x)
	for z in h:
		queue.append(z * w)
		queue.append(z * w + w - 1)
	while not queue.is_empty():
		var i: int = queue.pop_back()
		if outside[i] != 0 or grid[i] != 0:
			continue
		outside[i] = 1
		var x: int = i % w
		var z: int = floori(float(i) / w)
		if x > 0: queue.append(i - 1)
		if x < w - 1: queue.append(i + 1)
		if z > 0: queue.append(i - w)
		if z < h - 1: queue.append(i + w)
	for i in grid.size():
		if outside[i] == 0:
			grid[i] = 1


## Zachłanne łączenie kratek w prostokąty (wiersz po wierszu, potem w dół).
static func _rects(grid: PackedByteArray, w: int, h: int) -> Array[Rect2i]:
	var used := PackedByteArray()
	used.resize(w * h)
	var out: Array[Rect2i] = []
	for z in h:
		var x: int = 0
		while x < w:
			var i: int = z * w + x
			if grid[i] == 0 or used[i] != 0:
				x += 1
				continue
			var x_end: int = x
			while x_end + 1 < w and grid[z * w + x_end + 1] != 0 and used[z * w + x_end + 1] == 0:
				x_end += 1
			var z_end: int = z
			while z_end + 1 < h:
				var ok: bool = true
				for xx in range(x, x_end + 1):
					var j: int = (z_end + 1) * w + xx
					if grid[j] == 0 or used[j] != 0:
						ok = false
						break
				if not ok:
					break
				z_end += 1
			for zz in range(z, z_end + 1):
				for xx in range(x, x_end + 1):
					used[zz * w + xx] = 1
			out.append(Rect2i(x, z, x_end - x + 1, z_end - z + 1))
			x = x_end + 1
	return out
