extends Node3D
## Klatki czynności przy rzeczach w Siedzibie (WorkerEmotes + EmoteUse) obok prawdziwych mebli.
## xvfb-run godot --path . --windowed --resolution 480x480 res://tools/preview/use_sheet.tscn -- <katalog> [czynność ...]

const N: String = "res://nowe_assety/%s.glb"
const H: String = "res://assets/models/siedziba/%s.glb"
## czynność: [model, miejsce względem postaci (przód postaci = -Z), obrót, skala, chwile]
const SETS: Dictionary = {
	"mycie": [H % "umywalki", Vector3(0.47, 0, -0.86), 0.0, 1.0, [1.0, 2.0, 4.0, 4.9]],
	"suszenie": [H % "suszarka", Vector3(0, 1.08, -0.62), 0.0, 1.0, [0.8, 2.0, 4.3]],
	"kubek": [N % "water_cooler", Vector3(0, 0.57, -0.80), 0.0, 1.2, [0.8, 2.4, 3.6, 4.7]],
	"kawa": [N % "coffee_counter", Vector3(0.1, 0.63, -0.98), 0.0, 1.36, [0.6, 2.2, 3.3, 5.6]],
	"siad": [N % "sofa_brown", Vector3(0, 0.49, 0.62), PI, 2.1, [0.35, 1.0, 4.0]],
	"tron": [H % "sedes", Vector3(0, 0, 0.36), PI, 1.0, [0.4, 3.0, 8.4, 10.0]],
	"prysznic": ["", Vector3.ZERO, 0.0, 1.0, [1.2, 3.6, 6.4]],
	"lustro": ["", Vector3.ZERO, 0.0, 1.0, [1.3, 3.2, 5.0]],
}


func _ready() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("c9b48c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.95)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 60, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(12, 12)
	add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	for id: String in (a.slice(1) if a.size() > 1 else PackedStringArray(SETS.keys())):
		var set_: Array = SETS[id]
		var thing: Node3D = null
		if set_[0] != "":
			thing = (load(set_[0]) as PackedScene).instantiate()
			thing.position = set_[1]
			thing.rotation.y = PI if set_[2] == 0.0 else 0.0
			thing.rotation.y += PI
			thing.scale = Vector3.ONE * float(set_[3])
			add_child(thing)
		for t: float in set_[4]:
			var man := CharacterModel.new()
			man.scale = Vector3.ONE * Player.MODEL_SCALE
			add_child(man)
			man.setup(0)
			man.set_outfit(WorkerLook.outfit({}))
			man.ragdoll.process_mode = Node.PROCESS_MODE_DISABLED
			man.update_state(0.0, 0.0, true, false, false, false)
			man.play_emote(id)
			for i in 30:
				man.motion.advance(0.05)
			var fx := EmoteUse.new()
			fx.id = id
			fx.model = man
			add_child(fx)
			fx.begin()
			for i in 3:
				man.motion.seek_emote(t)
				await get_tree().process_frame
				fx.update(t, t)
			cam.position = Vector3(2.6, 1.35, -2.3) if id in ["siad", "tron", "prysznic", "lustro"] else Vector3(3.3, 1.35, 0.9)
			cam.look_at(Vector3(0, 0.72, 0))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%04d.png" % [a[0], id, int(t * 100)])
			fx.free()
			man.free()
		if thing != null:
			thing.free()
	get_tree().quit()
