class_name CharacterModel
extends Node3D
## Postać tragarza: szkielet (Skeleton3D, 17 kości), gładka siatka ze skinningiem i animacje.
##
## Siatki (assets/characters/*.res) są wyrzeźbione skryptem tools/characters/sculpt.py
## (miękko łączone kształty + marching cubes, wagi kości płynnie przechodzą na stawach)
## i zamienione na zasoby Godota przez tools/characters/build_meshes.gd.
## Pozycje kości poniżej muszą się zgadzać z BONES w sculpt.py.
##
## Postać stoi stopami w (0, 0, 0) i patrzy w -Z (jak Player).
## Stan ustawia Player co klatkę: update_state(...) - model sam wybiera animację.
##
## Wariant ze "scene" (robotnik) to gotowy model GLB z szkieletem Mixamo (Meshy AI):
## chód i bieg biorą jego własne animacje, a pozostałe stany (stanie, kucanie, noszenie,
## siedzenie, skok, przewrócenie) to animacje proceduralne z tego pliku przeniesione na kości
## Mixamo (_retarget). Robotnik jest postacią główną (MAIN_ONLY): dostaje go każdy gracz.

const VARIANTS: Array[Dictionary] = [
	{"name": "The Worker", "scene": "res://assets/characters/worker/worker_parts.glb"},
	{"name": "Bart", "mesh": "res://assets/characters/bartek.res"},
	{"name": "Olivia", "mesh": "res://assets/characters/ola.res"},
	{"name": "David", "mesh": "res://assets/characters/dawid.res"},
]

## Kości: nazwa, rodzic, położenie względem rodzica (poza spoczynkowa bez rotacji).
const BONES: Array = [
	["Root", "", Vector3.ZERO],
	["Hips", "Root", Vector3(0, 0.72, 0)],
	["Spine", "Hips", Vector3(0, 0.2, 0)],
	["Chest", "Spine", Vector3(0, 0.22, 0)],
	["Neck", "Chest", Vector3(0, 0.22, 0)],
	["Head", "Neck", Vector3(0, 0.08, 0)],
	["UpperArm.L", "Chest", Vector3(-0.31, 0.15, 0)],
	["LowerArm.L", "UpperArm.L", Vector3(-0.05, -0.26, 0)],
	["Hand.L", "LowerArm.L", Vector3(-0.03, -0.22, 0)],
	["UpperArm.R", "Chest", Vector3(0.31, 0.15, 0)],
	["LowerArm.R", "UpperArm.R", Vector3(0.05, -0.26, 0)],
	["Hand.R", "LowerArm.R", Vector3(0.03, -0.22, 0)],
	["UpperLeg.L", "Hips", Vector3(-0.14, -0.04, 0)],
	["LowerLeg.L", "UpperLeg.L", Vector3(0, -0.3, 0)],
	["Foot.L", "LowerLeg.L", Vector3(0, -0.27, 0)],
	["UpperLeg.R", "Hips", Vector3(0.14, -0.04, 0)],
	["LowerLeg.R", "UpperLeg.R", Vector3(0, -0.3, 0)],
	["Foot.R", "LowerLeg.R", Vector3(0, -0.27, 0)],
]
const HIPS_REST: Vector3 = Vector3(0, 0.72, 0)

## Postać główna: wszyscy gracze grają robotnikiem (false = losowy wariant dla każdego).
const MAIN_ONLY: bool = true
const MAIN_VARIANT: int = 0

## Model z Mixamo: nazwy kości odpowiadające kościom animacji proceduralnych.
const MIXAMO_BONES: Dictionary = {
	"Hips": "mixamorig_Hips", "Spine": "mixamorig_Spine", "Chest": "mixamorig_Spine2",
	"Neck": "mixamorig_Neck", "Head": "mixamorig_Head",
	"UpperArm.L": "mixamorig_LeftArm", "LowerArm.L": "mixamorig_LeftForeArm", "Hand.L": "mixamorig_LeftHand",
	"UpperArm.R": "mixamorig_RightArm", "LowerArm.R": "mixamorig_RightForeArm", "Hand.R": "mixamorig_RightHand",
	"UpperLeg.L": "mixamorig_LeftUpLeg", "LowerLeg.L": "mixamorig_LeftLeg", "Foot.L": "mixamorig_LeftFoot",
	"UpperLeg.R": "mixamorig_RightUpLeg", "LowerLeg.R": "mixamorig_RightLeg", "Foot.R": "mixamorig_RightFoot",
}
## Własne animacje modelu dla chodu/biegu i prędkość [m/s], przy której mają tempo 1.0.
const IMPORTED_CLIPS: Dictionary = {"walk": "Walking", "run": "Running", "sprint": "Running"}  # RunFast pochyla postać prawie do poziomu
const IMPORTED_SPEED: Dictionary = {"walk": 1.1, "run": 2.6, "sprint": 3.2}
## Ręce w modelu stoją w A-pose (odchylone ~30° od tułowia) - w animacjach proceduralnych
## przybliżamy je do ciała o tyle stopni.
const MIXAMO_ARM_IN: float = 25.0
## Nogi robotnika są krótsze niż w szkielecie proceduralnym - o tyle skalujemy ruch bioder.
const MIXAMO_LEG_SCALE: float = 0.49
## Wielkość robotnika względem oryginalnego modelu (1.0 = 1,73 m).
const IMPORTED_SCALE: float = 0.8
## Ragdoll robotnika: mnożniki grubości brył, żeby brzuch, głowa z kaskiem i buty leżały na podłodze, a nie w niej.
const RAG_GIRTH: Dictionary = {"pelvis": 2.2, "torso": 1.95, "head": 2.8, "upper_arm": 1.5, "lower_arm": 1.5, "upper_leg": 1.6, "lower_leg": 1.8}
const RAG_REACH: Dictionary = {"lower_arm": 1.7}
const RAG_BOOTS: float = 0.075

