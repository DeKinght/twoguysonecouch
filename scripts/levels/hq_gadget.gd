class_name HqGadget
extends StaticBody3D
## Rzecz w Siedzibie na E (kran, spłuczka, prysznic, ekspres, kanapa...): podpis, efekt, dźwięk i co robi przy niej postać.
## Stan włącza host, każdy gracz robi efekt u siebie. Rodzaje: KINDS.
##   text / off - podpis (off, gdy działa); hold [s] - samo się wyłącza (0 = do ponownego E); sound - pętla albo jeden dźwięk.

##   act - co robi postać (Emotes.USES albo zwykła emotka), at = [ile metrów przed rzeczą staje, czy tyłem do niej].
##   say - zamiast czynności przeczytasz coś mądrego.
const KINDS: Dictionary = {
	"kran": {"text": "Umyj łapy", "hold": 4.4, "loop": "kran", "act": "mycie", "at": [0.6, false]},
	"prysznic": {"text": "Weź prysznic", "hold": 8.7, "loop": "prysznic", "act": "prysznic", "at": [0.36, true]},
	"spluczka": {"text": "Spuść wodę", "hold": 4.5, "once": "spluczka"},
	"sedes": {"text": "Zasiądź na tronie", "hold": 1.0, "act": "tron", "at": [0.21, true]},
	"pisuar": {"text": "Skorzystaj", "hold": 1.0, "act": "pee", "at": [0.46, false]},
	"suszarka": {"text": "Osusz łapy", "hold": 4.4, "loop": "suszarka", "act": "suszenie", "at": [0.53, false]},
	"lustro": {"text": "Popraw wąsa", "hold": 1.0, "act": "lustro", "at": [0.86, false]},
	"dystrybutor": {"text": "Nalej wody", "hold": 2.2, "once": "bul", "act": "kubek", "at": [0.8, false]},
	"kawa": {"text": "Zaparz kawę", "hold": 4.0, "once": "ekspres", "act": "kawa", "at": [0.98, false]},
	"kanapa": {"text": "Klapnij na kanapę", "hold": 1.0, "act": "siad", "at": [0.62, true]},
	"kompresor": {"text": "Włącz kompresor", "off": "Wyłącz kompresor", "hold": 20.0, "loop": "kompresor"},
	"sejf": {"text": "Zajrzyj do sejfu", "hold": 1.5, "say": ["W sejfie: 2 zł, guzik i kanapka z 2011.", "Szyfr to 1234. Nikt nie zgadł, bo nikt nie próbował.",
			"Pusto. Złodziej zostawił liścik: „Wstyd mi za was”.", "Akt własności kanapy. Oprawiony."]},
	"tablica": {"text": "Przejrzyj plan", "hold": 1.5, "say": ["Plan: 1. kanapa. 2. druga kanapa. 3. chiropraktyk.", "Czerwona nitka prowadzi do kebaba. To skrót.",
			"Ktoś przypiął zwolnienie lekarskie. Z rysunkiem pleców.", "Karteczka: „NIE WNOSIĆ PIANINA PRZEZ OKNO. ZNOWU.”"]},
	"drukarka": {"text": "Drukuj", "hold": 2.0, "say": ["Drukarka wypluła kartkę: „BRAK KARTEK”.", "Wydruk: faktura za 0 zł. Z podpisem i pieczątką.",
			"Zacięła się. Wygrała tę rundę.", "Wyszło 14 stron testowych i jeden przepis na bigos."]},
	"akwarium": {"text": "Nakarm rybkę", "hold": 1.5, "say": ["Rybka patrzy z wdzięcznością. Albo z głodem.", "To jej szósty obiad dzisiaj. Kto jeszcze karmi?!",
			"Rybka ma na imię Prezes. Naprawdę."]},
}

var kind: String = ""
var size: Vector3 = Vector3.ONE
var on: bool = false
var _left: float = 0.0
var _fx: Array[CPUParticles3D] = []
var _noise: AudioStreamPlayer3D
var _t: float = 0.0
var _user: int = 0        ## kto właśnie korzysta (dopóki siedzi, nikt inny nie usiądzie)


func _init() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	add_child(cs)
	match kind:
		"kran":
			_fx = [_stream(Vector3(0, 0.02, 0.054), 0.012, 26, 0.22)]
		"prysznic":
			_fx = [_stream(Vector3(0.0, 1.18, 0.25), 0.1, 90, 0.75), _steam(Vector3(-0.1, 0.4, 0.35))]
		"dystrybutor":
			_fx = [_stream(Vector3(0, -0.02, 0.2), 0.006, 14, 0.16)]
		"kawa":
			_fx = [_steam(Vector3(-0.3, 0.15, 0.1), 0.35)]
		"suszarka":
			_fx = [_steam(Vector3(0, -0.2, 0.0), 0.5, Vector3.DOWN)]
	set_physics_process(false)


