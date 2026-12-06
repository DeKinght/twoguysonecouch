class_name VanStyle
extends Node3D
## Wygląd dostawczaka z warsztatu (poza lakierem, który robi sam Van):
##   okleina na obu bokach paki, przyciemniane szyby, reflektory, tablice rejestracyjne,
##   kolor felg i klakson (Q w aucie, słyszą wszyscy).
## Dziecko Vana o stałej nazwie "Style" (ta sama ścieżka RPC u wszystkich). Stan bierze
## z Company (van_params, extras); warsztat pokazuje nim podgląd przed kupnem (preview).
##
## Wymiary w jednostkach modelu Kenney (mnożone przez Van.S), zmierzone na delivery.glb:
##   bok paki: z -1,58..0,47, y 0,15..1,40 (3,40 x 2,08 m), ściana na x = +-0,65,
##   reflektory: przód z = 1,525, x +-0,275..0,55, y 0,45..0,575,
##   miejsce na tablicę: tył z = -1,625, y = 0,25; przód z = 1,625, y = 0,2.
## To współrzędne siatki "body", która w modelu jest przesunięta (body.position) - _at() to dolicza.

## Warstwa renderu karoserii: tylko na nią padają okleiny (nie na koła i nie na otoczenie).
const LIVERY_LAYER: int = 1 << 12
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

var van: Van
var _body_offset: Vector3 = Vector3.ZERO
var _decals: Array[Decal] = []
var _glass: BaseMaterial3D
var _glass_base: Color
var _rims: Array[BaseMaterial3D] = []
var _rim_texture: Texture2D
var _lamp_glow: StandardMaterial3D
var _lamps: Array[Node3D] = []
var _plates: Array[MeshInstance3D] = []
var _plate_labels: Array[Label3D] = []
var _horn: AudioStreamPlayer3D
var _horn_path: String = ""
var _horn_time: float = 0.0


func _ready() -> void:
	van = get_parent() as Van
	var body := van.get_node_or_null("Model/body") as Node3D
	if body != null:
		_body_offset = body.position
	_setup_livery()
	_setup_glass()
	_setup_rims()
	_setup_lamps()
	_setup_plates()
	_horn = AudioStreamPlayer3D.new()
	_horn.unit_size = 12.0
	_horn.max_distance = 90.0
	_horn.position = _at(Vector3(0, 0.5, 1.4))
	add_child(_horn)
	Company.changed.connect(refresh)
	refresh()


## Punkt siatki "body" (jednostki modelu) -> lokalnie w aucie [m].
func _at(p: Vector3) -> Vector3:
	return (p + _body_offset) * Van.S


func _process(delta: float) -> void:
	_horn_time -= delta


## Wygląd z zamontowanych części (po podglądzie w warsztacie też to wołamy).
func refresh() -> void:
	preview(Company.van_params(), str(Company.extras.get("plate_text", Company.DEFAULT_PLATE)))


## Wygląd z dowolnych parametrów (UpgradeCatalog.params) - podgląd w warsztacie.
func preview(p: Dictionary, plate_text: String = "") -> void:
	var livery: String = p.get("livery", "")
	for d in _decals:
		d.texture_albedo = load(livery) if livery != "" and ResourceLoader.exists(livery) else null
		d.visible = d.texture_albedo != null
	var tint: Color = p.get("tint", Color(0, 0, 0, 0))
	if _glass != null:
		_glass.albedo_color = _glass_base if tint.a <= 0.01 else tint
		_glass.metallic = 0.8 if tint.a > 0.01 and tint.v > 0.4 else 0.0  # jasny = lustrzany
	var rim: Color = p.get("rim_color", Color(0, 0, 0, 0))
	for m in _rims:
		m.albedo_texture = _rim_texture if rim.a < 0.5 else null
		m.albedo_color = Color.WHITE if rim.a < 0.5 else rim
		m.metallic = 0.0 if rim.a < 0.5 else 0.6
		m.roughness = 1.0 if rim.a < 0.5 else 0.35
	var lamp: Color = p.get("lights", Color(0, 0, 0, 0))
	for l in _lamps:
		l.visible = lamp.a > 0.5
	if lamp.a > 0.5:
		_lamp_glow.albedo_color = lamp
		_lamp_glow.emission = lamp
		for l in _lamps:
			(l.get_node("Beam") as SpotLight3D).light_color = lamp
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