## Prędkość [m/s], przy której animacja chodu ma tempo 1.0, i próg biegu.
const WALK_ANIM_SPEED: float = 3.2
const RUN_ANIM_SPEED: float = 6.0
const RUN_THRESHOLD: float = 5.6

var variant: int = 0
var skeleton: Skeleton3D
var anim: AnimationPlayer
## Ragdoll (dziecko szkieletu) - włącza go Player przy przewróceniu.
var ragdoll: Ragdoll

## Obrót głowy w lewo/prawo [rad] dokładany po animacji (np. rozglądanie się w aucie).
var look_yaw: float = 0.0
const MAX_HEAD_YAW: float = deg_to_rad(80.0)
## Pochylenie głowy [rad], + = w górę: tam, gdzie patrzy gracz. Część bierze szyja, żeby głowa nie łamała się w karku.
var look_pitch: float = 0.0
const MAX_HEAD_UP: float = deg_to_rad(42.0)
const MAX_HEAD_DOWN: float = deg_to_rad(48.0)
const NECK_PART: float = 0.35

## Trwająca emotka ("" = brak). Dopóki jest ustawiona, update_state nie zmienia animacji
## (poza przewróceniem i siedzeniem). Ustawia ją Emotes przez play_emote / stop_emote.
var emote: String = ""
## Kroki, zamach rąk, gesty - liczone na żywo i nakładane na animację (tylko robotnik).
var motion: WorkerMotion
## Player podaje prawdziwą prędkość i obrót; bez tego (podglądy) postać idzie przed siebie.
var guided: bool = false

var _mesh_instance: MeshInstance3D
var _state: String = ""
var _head_bone: String = "Head"
## Model z pliku (robotnik): stan -> nazwa animacji w jego AnimationPlayerze.
var _imported: Node3D
var _clips: Dictionary = {}


func setup(variant_index: int) -> void:
	variant = posmod(variant_index, VARIANTS.size())
	if VARIANTS[variant].has("scene"):
		_setup_imported(VARIANTS[variant]["scene"])
	else:
		_build_skeleton()
		_build_mesh(VARIANTS[variant]["mesh"])
		_build_animations()
	play_state("idle")
	ragdoll = Ragdoll.new()
	ragdoll.name = "Ragdoll"
	ragdoll.bone_map = bone_name
	ragdoll.character = get_parent() as Node3D
	skeleton.add_child(ragdoll)
	if motion != null:
		ragdoll.girth = RAG_GIRTH
		ragdoll.reach = RAG_REACH
		ragdoll.boots = RAG_BOOTS
		ragdoll.self_collide = true
		ragdoll.forgive = 0.0
		ragdoll.after_pose = motion.keep_arms_out


## Nazwa kości w szkielecie dla nazwy logicznej (Hips, UpperArm.L...).
func bone_name(logical: String) -> String:
	if _imported != null:
		return MIXAMO_BONES.get(logical, logical)
	return logical


## Warstwa renderowania (np. własna postać niewidoczna dla własnej kamery FPP).
func set_render_layers(mask: int) -> void:
	if _mesh_instance != null:
		_mesh_instance.layers = mask
	if _imported != null:
		for node: Node in _imported.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).layers = mask


