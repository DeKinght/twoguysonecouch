class_name VanStyle
extends Node3D
## Wygląd dostawczaka z warsztatu: które części modelu widać (zderzak, grill, dach, wydech...),
## felgi i opony, wykończenie lakieru, okleina, szyby, światła, neony, tablice, klakson (Q)
## i płomienie nitro. Sam kolor lakieru ustawia Van (preview_paint).
## Dziecko Vana o stałej nazwie "Style" (ta sama ścieżka RPC u wszystkich). Stan bierze
## z Company (van_params, extras); warsztat pokazuje nim podgląd przed kupnem (preview).
##
## Części to węzły modelu "<kategoria>_<numer>" (tools/blender/player_van.py) - widać tylko ten
## numer, który jest w parametrze o nazwie kategorii. Nowa część = nowy węzeł + wpis w katalogu.
## Wymiary w jednostkach modelu (mnożone przez Van.S).

## Warstwa renderu karoserii: tylko na nią padają okleiny (nie na koła i nie na otoczenie).
const LIVERY_LAYER: int = 1 << 12
## Reszta paki (listwy, wyposażenie). Neon spod auta omija obie warstwy - nie świeci przez podłogę.
const CARGO_LAYER: int = 1 << 13
const SOUND_DIR: String = "res://assets/audio/workshop/"
const PLATE_TEXTURE: String = "res://assets/textures/plate_blank.png"
const PLATE_SIZE: Vector2 = Vector2(0.52, 0.12)
## Style tablic: [kolor tła, kolor napisu].
const PLATE_STYLES: Array = [
	[Color(1, 1, 1), Color(0.08, 0.08, 0.1)],
	[Color(1.0, 0.82, 0.25), Color(0.08, 0.08, 0.1)],
	[Color(0.12, 0.12, 0.14), Color(0.95, 0.95, 0.9)],
	[Color(0.95, 0.6, 0.25), Color(0.2, 0.1, 0.03)],
	[Color(1.0, 0.55, 0.78), Color(0.25, 0.05, 0.15)],
]
const HORN_COOLDOWN: float = 0.35
## Kategorie części w modelu (nazwy parametrów w UpgradeCatalog i przedrostki węzłów).
const PARTS: Array[String] = ["bumper", "grille", "roof", "exhaust", "skirt", "spoiler", "bling", "nitro", "cargo", "neon"]
## Wykończenie lakieru: [metaliczność, szorstkość, perła].
const FINISHES: Array = [
	[0.15, 0.3, 0.0], [0.7, 0.32, 0.0], [0.0, 0.95, 0.0], [0.35, 0.2, 0.9], [1.0, 0.06, 0.0],
]
## Skąd bucha nitro dla każdego wydechu: [[miejsce, kierunek], ...] (jednostki modelu).
const FLAMES: Array = [
	[[Vector3(-0.42, 0.17, -1.64), Vector3(0, 0, -1)]],
	[[Vector3(0.83, 0.24, -0.28), Vector3(0.6, 0, -1)], [Vector3(-0.83, 0.24, -0.28), Vector3(-0.6, 0, -1)]],
	[[Vector3(0.8, 1.88, 0.43), Vector3(0.1, 1, -0.6)], [Vector3(-0.8, 1.88, 0.43), Vector3(-0.1, 1, -0.6)]],
	[[Vector3(0.5, 0.2, -1.72), Vector3(0, 0, -1)], [Vector3(-0.5, 0.2, -1.72), Vector3(0, 0, -1)]],
]

var van: Van
var _model: Node3D
var _decals: Array[Decal] = []
var _rim_meshes: Array[Mesh] = []
var _tire_meshes: Array[Mesh] = []
var _part_nodes: Dictionary = {}  ## kategoria -> {numer: MeshInstance3D}
var _neon_light: OmniLight3D
var _flames: Array[CPUParticles3D] = []
var _flame_exhaust: int = -1
var _nitro_snd: AudioStreamPlayer3D
var _lamps: Array[SpotLight3D] = []
var _plates: Array[MeshInstance3D] = []
var _plate_labels: Array[Label3D] = []
var _horn: AudioStreamPlayer3D
var _horn_path: String = ""
var _horn_time: float = 0.0


