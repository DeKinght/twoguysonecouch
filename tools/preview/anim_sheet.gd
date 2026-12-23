extends "res://tools/preview/anim_check.gd"
## Klatki gestów i ruchu w różne strony. godot --path . --resolution 1360x620 res://tools/preview/anim_sheet.tscn -- <katalog> [nazwa ...]
## Nazwa: gest (WorkerMotion.ACTS), odruch (FIDGETS), emotka "emote_<id>" albo: bok, tyl, skos, spad, zamach, sprzet, karton.

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var names: Array = args if not args.is_empty() else ["bok", "tyl", "skos", "spad", "zamach", "sprzet", "karton"] + WorkerMotion.ACTS.keys() + WorkerMotion.FIDGETS.keys()
	for n: String in names:
		STATE_NOW = n
		await _draw_state("idle", out, n)
	get_tree().quit()


var STATE_NOW: String = ""


func _prepare(m: CharacterModel, i: int) -> void:
	var n: String = STATE_NOW
	var mo: WorkerMotion = m.motion
	m.guided = true
	mo._fidget_wait = 99.0
	var moves: Dictionary = {"bok": Vector3(3.5, 0, 0), "tyl": Vector3(0, 0, 3.0), "skos": Vector3(-2.9, 0, -2.9), "spad": Vector3(0, -8, -1)}
	mo.velocity = moves.get(n, Vector3.ZERO)
	var still: Array = STATES["idle"]
	if n == "karton":
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		box.mesh.size = Vector3(0.45, 0.4, 0.4)
		m.add_child(box)
		box.position = Vector3(0, 0.55 + 0.08 * i, -0.62)
		mo.item = box
		mo.item_size = box.mesh.size
		mo.load_kg = 6.0 * i
	mo.windup = 1.0 if n == "zamach" else 0.0
	mo.gear_in_hand = n == "sprzet"
	for k in 100:
		m.update_state(mo.velocity.length() if n != "spad" else 0.0, 0.0, n != "spad", false, n in ["karton", "zamach"], false)
		_step(m, 1.0 / 60.0)
	if moves.has(n):
		for k in 400:
			if absf(mo._phase - float(i) / SHOTS) < 0.02:
				break
			_step(m, 1.0 / 240.0)
	var length: float = 0.0
	if WorkerMotion.ACTS.has(n):
		length = WorkerMotion.ACTS[n]
		mo.act(n)
	elif WorkerMotion.FIDGETS.has(n):
		length = WorkerMotion.FIDGETS[n]
		mo.fidget(n)
	for k in int(length * 0.96 * i / (SHOTS - 1) * 120.0):
		_step(m, 1.0 / 120.0)