## speed: prędkość pozioma [m/s], crouch: 0..1, holding: niesie coś, seated: siedzi w aucie.
func update_state(speed: float, crouch: float, on_floor: bool, down: bool, holding: bool, seated: bool) -> void:
	if motion != null:
		if not guided:
			motion.velocity = Vector3(0, 2.0 if not on_floor else 0.0, -speed)
		motion.on_floor = on_floor
		motion.crouch = crouch
		motion.holding = holding
		motion.active = (emote == "" or emote == motion.emote) and not down and not seated
	if emote != "" and not down and not seated and (motion == null or motion.emote != emote):
		anim.speed_scale = 1.0
		return  # animacja emotki gra do końca (albo do stop_emote)
	var state: String
	if down:
		state = "fall"
	elif seated:
		state = "sit"
	elif not on_floor:
		state = "jump"
	elif crouch > 0.5:
		state = "crouch_walk" if speed > 0.4 else "crouch"
	elif holding:
		state = "carry_walk" if speed > 0.4 else "carry"
	elif speed > RUN_THRESHOLD:
		state = "run"
	elif speed > 0.4:
		state = "walk"
	else:
		state = "idle"
	if motion != null and not down and not seated:
		# Nogi, ręce w ruchu i lot dokłada WorkerMotion - klip daje tylko postawę.
		play_state("crouch" if crouch > 0.5 else ("carry" if holding else "idle"))
		anim.speed_scale = 1.0
		return
	if _imported != null:
		_update_imported(state, speed)
		return
	play_state(state)
	match state:
		"walk", "carry_walk", "crouch_walk":
			anim.speed_scale = clampf(speed / (WALK_ANIM_SPEED * (0.5 if state == "crouch_walk" else 1.0)), 0.5, 1.8)
		"run":
			anim.speed_scale = clampf(speed / RUN_ANIM_SPEED, 0.8, 1.4)
		_:
			anim.speed_scale = 1.0


## Po nałożeniu animacji: dokręcamy głowę w stronę, w którą patrzy gracz (z limitem szyi).
func _apply_look() -> void:
	if motion != null:
		motion.apply()
	if absf(look_pitch) > 0.001 and _state != "fall" and (emote == "" or motion != null and motion.emote != ""):
		var pitch: float = clampf(look_pitch, -MAX_HEAD_DOWN, MAX_HEAD_UP)
		_tilt(skeleton.find_bone(bone_name("Neck")), pitch * NECK_PART)
		_tilt(skeleton.find_bone(_head_bone), pitch * (1.0 - NECK_PART))
	if absf(look_yaw) < 0.001:
		return
	var head: int = skeleton.find_bone(_head_bone)
	var yaw: float = clampf(wrapf(look_yaw, -PI, PI), -MAX_HEAD_YAW, MAX_HEAD_YAW)
	skeleton.set_bone_pose_rotation(head, Quaternion(Vector3.UP, yaw) * skeleton.get_bone_pose_rotation(head))


## Pochyla kość wokół poprzecznej osi postaci (niezależnie od tego, jak ustawiły ją animacja i rodzic).
func _tilt(bone: int, angle: float) -> void:
	if bone < 0:
		return
	var side := Vector3.RIGHT if _imported == null else Vector3.LEFT  # model z pliku patrzy w +Z
	var parent: int = skeleton.get_bone_parent(bone)
	var axis: Vector3 = side if parent < 0 else skeleton.get_bone_global_pose(parent).basis.orthonormalized().inverse() * side
	skeleton.set_bone_pose_rotation(bone, Quaternion(axis.normalized(), angle) * skeleton.get_bone_pose_rotation(bone))


func play_state(state: String) -> void:
	if state == _state:
		return
	_state = state
	anim.play(_clips.get(state, state), 0.2)


## Emotka od początku (animacja "emote_<nazwa>", bez pętli).
func play_emote(emote_name: String) -> void:
	emote = emote_name
	if motion != null and WorkerEmotes.has(emote_name):
		motion.start_emote(emote_name)
		return
	_state = "emote_" + emote_name
	anim.speed_scale = 1.0
	anim.play(_clips.get(_state, _state), 0.25)
	anim.seek(0.0, true)


## Koniec emotki: następne update_state wybierze zwykłą animację.
func stop_emote() -> void:
	emote = ""
	if motion != null and motion.emote != "":
		motion.start_emote("")
		return
	_state = ""


func has_emote(emote_name: String) -> bool:
	if motion != null and WorkerEmotes.has(emote_name):
		return true
	var state: String = "emote_" + emote_name
	return anim != null and anim.has_animation(_clips.get(state, state))


## Kość względem postaci (węzła CharacterModel): bieżąca poza albo spoczynkowa.
## bone: nazwa w szkielecie (bone_name("Hand.R") albo np. "mixamorig_RightHandIndex2").
func bone_transform(bone: String, rest: bool = false) -> Transform3D:
	var i: int = skeleton.find_bone(bone)
	if i < 0:
		return Transform3D.IDENTITY
	var to_model: Transform3D = transform.affine_inverse() * _skeleton_in_parent()
	return to_model * (skeleton.get_bone_global_rest(i) if rest else skeleton.get_bone_global_pose(i))


func has_bone(bone: String) -> bool:
	return skeleton.find_bone(bone) >= 0


## Szkielet względem rodzica postaci (bez global_transform - działa też poza drzewem sceny).
func _skeleton_in_parent() -> Transform3D:
	var t: Transform3D = skeleton.transform
	var n: Node = skeleton.get_parent()
	while n != null and n != get_parent():
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _build_skeleton() -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	for b: Array in BONES:
		var idx: int = skeleton.add_bone(b[0])
		if b[1] != "":
			skeleton.set_bone_parent(idx, skeleton.find_bone(b[1]))
		skeleton.set_bone_rest(idx, Transform3D(Basis.IDENTITY, b[2]))
	skeleton.reset_bone_poses()