func _ready() -> void:
	van = get_parent() as Van
	_model = van.get_node("Model") as Node3D
	_setup_parts()
	_setup_livery()
	_setup_lamps()
	_setup_plates()
	_setup_nitro()
	_horn = AudioStreamPlayer3D.new()
	_horn.unit_size = 12.0
	_horn.max_distance = 90.0
	_horn.position = Vector3(0, 0.65, 1.4) * Van.S
	add_child(_horn)
	Company.changed.connect(refresh)
	refresh()


func _process(delta: float) -> void:
	_horn_time -= delta
	# Światła stopu i płomienie z replikowanego stanu auta - tak samo u wszystkich.
	var braking: bool = van.driver_id() != 0 and ((van.net_throttle < -0.05 and van.net_speed > 0.5)
			or (van.net_throttle > 0.05 and van.net_speed < -0.5))
	van.mat_cab.set_shader_parameter("brake", 1.0 if braking else 0.0)
	for f in _flames:
		f.emitting = van.net_boost
	if van.net_boost != _nitro_snd.playing and _nitro_snd.stream != null:
		if van.net_boost:
			_nitro_snd.play()
		else:
			_nitro_snd.stop()


## Wygląd z zamontowanych części (po podglądzie w warsztacie też to wołamy).
func refresh() -> void:
	preview(Company.van_params(), str(Company.extras.get("plate_text", Company.DEFAULT_PLATE)))


## Wygląd z dowolnych parametrów (UpgradeCatalog.params) - podgląd w warsztacie.
func preview(p: Dictionary, plate_text: String = "") -> void:
	var livery: String = p.get("livery", "")
	for d in _decals:
		d.texture_albedo = load(livery) if livery != "" and ResourceLoader.exists(livery) else null
		d.visible = d.texture_albedo != null
	for cat: String in PARTS:
		_show_part(cat, int(p.get(cat, 0)))
	for holder: Node3D in van._wheel_meshes:
		(holder.get_node("Rim") as MeshInstance3D).mesh = _pick(_rim_meshes, int(p.get("rim", 0)))
		(holder.get_node("Tire") as MeshInstance3D).mesh = _pick(_tire_meshes, int(p.get("tire", 0)))
	var finish: Array = FINISHES[clampi(int(p.get("finish", 0)), 0, FINISHES.size() - 1)]
	var lamp: Color = p.get("lights", Color(0, 0, 0, 0))
	var tint: Color = p.get("tint", Color(0, 0, 0, 0))
	if tint.a > 0.01:
		tint.a = 1.0  # szyby są zawsze nieprzezroczyste
	var neon: Color = p.get("neon_color", Color.WHITE)
	for mat: ShaderMaterial in [van.mat_cab, van.mat_box]:
		mat.set_shader_parameter("paint_metal", finish[0])
		mat.set_shader_parameter("paint_rough", finish[1])
		mat.set_shader_parameter("pearl", finish[2])
		mat.set_shader_parameter("glass_color", tint)
		mat.set_shader_parameter("rim_color", p.get("rim_color", Color(0, 0, 0, 0)))
		mat.set_shader_parameter("lamp_color", lamp)
		mat.set_shader_parameter("neon_color", neon)
	for beam in _lamps:
		beam.visible = lamp.a > 0.5
		beam.light_color = lamp
	_neon_light.visible = int(p.get("neon", 0)) > 0
	_neon_light.light_color = neon
	_place_flames(int(p.get("exhaust", 0)))
	_plates[1].visible = int(p.get("bumper", 0)) != 3  # taran zasłania przednią tablicę
	var style: Array = PLATE_STYLES[clampi(int(p.get("plate", 0)), 0, PLATE_STYLES.size() - 1)]
	for i in _plates.size():
		(_plates[i].material_override as StandardMaterial3D).albedo_color = style[0]
		_plate_labels[i].modulate = style[1]
		if plate_text != "":
			_plate_labels[i].text = plate_text
	_horn_path = SOUND_DIR + str(p.get("horn", "horn_stock")) + ".wav"


## Odtwarza klakson tylko u siebie (podgląd w warsztacie).
func play_horn_local(horn: String) -> void:
	var path: String = SOUND_DIR + horn + ".wav"
	if ResourceLoader.exists(path):
		_horn.stream = load(path)
		_horn.play()