## Okleina: Decal na każdym boku paki, widoczny tylko na karoserii (warstwa LIVERY_LAYER).
func _setup_livery() -> void:
	var body := van.get_node_or_null("Model/body") as MeshInstance3D
	if body == null:
		return
	body.layers |= LIVERY_LAYER
	var s: float = Van.S
	var length: float = (0.47 + 1.58) * s
	var height: float = (1.40 - 0.15) * s
	var center_z: float = (0.47 - 1.58) * 0.5 * s
	var center_y: float = (1.40 + 0.15) * 0.5 * s
	for side: float in [1.0, -1.0]:
		var d := Decal.new()
		d.name = "LiveryL" if side > 0 else "LiveryR"
		d.size = Vector3(length, 0.11 * s, height)  # głębokość obejmuje tylko zewnętrzną ścianę
		# Lokalnie: Y = na zewnątrz (rzut do środka), X = poziomo obrazka, Z = w dół obrazka.
		# Lewy bok (+X): obrazek od przodu (lewo) do tyłu (prawo); prawy bok - odwrotnie.
		var x_axis := Vector3(0, 0, -side)
		var y_axis := Vector3(side, 0, 0)
		d.transform = Transform3D(Basis(x_axis, y_axis, x_axis.cross(y_axis)),
				_at(Vector3(0.645 * side, center_y / s, center_z / s)))
		d.cull_mask = LIVERY_LAYER
		d.upper_fade = 0.0
		d.lower_fade = 0.0
		d.normal_fade = 0.4  # nie na ściankach patrzących do środka paki
		d.visible = false
		add_child(d)
		_decals.append(d)


## Szyby: przezroczysta powierzchnia karoserii (zrobiona przez Van._build_body_glass).
func _setup_glass() -> void:
	var body := van.get_node_or_null("Model/body") as MeshInstance3D
	if body == null or body.mesh == null:
		return
	for i in body.mesh.get_surface_count():
		var m := body.mesh.surface_get_material(i) as BaseMaterial3D
		if m != null and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			_glass = m
			_glass_base = m.albedo_color
			return


## Felgi: jasne fragmenty tekstury kół dostają osobny materiał (opony zostają czarne).
func _setup_rims() -> void:
	for node: Node in van.find_children("wheel-*", "MeshInstance3D", true, false):
		var wheel := node as MeshInstance3D
		if not (wheel.mesh is ArrayMesh):
			continue
		var base := wheel.mesh.surface_get_material(0) as BaseMaterial3D
		if base == null or base.albedo_texture == null:
			continue
		var image: Image = base.albedo_texture.get_image()
		if image == null:
			continue
		if image.is_compressed():
			image.decompress()
		_rim_texture = base.albedo_texture
		var arrays: Array = wheel.mesh.surface_get_arrays(0)
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			continue
		var tire := PackedInt32Array()
		var rim := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var uv: Vector2 = (uvs[idx[t]] + uvs[idx[t + 1]] + uvs[idx[t + 2]]) / 3.0
			var c: Color = image.get_pixel(clampi(int(uv.x * image.get_width()), 0, image.get_width() - 1),
					clampi(int(uv.y * image.get_height()), 0, image.get_height() - 1))
			var target: PackedInt32Array = rim if c.v > 0.45 else tire
			for k in 3:
				target.append(idx[t + k])
		if rim.is_empty():
			continue
		var mesh := ArrayMesh.new()
		var rim_mat := base.duplicate() as BaseMaterial3D
		for part: Array in [[tire, base], [rim, rim_mat]]:
			var a: Array = arrays.duplicate()
			a[Mesh.ARRAY_INDEX] = part[0]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mesh.surface_set_material(mesh.get_surface_count() - 1, part[1])
		wheel.mesh = mesh
		_rims.append(rim_mat)


## Reflektory: świecące szybki na żółtych kloszach z modelu + snop światła do przodu.
func _setup_lamps() -> void:
	var s: float = Van.S
	_lamp_glow = StandardMaterial3D.new()
	_lamp_glow.emission_enabled = true
	_lamp_glow.emission_energy_multiplier = 2.5
	_lamp_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side: float in [1.0, -1.0]:
		var lamp := Node3D.new()
		lamp.name = "Lamp" + ("L" if side > 0 else "R")
		lamp.position = _at(Vector3(0.4125 * side, 0.512, 1.527))
		var glow := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.275 * s, 0.125 * s)
		quad.material = _lamp_glow
		glow.mesh = quad
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(glow)
		var beam := SpotLight3D.new()
		beam.name = "Beam"
		beam.rotation = Vector3(-0.08, PI, 0.0)  # SpotLight świeci w -Z; auto patrzy w +Z
		beam.spot_range = 16.0
		beam.spot_angle = 32.0
		beam.light_energy = 2.0
		beam.shadow_enabled = false
		lamp.add_child(beam)
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)


## Tablice z tyłu i z przodu: tło z tekstury (kolor ze stylu) + tekst Label3D.
func _setup_plates() -> void:
	var texture: Texture2D = load(PLATE_TEXTURE) if ResourceLoader.exists(PLATE_TEXTURE) else null
	for spot: Array in [[_at(Vector3(0, 0.25, -1.627)), PI], [_at(Vector3(0, 0.16, 1.627)), 0.0]]:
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