func _build_mesh(path: String) -> void:
	var mesh := (load(path) as ArrayMesh).duplicate() as ArrayMesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true  # kolory z palety są w sRGB
	mat.roughness = 0.85
	mat.metallic_specular = 0.25
	mat.rim_enabled = true  # lekka poświata na krawędziach - "miękki", bajkowy wygląd
	mat.rim = 0.25
	mat.rim_tint = 0.6
	mesh.surface_set_material(0, mat)
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "Body"
	_mesh_instance.mesh = mesh
	skeleton.add_child(_mesh_instance)
	_mesh_instance.skeleton = NodePath("..")
	_mesh_instance.skin = skeleton.create_skin_from_rest_transforms()


# --- Animacje ----------------------------------------------------------------------------
# Kąty w stopniach (X, Y, Z). Konwencja: +X na udzie/ramieniu = do przodu,
# -X na łydce = zgięcie kolana, +X na przedramieniu = zgięcie łokcia,
# -X na kręgosłupie/klatce = pochylenie do przodu.

func _build_animations() -> void:
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	anim.mixer_applied.connect(_apply_look)
	add_child(anim)
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _anim_idle())
	lib.add_animation("walk", _anim_walk(0.8, 28.0, 1.0, false))
	lib.add_animation("run", _anim_walk(0.55, 48.0, 1.6, false))
	lib.add_animation("carry", _anim_carry(false))
	lib.add_animation("carry_walk", _anim_carry(true))
	lib.add_animation("crouch", _anim_crouch(false))
	lib.add_animation("crouch_walk", _anim_crouch(true))
	lib.add_animation("sit", _anim_sit())
	lib.add_animation("jump", _anim_jump())
	lib.add_animation("fall", _anim_fall())
	var emotes: Dictionary = _emote_animations()
	for emote_name: String in emotes:
		lib.add_animation("emote_" + emote_name, emotes[emote_name])
	anim.add_animation_library("", lib)


## Animacja z kluczy: rots = {kość: [[czas, Vector3(stopnie)], ...]}, hips = [[czas, przesunięcie]].
## Kości bez kluczy dostają rotację zerową (żeby poprzednia animacja ich nie "zostawiła").
func _make(length: float, rots: Dictionary, hips: Array = [], loop: bool = true) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for b: Array in BONES:
		var bone: String = b[0]
		if bone == "Root":
			continue
		var t: int = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath("Skeleton3D:" + bone))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		var keys: Array = rots.get(bone, [[0.0, Vector3.ZERO]])
		for k: Array in keys:
			var e: Vector3 = k[1]
			a.rotation_track_insert_key(t, k[0], Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z))))
	var tp: int = a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tp, NodePath("Skeleton3D:Hips"))
	a.track_set_interpolation_type(tp, Animation.INTERPOLATION_CUBIC)
	if hips.is_empty():
		hips = [[0.0, Vector3.ZERO]]
	for k: Array in hips:
		a.position_track_insert_key(tp, k[0], HIPS_REST + (k[1] as Vector3))
	return a


## Klucze okresowe: wartości v równo rozłożone w czasie, ostatni klucz = pierwszy (pętla).
func _cycle(length: float, values: Array) -> Array:
	var out: Array = []
	var n: int = values.size()
	for i in n:
		out.append([length * i / n, values[i]])
	out.append([length, values[0]])
	return out


func _anim_idle() -> Animation:
	var L: float = 2.4
	return _make(L, {
		"Chest": _cycle(L, [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0)]),
		"Head": _cycle(L, [Vector3(-2, 3, 0), Vector3(1, -3, 0)]),
		"UpperArm.L": _cycle(L, [Vector3(0, 0, -6), Vector3(2, 0, -8)]),
		"UpperArm.R": _cycle(L, [Vector3(0, 0, 6), Vector3(2, 0, 8)]),
		"LowerArm.L": [[0.0, Vector3(12, 0, 0)]],
		"LowerArm.R": [[0.0, Vector3(12, 0, 0)]],
	}, _cycle(L, [Vector3(0, 0, 0), Vector3(0, -0.012, 0)]))


