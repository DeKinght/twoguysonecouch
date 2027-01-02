class_name Aviators
extends HeadWear
## Pilotki gliniarza: złote druciane oprawki z podwójnym mostkiem i brązowe szkła, przez które ledwo widać oczy.
##
## Zakłada je PedLook.dress. Spadają przewróconemu i wracają po wstaniu - patrz HeadWear.
## Siatka: układ modelu (góra +Y, przód +Z), środek = mostek nad nosem.

const AT := Vector3(0.0, 1.502, 0.240)
const TILT: float = 3.0
const LENS_X: float = 0.097           ## środek szkła od nosa
const WIRE: float = 0.0058
const GOLD := Color("d2a03a")
const TINT := Color(0.16, 0.085, 0.035)

static var _shape: ArrayMesh


static func wear(model: Node3D) -> Aviators:
	for w: HeadWear in HeadWear.all(model):
		if w is Aviators:
			return w
	var s := Aviators.new()
	s.name = "Aviators"
	s._put_on(model, CopCap.HEAD_REST, AT, TILT, 60.0)
	s._mesh.mesh = _build()
	s._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


## Śpi: okulary wsunięte na czoło.
func nap() -> void:
	_place(AT + Vector3(0.0, 0.115, 0.01), -12.0)


func _shapes() -> Array:
	var box := BoxShape3D.new()
	box.size = Vector3(0.40, 0.10, 0.24)
	return [[box, Vector3(0.0, -0.02, -0.11)]]


# --- Budowa -------------------------------------------------------------------------------------------------------

static func _build() -> ArrayMesh:
	if _shape != null:
		return _shape
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N: int = 36
	const RINGS: int = 4
	for side: float in [-1.0, 1.0]:
		var rim := PackedVector3Array()
		for i in N + 1:
			rim.append(_lens(TAU * i / N, 1.0, side))
		Specs.tube(st, rim, WIRE, WIRE, GOLD)
		for i in N:
			for k in RINGS:
				for c: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]]:
					var p: Vector3 = _lens(TAU * float(c[0]) / N, 1.0 - float(c[1]) / RINGS, side)
					glass.set_normal(Vector3((p.x - side * LENS_X) * 3.0, (p.y + 0.02) * 2.0, 1.0).normalized())
					var tint: Color = TINT.lightened(0.16 * smoothstep(0.03, -0.09, p.y))           # u dołu jaśniejsze
					tint.a = lerpf(0.66, 0.90, smoothstep(-0.085, 0.035, p.y))
					glass.set_color(tint)
					glass.add_vertex(p)
		# Zauszniki: zawias, prosto nad ucho i haczyk za nie.
		var hinge: Vector3 = _lens(TAU * 0.195, 1.0, side)
		Specs.tube(st, PackedVector3Array([hinge + Vector3(-side * 0.003, 0, 0), hinge + Vector3(side * 0.014, 0.0, -0.008)]), 0.0092, 0.0092, GOLD)
		var arm := PackedVector3Array([hinge + Vector3(side * 0.008, 0, -0.002), Vector3(side * 0.226, 0.012, -0.085), Vector3(side * 0.246, 0.010, -0.17),
				Vector3(side * 0.258, 0.008, -0.25), Vector3(side * 0.266, 0.000, -0.292), Vector3(side * 0.266, -0.034, -0.318)])
		Specs.tube(st, Specs.smooth(arm, 5), WIRE * 0.95, WIRE * 0.85, GOLD)
	# Dwa mostki: łuk nad nosem i prosta poprzeczka wyżej.
	for b: Array in [[-0.004, 0.012], [0.026, 0.004]]:
		var bridge := PackedVector3Array()
		for i in 11:
			var f: float = i / 10.0 * 2.0 - 1.0
			bridge.append(Vector3(f * _inner(b[0]), float(b[0]) + float(b[1]) * (1.0 - f * f), 0.012 * (1.0 - f * f)))
		Specs.tube(st, bridge, WIRE, WIRE, GOLD)
	st.index()
	var mesh: ArrayMesh = st.commit()
	var gold := StandardMaterial3D.new()
	gold.vertex_color_use_as_albedo = true
	gold.vertex_color_is_srgb = true
	gold.metallic = 0.6
	gold.roughness = 0.28
	mesh.surface_set_material(0, gold)
	glass.index()
	glass.commit(mesh)
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.vertex_color_use_as_albedo = true
	clear.vertex_color_is_srgb = true
	clear.roughness = 0.08
	clear.metallic_specular = 0.9
	clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(1, clear)
	_shape = mesh
	return mesh


## Brzeg szkła (łezka: szeroko u góry, zwężona i odchylona na zewnątrz u dołu). Kąt od góry, na zewnątrz; `k` - od środka.
static func _lens(a: float, k: float, side: float) -> Vector3:
	var u: float = sin(a)
	var v: float = cos(a)
	var x: float = signf(u) * pow(absf(u), 0.88) * (0.077 if u > 0.0 else 0.070) * lerpf(1.0, 0.94, smoothstep(0.1, -1.0, v))
	var y: float = (0.042 * pow(absf(v), 0.8) if v > 0.0 else -0.092 * pow(absf(v), 0.80)) + 0.008 * u
	x = (x + 0.010 * smoothstep(0.1, -1.0, v)) * k
	y = (y + 0.02) * k - 0.02
	var out: float = absf(LENS_X + x)
	return Vector3(side * out, y, -0.55 * out * out + 0.010 * (1.0 - k * k))


## Wewnętrzny brzeg szkła na wysokości `y`.
static func _inner(y: float) -> float:
	var best: float = 0.03
	var gap: float = INF
	for i in range(18, 37):
		var p: Vector3 = _lens(TAU * i / 36.0, 1.0, 1.0)
		if p.y > -0.02 and absf(p.y - y) < gap:
			gap = absf(p.y - y)
			best = p.x
	return best
