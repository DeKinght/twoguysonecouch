class_name CasinoDealer
extends Node3D
## Ktoś z obsługi kasyna: ten sam model co robotnicy, w stroju krupiera. Ręce prowadzi gra (pose(m, t): klocki WorkerMotion, jak w MiniGame.pose),
## więc naprawdę sięga po karty i kubki. Przód = -Z, stopy w (0, 0, 0).

const FAR: float = 24.0
const CROUPIER: Dictionary = {"skin": "f0a878", "hair": "17120f", "hat": "18181c", "shirt": WorkerOutfit.Pattern.PLAIN, "shirt_a": "7d2230", "shirt_b": "f6f3ec",
		"pants": WorkerOutfit.Pattern.PLAIN, "pants_a": "18181c", "pants_b": "18181c", "boots": "18181c"}
const HUSTLER: Dictionary = {"skin": "d98e5f", "hair": "3e221e", "hat": "7d2230", "shirt": WorkerOutfit.Pattern.LEOPARD, "shirt_a": "c2a56b", "shirt_b": "3a3c44",
		"pants": WorkerOutfit.Pattern.PLAIN, "pants_a": "3a3c44", "pants_b": "18181c", "boots": "f6f3ec"}

var model: CharacterModel
var pose: Callable
var pace: AnimPace


static func make(parent: Node3D, at: Transform3D, look: Dictionary, p_pose: Callable) -> CasinoDealer:
	var d := CasinoDealer.new()
	d.pose = p_pose
	d.transform = at
	parent.add_child(d)
	d._dress(look)
	return d


func _dress(look: Dictionary) -> void:
	model = CharacterModel.new()
	add_child(model)
	model.setup(CharacterModel.MAIN_VARIANT)
	model.ragdoll.process_mode = Node.PROCESS_MODE_DISABLED
	model.set_outfit(WorkerLook.outfit(look))
	model.motion.live_pose = pose
	model.update_state(0.0, 0.0, true, false, false, false)
	model.play_emote("gra")
	pace = AnimPace.attach(self, model.anim)
	LampGate.mark(self)      # rusza się stale: bez tego odświeżał cienie lamp kasyna co klatkę, nawet dla kogoś na ulicy


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	model.process_mode = Node.PROCESS_MODE_INHERIT if cam != null and is_visible_in_tree() and cam.global_position.distance_to(global_position) < FAR else Node.PROCESS_MODE_DISABLED