## Chód / bieg: amp = wymach ud [°], k = mnożnik dla rąk, kolan i podskoku.
func _anim_walk(L: float, amp: float, k: float, carry_arms: bool) -> Animation:
	var a: float = amp
	var leg_l: Array = [Vector3(a, 0, 0), Vector3(0, 0, 0), Vector3(-a, 0, 0), Vector3(0, 0, 0)]
	var leg_r: Array = [leg_l[2], leg_l[3], leg_l[0], leg_l[1]]
	var knee_l: Array = [Vector3(-8, 0, 0), Vector3(-15 * k, 0, 0), Vector3(-25 * k, 0, 0), Vector3(-55 * k, 0, 0)]
	var knee_r: Array = [knee_l[2], knee_l[3], knee_l[0], knee_l[1]]
	var foot_l: Array = [Vector3(-10, 0, 0), Vector3(0, 0, 0), Vector3(15, 0, 0), Vector3(20, 0, 0)]
	var foot_r: Array = [foot_l[2], foot_l[3], foot_l[0], foot_l[1]]
	var lean: float = -6.0 * k
	var rots: Dictionary = {
		"UpperLeg.L": _cycle(L, leg_l), "UpperLeg.R": _cycle(L, leg_r),
		"LowerLeg.L": _cycle(L, knee_l), "LowerLeg.R": _cycle(L, knee_r),
		"Foot.L": _cycle(L, foot_l), "Foot.R": _cycle(L, foot_r),
		"Spine": _cycle(L, [Vector3(lean, 6, 0), Vector3(lean, 0, 0), Vector3(lean, -6, 0), Vector3(lean, 0, 0)]),
		"Head": [[0.0, Vector3(-lean * 0.6, 0, 0)]],
	}
	if carry_arms:
		_add_carry_arms(rots)
	else:
		var arm: float = a * 0.9
		rots["UpperArm.L"] = _cycle(L, [Vector3(-arm, 0, -8), Vector3(0, 0, -8), Vector3(arm, 0, -8), Vector3(0, 0, -8)])
		rots["UpperArm.R"] = _cycle(L, [Vector3(arm, 0, 8), Vector3(0, 0, 8), Vector3(-arm, 0, 8), Vector3(0, 0, 8)])
		rots["LowerArm.L"] = [[0.0, Vector3(25 * k, 0, 0)]]
		rots["LowerArm.R"] = [[0.0, Vector3(25 * k, 0, 0)]]
	var bob: float = 0.03 * k
	return _make(L, rots, _cycle(L, [Vector3(0, 0, 0), Vector3(0, bob, 0), Vector3(0, 0, 0), Vector3(0, bob, 0)]))


func _add_carry_arms(rots: Dictionary) -> void:
	rots["UpperArm.L"] = [[0.0, Vector3(72, 0, 10)]]
	rots["UpperArm.R"] = [[0.0, Vector3(72, 0, -10)]]
	rots["LowerArm.L"] = [[0.0, Vector3(25, 0, 0)]]
	rots["LowerArm.R"] = [[0.0, Vector3(25, 0, 0)]]
	rots["Chest"] = [[0.0, Vector3(6, 0, 0)]]  # odchylenie do tyłu pod ciężarem


func _anim_carry(walking: bool) -> Animation:
	if walking:
		return _anim_walk(0.9, 20.0, 0.8, true)
	var rots: Dictionary = {}
	_add_carry_arms(rots)
	rots["Head"] = _cycle(2.0, [Vector3(0, 0, 0), Vector3(2, 0, 0)])
	return _make(2.0, rots)


func _anim_crouch(walking: bool) -> Animation:
	var L: float = 1.0
	var base: Dictionary = {
		"Spine": [[0.0, Vector3(-22, 0, 0)]],
		"Head": [[0.0, Vector3(15, 0, 0)]],
		"UpperArm.L": [[0.0, Vector3(30, 0, -10)]],
		"UpperArm.R": [[0.0, Vector3(30, 0, 10)]],
		"LowerArm.L": [[0.0, Vector3(40, 0, 0)]],
		"LowerArm.R": [[0.0, Vector3(40, 0, 0)]],
	}
	var thigh: float = 72.0
	var knee: float = -112.0
	var foot: float = 40.0
	if walking:
		base["UpperLeg.L"] = _cycle(L, [Vector3(thigh + 15, 0, 0), Vector3(thigh, 0, 0), Vector3(thigh - 15, 0, 0), Vector3(thigh, 0, 0)])
		base["UpperLeg.R"] = _cycle(L, [Vector3(thigh - 15, 0, 0), Vector3(thigh, 0, 0), Vector3(thigh + 15, 0, 0), Vector3(thigh, 0, 0)])
	else:
		base["UpperLeg.L"] = [[0.0, Vector3(thigh, 0, 0)]]
		base["UpperLeg.R"] = [[0.0, Vector3(thigh, 0, 0)]]
	base["LowerLeg.L"] = [[0.0, Vector3(knee, 0, 0)]]
	base["LowerLeg.R"] = [[0.0, Vector3(knee, 0, 0)]]
	base["Foot.L"] = [[0.0, Vector3(foot, 0, 0)]]
	base["Foot.R"] = [[0.0, Vector3(foot, 0, 0)]]
	return _make(L, base, [[0.0, Vector3(0, -0.27, 0)]])


## Siedzenie: staw biodrowy na wysokości siedziska, 0,25 m nad punktem postaci (Van.seat_transform).
func _anim_sit() -> Animation:
	return _make(2.0, {
		"UpperLeg.L": [[0.0, Vector3(88, 0, -4)]],
		"UpperLeg.R": [[0.0, Vector3(88, 0, 4)]],
		"LowerLeg.L": [[0.0, Vector3(-78, 0, 0)]],
		"LowerLeg.R": [[0.0, Vector3(-78, 0, 0)]],
		"UpperArm.L": [[0.0, Vector3(40, 0, -6)]],
		"UpperArm.R": [[0.0, Vector3(40, 0, 6)]],
		"LowerArm.L": [[0.0, Vector3(45, 0, 0)]],
		"LowerArm.R": [[0.0, Vector3(45, 0, 0)]],
		"Head": _cycle(3.0, [Vector3(0, 4, 0), Vector3(0, -4, 0)]),
	}, [[0.0, Vector3(0, 0.29 - HIPS_REST.y, 0.05)]])