# --- Klakson w aucie (Q): kierowca prosi hosta, host rozsyła wszystkim ---------------------

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("horn") or Settings.input_blocked() or van == null:
		return
	if van.driver_id() != multiplayer.get_unique_id() or _horn_time > 0.0:
		return
	_horn_time = HORN_COOLDOWN
	if multiplayer.is_server():
		_server_horn(multiplayer.get_unique_id())
	else:
		_rpc_request_horn.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_horn() -> void:
	if multiplayer.is_server():
		_server_horn(multiplayer.get_remote_sender_id())


func _server_horn(peer_id: int) -> void:
	if peer_id != van.driver_id():
		return
	get_tree().call_group("horn_watch", "on_horn", van)  # przechodnie (PedSocial)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_horn()
	else:
		_rpc_horn.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_horn() -> void:
	if ResourceLoader.exists(_horn_path):
		_horn.stream = load(_horn_path)
		_horn.play()


# --- Budowa ---------------------------------------------------------------------------

## Zbiera wymienne części, felgi i opony z modelu (felgi i opony to wzory - z modelu znikają).
func _setup_parts() -> void:
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var bits: PackedStringArray = String(mi.name).rsplit("_", true, 1)
		if bits.size() < 2 or not bits[1].is_valid_int():
			continue
		var n: int = int(bits[1])
		if bits[0] == "rim" or bits[0] == "tire":
			var list: Array[Mesh] = _rim_meshes if bits[0] == "rim" else _tire_meshes
			if list.size() <= n:
				list.resize(n + 1)
			list[n] = mi.mesh
			mi.queue_free()
			continue
		if not _part_nodes.has(bits[0]):
			_part_nodes[bits[0]] = {}
		_part_nodes[bits[0]][n] = mi
	for holder: Node3D in van._wheel_meshes:
		for part: String in ["Rim", "Tire"]:
			(holder.get_node(part) as MeshInstance3D).material_override = van.mat_cab
	if _part_nodes.has("roof") and _part_nodes["roof"].has(3):
		(_part_nodes["roof"][3] as MeshInstance3D).set_instance_shader_parameter("beacon", 1.0)

	_neon_light = OmniLight3D.new()
	_neon_light.position = Vector3(0, 0.12, 0) * Van.S
	_neon_light.omni_range = 4.2
	_neon_light.light_energy = 3.0
	_neon_light.shadow_enabled = false
	_neon_light.light_cull_mask = 0xFFFFF & ~(LIVERY_LAYER | CARGO_LAYER)
	_neon_light.visible = false
	add_child(_neon_light)


func _show_part(cat: String, number: int) -> void:
	var nodes: Dictionary = _part_nodes.get(cat, {})
	for n: int in nodes:
		# Wyposażenie paki się dokłada (pasy leżą na matach), reszta się wyklucza.
		(nodes[n] as MeshInstance3D).visible = n <= number if cat == "cargo" else n == number


func _pick(list: Array[Mesh], n: int) -> Mesh:
	return list[clampi(n, 0, list.size() - 1)] if not list.is_empty() else null


## Okleina: Decal na każdym boku paki, widoczny tylko na jej blachach (warstwa LIVERY_LAYER).
func _setup_livery() -> void:
	var box := _model.get_node_or_null("box") as MeshInstance3D
	if box == null:
		return
	box.layers = LIVERY_LAYER
	var inside: Array = [_model.get_node_or_null("box_trim")]
	inside.append_array((_part_nodes.get("cargo", {}) as Dictionary).values())
	for mi: MeshInstance3D in inside:
		if mi != null:
			mi.layers = CARGO_LAYER
	var s: float = Van.S
	for side: float in [1.0, -1.0]:
		var d := Decal.new()
		d.name = "LiveryL" if side > 0 else "LiveryR"
		# Bok paki między listwami: z -1,56..0,39, y 0,40..1,58; głębokość tylko na zewnętrzną ścianę.
		d.size = Vector3(1.95, 0.1, 1.18) * s
		# Lokalnie: Y = na zewnątrz (rzut do środka), X = poziomo obrazka, Z = w dół obrazka.
		# Lewy bok (+X): obrazek od przodu (lewo) do tyłu (prawo); prawy bok - odwrotnie.
		var x_axis := Vector3(0, 0, -side)
		var y_axis := Vector3(side, 0, 0)
		d.transform = Transform3D(Basis(x_axis, y_axis, x_axis.cross(y_axis)), Vector3(0.735 * side, 0.99, -0.585) * s)
		d.cull_mask = LIVERY_LAYER
		d.upper_fade = 0.0
		d.lower_fade = 0.0
		d.normal_fade = 0.4  # nie na krawędziach nadkola
		d.visible = false
		add_child(d)
		_decals.append(d)