func interact_text() -> String:
	var k: Dictionary = KINDS[kind]
	if on:
		return k.get("off", "Zajęte" if k.has("act") else "")
	return k["text"]


func interact() -> void:
	if on and not KINDS[kind].has("off"):
		return
	if multiplayer.is_server():
		_server_use(multiplayer.get_unique_id())
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_server_use(multiplayer.get_remote_sender_id())


func _server_use(peer: int) -> void:
	if on and not KINDS[kind].has("off"):
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_set(not on, peer)
	else:
		_rpc_set.rpc(not on, peer)


## Koniec liczy każdy u siebie (hold) - dźwięk i woda nie muszą być co do klatki równe.
@rpc("authority", "call_local", "reliable")
func _rpc_set(now: bool, peer: int) -> void:
	on = now
	_user = peer
	_t = 0.0
	_left = float(KINDS[kind]["hold"])
	for p: CPUParticles3D in _fx:
		p.emitting = on
	var k: Dictionary = KINDS[kind]
	if on and k.has("once"):
		_play(k["once"], false)
	elif k.has("loop"):
		_play(k["loop"], true) if on else _noise.stop()
	set_physics_process(on)
	if on and peer == multiplayer.get_unique_id():
		_act(Net.get_player(peer))


## Co robi postać tego, kto użył: staje na swoim miejscu i odgrywa czynność (albo tylko sięga ręką).
func _act(who: Player) -> void:
	if who == null:
		return
	var k: Dictionary = KINDS[kind]
	if not k.has("act"):
		who.show_act("use")
		if k.has("say"):
			get_tree().call_group("hud", "show_alert", (k["say"] as Array).pick_random(), "CartoonPanel")
		return
	var out: Vector3 = global_basis.z
	var at: Array = k["at"]
	var feet: float = who.global_position.y
	who.velocity = Vector3.ZERO
	who.global_position = Vector3(global_position.x + out.x * at[0], feet, global_position.z + out.z * at[0])
	var look: Vector3 = out if at[1] else -out
	who.rotation.y = atan2(-look.x, -look.z)
	who.request_emote(k["act"])


func _physics_process(delta: float) -> void:
	_t += delta
	_left -= delta
	if _left > 0.0:
		return
	var who: Player = Net.get_player(_user)
	if KINDS[kind].has("act") and who != null and who.emotes != null and who.emotes.current == KINDS[kind]["act"] \
			and Vector2(who.global_position.x - global_position.x, who.global_position.z - global_position.z).length() < 1.6:
		if not KINDS[kind].has("loop"):
			return   # dalej siedzi
	on = false
	for p: CPUParticles3D in _fx:
		p.emitting = false
	if _noise != null and KINDS[kind].has("loop"):
		_noise.stop()
	set_physics_process(false)


func _play(sound: String, looped: bool) -> void:
	if _noise == null:
		_noise = AudioStreamPlayer3D.new()
		_noise.unit_size = 4.0
		_noise.max_distance = 22.0
		_noise.volume_db = -4.0
		_noise.bus = &"Effects"
		add_child(_noise)
		var s: AudioStreamWAV = (load("res://assets/audio/hq/%s.wav" % sound) as AudioStreamWAV).duplicate()
		if looped:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = roundi(s.get_length() * s.mix_rate)
		_noise.stream = s
	_noise.play()


static var _drop_mesh: Mesh
static var _puff_mesh: Mesh


func _stream(at: Vector3, radius: float, amount: int, life: float) -> CPUParticles3D:
	if _drop_mesh == null:
		var m := CapsuleMesh.new()
		m.radius = 0.006
		m.height = 0.07
		m.radial_segments = 6
		m.rings = 2
		m.material = _soft(Color(0.62, 0.86, 0.96, 0.75))
		_drop_mesh = m
	var p := _emitter(at, amount, life, _drop_mesh)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.DOWN
	p.spread = 2.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 0.9
	return p


func _steam(at: Vector3, power: float = 0.5, dir: Vector3 = Vector3.UP) -> CPUParticles3D:
	if _puff_mesh == null:
		var m := SphereMesh.new()
		m.radius = 0.09
		m.height = 0.18
		m.radial_segments = 10
		m.rings = 5
		m.material = _soft(Color(1, 1, 1, 0.16))
		_puff_mesh = m
	var p := _emitter(at, 14, 1.6, _puff_mesh)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08
	p.direction = dir
	p.spread = 24.0
	p.gravity = Vector3(0, 0.15, 0)
	p.initial_velocity_min = power * 0.6
	p.initial_velocity_max = power
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.3))
	fade.add_point(Vector2(0.4, 1.0))
	fade.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = fade
	return p


func _emitter(at: Vector3, amount: int, life: float, mesh: Mesh) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = life
	p.mesh = mesh
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


static func _soft(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