func _anim_jump() -> Animation:
	return _make(1.0, {
		"UpperArm.L": [[0.0, Vector3(20, 0, -55)]],
		"UpperArm.R": [[0.0, Vector3(20, 0, 55)]],
		"LowerArm.L": [[0.0, Vector3(30, 0, 0)]],
		"LowerArm.R": [[0.0, Vector3(30, 0, 0)]],
		"UpperLeg.L": [[0.0, Vector3(35, 0, 0)]],
		"UpperLeg.R": [[0.0, Vector3(5, 0, 0)]],
		"LowerLeg.L": [[0.0, Vector3(-60, 0, 0)]],
		"LowerLeg.R": [[0.0, Vector3(-30, 0, 0)]],
	})


## Emotki z własnym klipem (pozostałe układa na żywo WorkerEmotes).
func _emote_animations() -> Dictionary:
	return {
		"pocket": Pocketing.build_animation(self),  # lepkie ręce (nie ma jej w kole emotek)
	}


## Przewrócenie: rozrzucone ręce i nogi, wymachy (cała postać kładzie się w Player).
func _anim_fall() -> Animation:
	var L: float = 0.6
	return _make(L, {
		"UpperArm.L": _cycle(L, [Vector3(30, 0, -80), Vector3(-20, 0, -100)]),
		"UpperArm.R": _cycle(L, [Vector3(-20, 0, 100), Vector3(30, 0, 80)]),
		"LowerArm.L": [[0.0, Vector3(30, 0, 0)]],
		"LowerArm.R": [[0.0, Vector3(30, 0, 0)]],
		"UpperLeg.L": _cycle(L, [Vector3(30, 0, -15), Vector3(10, 0, -25)]),
		"UpperLeg.R": _cycle(L, [Vector3(10, 0, 25), Vector3(30, 0, 15)]),
		"LowerLeg.L": [[0.0, Vector3(-40, 0, 0)]],
		"LowerLeg.R": [[0.0, Vector3(-40, 0, 0)]],
		"Head": _cycle(L, [Vector3(-10, 15, 0), Vector3(-10, -15, 0)]),
	})


# --- Model z pliku (Mixamo) ---------------------------------------------------------------

func _setup_imported(path: String) -> void:
	_imported = (load(path) as PackedScene).instantiate() as Node3D
	_imported.name = "Imported"
	_imported.rotation.y = PI  # model z Meshy patrzy w +Z, gracz w -Z
	_imported.scale = Vector3.ONE * IMPORTED_SCALE
	add_child(_imported)
	skeleton = _imported.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_head_bone = MIXAMO_BONES["Head"]
	motion = WorkerMotion.new()
	motion.setup(self)
	_outfit = WorkerOutfit.new()
	_outfit.setup(_imported)
	anim = _imported.find_child("AnimationPlayer", true, false) as AnimationPlayer
	anim.mixer_applied.connect(_apply_look)
	for clip: String in IMPORTED_CLIPS.values():
		if anim.has_animation(clip):
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# Pozostałe stany: animacje proceduralne przeniesione na kości Mixamo.
	var sk_path: String = str(anim.get_node(anim.root_node).get_path_to(skeleton))
	var lib := AnimationLibrary.new()
	var procedural: Dictionary = {
		"idle": _anim_idle(), "carry": _anim_carry(false), "carry_walk": _anim_carry(true),
		"crouch": _anim_crouch(false), "crouch_walk": _anim_crouch(true), "sit": _anim_sit(),
		"jump": _anim_jump(), "fall": _anim_fall(),
	}
	var emotes: Dictionary = _emote_animations()
	for emote_name: String in emotes:
		procedural["emote_" + emote_name] = emotes[emote_name]
	for state: String in procedural:
		lib.add_animation(state, _retarget(procedural[state], sk_path, state == "sit"))
		_clips[state] = "procedural/" + state
	anim.add_animation_library("procedural", lib)
	for state: String in IMPORTED_CLIPS:
		_clips[state] = IMPORTED_CLIPS[state]


func _update_imported(state: String, speed: float) -> void:
	if state == "run" and speed > (RUN_THRESHOLD + 7.0) * 0.5:
		state = "sprint"
	elif state == "walk" and speed > 2.2:
		state = "run"  # krótkie nóżki: zwykły chód gracza to już trucht
	play_state(state)
	if IMPORTED_SPEED.has(state):
		# mniejsza postać = krótszy krok, więc ta sama prędkość wymaga szybszej animacji
		anim.speed_scale = clampf(speed / (IMPORTED_SPEED[state] * IMPORTED_SCALE), 0.6, 2.4)
	elif state == "crouch_walk" or state == "carry_walk":
		anim.speed_scale = clampf(speed / (WALK_ANIM_SPEED * (0.5 if state == "crouch_walk" else 1.0)), 0.5, 1.8)
	else:
		anim.speed_scale = 1.0