## Snopy światła przed reflektorami (same klosze świecą w shaderze - lamp_color).
func _setup_lamps() -> void:
	for side: float in [1.0, -1.0]:
		var beam := SpotLight3D.new()
		beam.name = "Beam" + ("L" if side > 0 else "R")
		beam.position = Vector3(0.475 * side, 0.585, 1.68) * Van.S
		beam.rotation = Vector3(-0.08, PI, 0.0)  # SpotLight świeci w -Z; auto patrzy w +Z
		beam.spot_range = 16.0
		beam.spot_angle = 32.0
		beam.light_energy = 2.0
		beam.shadow_enabled = false
		beam.visible = false
		add_child(beam)
		_lamps.append(beam)


func _setup_nitro() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.5, 0.0)
	grad.gradient = Gradient.new()
	grad.gradient.set_color(0, Color.WHITE)
	grad.gradient.set_color(1, Color(1, 1, 1, 0))
	mat.albedo_texture = grad
	quad.material = mat
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.45, 0.7, 1.0, 1.0))
	ramp.add_point(0.35, Color(1.0, 0.65, 0.2, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.9, 0.15, 0.05, 0.0))
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0.25))
	for i in 2:
		var f := CPUParticles3D.new()
		f.name = "Flame%d" % i
		f.mesh = quad
		f.emitting = false
		f.amount = 26
		f.lifetime = 0.22
		f.local_coords = true
		f.spread = 7.0
		f.gravity = Vector3.ZERO
		f.initial_velocity_min = 4.0
		f.initial_velocity_max = 6.5
		f.color_ramp = ramp
		f.scale_amount_curve = shrink
		add_child(f)
		_flames.append(f)
	_nitro_snd = AudioStreamPlayer3D.new()
	_nitro_snd.unit_size = 9.0
	_nitro_snd.max_distance = 80.0
	_nitro_snd.position = Vector3(0, 0.3, -1.4) * Van.S
	if ResourceLoader.exists(SOUND_DIR + "nitro.wav"):
		_nitro_snd.stream = load(SOUND_DIR + "nitro.wav")
	add_child(_nitro_snd)


func _place_flames(exhaust: int) -> void:
	if exhaust == _flame_exhaust:
		return
	_flame_exhaust = exhaust
	var spots: Array = FLAMES[clampi(exhaust, 0, FLAMES.size() - 1)]
	for i in _flames.size():
		_flames[i].visible = i < spots.size()
		if i < spots.size():
			_flames[i].position = (spots[i][0] as Vector3) * Van.S
			_flames[i].direction = spots[i][1]


## Tablice z tyłu i z przodu: tło z tekstury (kolor ze stylu) + tekst Label3D.
func _setup_plates() -> void:
	var texture: Texture2D = load(PLATE_TEXTURE) if ResourceLoader.exists(PLATE_TEXTURE) else null
	for spot: Array in [[Vector3(0, 0.305, -1.614) * Van.S, PI], [Vector3(0, 0.25, 1.665) * Van.S, 0.0]]:
		var plate := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = PLATE_SIZE
		plate.mesh = quad
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = texture
		mat.roughness = 0.6
		plate.material_override = mat
		plate.position = spot[0]
		plate.rotation.y = spot[1]
		add_child(plate)
		_plates.append(plate)
		var label := Label3D.new()
		label.font = UITheme.title_font()
		label.font_size = 72
		label.pixel_size = 0.0011
		label.outline_size = 0
		label.position = Vector3(0, -0.004, 0.003)
		label.double_sided = false
		label.shaded = true
		plate.add_child(label)
		_plate_labels.append(label)