## Zaciśnięcie palców (tylko model Mixamo - proceduralne postacie nie mają palców).
## grip = {"R": [[czas, 0..1], ...], "L": [...]} w metadanych animacji ("grip").
## Każdy staw palca obraca się wokół linii kostek (palec wskazujący -> mały).
const GRIP_FINGERS: Array[String] = ["Index", "Middle", "Ring", "Pinky"]
const GRIP_ANGLES: Array[float] = [62.0, 85.0, 55.0]   ## stawy 1, 2, 3 przy pełnym zaciśnięciu
const GRIP_THUMB: Array[float] = [10.0, 30.0, 25.0]


func _retarget_grip(grip: Dictionary, out: Animation, sk_path: String, mapped: Dictionary) -> void:
	for side: String in grip:
		var prefix: String = "mixamorig_%sHand" % ("Right" if side == "R" else "Left")
		var i1: int = skeleton.find_bone(prefix + "Index1")
		var p1: int = skeleton.find_bone(prefix + "Pinky1")
		if i1 < 0 or p1 < 0:
			continue
		var axis: Vector3 = (skeleton.get_bone_global_rest(i1).origin - skeleton.get_bone_global_rest(p1).origin).normalized()
		if side == "L":
			axis = -axis  # lustro: palce zginają się w stronę dłoni po obu stronach
		var keys: Array = grip[side]
		var joints: Array = []
		for finger: String in GRIP_FINGERS:
			for j in 3:
				joints.append([prefix + finger + str(j + 1), GRIP_ANGLES[j]])
		for j in 3:
			joints.append([prefix + "Thumb" + str(j + 1), GRIP_THUMB[j]])
		for joint: Array in joints:
			var idx: int = skeleton.find_bone(joint[0])
			if idx < 0:
				continue
			mapped[joint[0]] = true
			var rest_local: Quaternion = skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
			var bg: Quaternion = skeleton.get_bone_global_rest(idx).basis.get_rotation_quaternion()
			var nt: int = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(nt, NodePath(sk_path + ":" + joint[0]))
			for k: Array in keys:
				var curl := Quaternion(axis, deg_to_rad(float(joint[1]) * float(k[1])))
				out.rotation_track_insert_key(nt, k[0], (rest_local * (bg.inverse() * curl * bg)).normalized())


## Przenosi animację szkieletu proceduralnego na szkielet Mixamo. Obrót kości w animacji
## proceduralnej to obrót w osiach postaci (kości mają zerową rotację spoczynkową), więc
## dla kości Mixamo: lokalny = (globalny_spoczynek_rodzica)^-1 * obrót * globalny_spoczynek.
## Model Mixamo jest obrócony o 180° (patrzy w +Z), stąd sprzężenie obrotów przez C.
func _retarget(src: Animation, sk_path: String, absolute_hips: bool) -> Animation:
	var out := Animation.new()
	out.length = src.length
	out.loop_mode = src.loop_mode
	var c := Quaternion(Vector3.UP, PI)
	var mapped: Dictionary = {}
	for t in src.get_track_count():
		var bone: String = str(src.track_get_path(t).get_concatenated_subnames())
		if not MIXAMO_BONES.has(bone):
			continue
		var target: String = MIXAMO_BONES[bone]
		var idx: int = skeleton.find_bone(target)
		if idx < 0:
			continue
		mapped[target] = true
		var nt: int = out.add_track(src.track_get_type(t))
		out.track_set_path(nt, NodePath(sk_path + ":" + target))
		out.track_set_interpolation_type(nt, src.track_get_interpolation_type(t))
		var parent: int = skeleton.get_bone_parent(idx)
		var pg: Quaternion = Quaternion.IDENTITY if parent < 0 else skeleton.get_bone_global_rest(parent).basis.get_rotation_quaternion()
		var bg: Quaternion = skeleton.get_bone_global_rest(idx).basis.get_rotation_quaternion()
		var arm_in := Quaternion.IDENTITY
		if bone == "UpperArm.L":
			arm_in = Quaternion(Vector3.BACK, deg_to_rad(MIXAMO_ARM_IN))
		elif bone == "UpperArm.R":
			arm_in = Quaternion(Vector3.BACK, deg_to_rad(-MIXAMO_ARM_IN))
		for k in src.track_get_key_count(t):
			var time: float = src.track_get_key_time(t, k)
			if src.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				var d: Quaternion = c * ((src.track_get_key_value(t, k) as Quaternion) * arm_in) * c.inverse()
				out.rotation_track_insert_key(nt, time, (pg.inverse() * d * bg).normalized())
			elif src.track_get_type(t) == Animation.TYPE_POSITION_3D:
				var offset: Vector3 = (src.track_get_key_value(t, k) as Vector3) - HIPS_REST
				offset = Vector3(-offset.x, offset.y, -offset.z) * MIXAMO_LEG_SCALE
				var rest: Vector3 = skeleton.get_bone_rest(idx).origin
				if absolute_hips:  # siedzenie: biodro na wysokości siedziska, niezależnie od nóg
					offset.y = (src.track_get_key_value(t, k) as Vector3).y / IMPORTED_SCALE - rest.y
				out.position_track_insert_key(nt, time, rest + offset)
	if src.has_meta("grip"):
		_retarget_grip(src.get_meta("grip"), out, sk_path, mapped)
	# Kości bez odpowiednika (palce, Spine1...) stoją w spoczynku - żeby nie zostawały w pozie
	# z poprzedniej animacji (chód z Meshy porusza wszystkimi kośćmi).
	for i in skeleton.get_bone_count():
		var bone_nm: String = skeleton.get_bone_name(i)
		if mapped.has(bone_nm):
			continue
		var nt: int = out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(nt, NodePath(sk_path + ":" + bone_nm))
		out.rotation_track_insert_key(nt, 0.0, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	return out


# --- Strój i kask ----------------------------------------------------------------------------------------

## Środek głowy w układzie modelu [m].
const HEAD_CENTER: Vector3 = Vector3(0, 1.50, 0.0)

var _outfit: WorkerOutfit
var _face: Node3D
var _mask: Node3D


## Kolory i wzory (słownik jak w WorkerOutfit.DEFAULT, np. z WorkerLook.outfit).
func set_outfit(outfit: Dictionary) -> void:
	if _outfit != null:
		_outfit.apply(outfit)


## Zdejmuje albo zakłada własny kask robotnika (pistolet na piłeczki, kask z kamerką). Pod kaskiem model nie ma
## oczu, więc na czas bez niego dostaje je razem z trzema włosami na łysinie.
func set_gloves(on: bool) -> void:
	if _outfit != null:
		_outfit.show_gloves(on)


## Kominiarka: kask schowany, oczy zakrywa dzianina (assets/models/sprzet/kominiarka_na_glowe.glb).
func set_masked(mask: Node3D) -> void:
	if _outfit == null or _mask == mask:
		return
	set_helmet(true)
	_mask = mask
	_outfit.show_hat(false)


## Powieki i brwi w kolorach gracza.
func _tint(model: Node3D) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat != null and mat.resource_name in ["skora_gracza", "brwi_gracza"]:
				var own := mat.duplicate() as StandardMaterial3D
				own.albedo_color = _outfit.skin_color() if mat.resource_name == "skora_gracza" else _outfit.hair_color()
				mi.set_surface_override_material(s, own)


func set_helmet(on: bool) -> void:
	if _outfit != null and _mask != null:
		_mask = null
		_outfit.set_masked(false)
		_outfit.show_hat(true)
	if _outfit == null or on == (_face == null):
		return
	_outfit.show_hat(on)
	if on:
		_face.queue_free()
		_face = null
		return
	_face = Node3D.new()
	_face.top_level = true
	add_child(_face)
	for i in 3:
		_ball(Vector3((i - 1) * 0.02, 0.112, 0.0), Vector3(0.008, 0.075, 0.008), _outfit.hair_color()).rotation.z = (i - 1) * -0.45
	var eyes: Node3D = (load("res://assets/models/sprzet/oczy_robotnika.glb") as PackedScene).instantiate()
	eyes.scale = Vector3.ONE / IMPORTED_SCALE      # model jest w metrach gry
	_face.add_child(eyes)
	_tint(eyes)
	for mi: MeshInstance3D in _face.find_children("*", "MeshInstance3D", true, false):
		mi.layers = _outfit.layers()
	_place_face()


func _ball(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.75
	mesh.material = mat
	mi.mesh = mesh
	mi.position = at
	mi.scale = size
	_face.add_child(mi)
	return mi


func _place_face() -> void:
	if _mask != null:
		_outfit.set_masked(true, head_frame().orthonormalized())
	if _face != null:
		_face.global_transform = head_frame()


func _process(delta: float) -> void:
	if motion != null:
		motion.advance(delta)
	_place_face()


## Układ głowy: środek łysiny, przód +Z (jak model przed obrotem).
func head_frame() -> Transform3D:
	var bone: int = skeleton.find_bone(_head_bone)
	var turn: Transform3D = skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
	return skeleton.global_transform * turn * Transform3D(Basis(), HEAD_CENTER)


## Układ klatki piersiowej: środek w kości, osie jak w pozie spoczynkowej (przód +Z) - worek na plecach, lina.
func chest_frame() -> Transform3D:
	var bone: int = skeleton.find_bone(bone_name("Chest"))
	var rest: Transform3D = skeleton.get_bone_global_rest(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone) * rest.affine_inverse() * Transform3D(Basis(), rest.origin)


## Kask robotnika jako osobny przedmiot (do zrzucenia z głowy), w kolorze gracza.
func helmet_copy() -> Node3D:
	return _outfit.hat_copy(IMPORTED_SCALE) if _outfit != null else null
