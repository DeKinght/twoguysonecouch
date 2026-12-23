class_name EmoteFart
extends EmoteFx
## Emotka "Pierd": rozgląda się, podnosi nogę, skupia się, zielona chmura, a potem odgania smród, jakby to nie on.

const T_BLAST: float = 1.75
const LASTS: float = 0.8
const FROM := Vector3(0.05, 0.42, 0.24)


func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["fart"]


func update(prev: float, t: float) -> void:
	if crossed(prev, t, T_BLAST):
		play("fart")
	for i in 4:
		if crossed(prev, t, T_BLAST + 0.02 + i * LASTS / 4.0):
			smoke_burst(model.global_transform * FROM, -forward() + Vector3.UP * 0.25, 1.7 - 0.25 * i, 12, 0.13, 2.2, 20.0,
					Color(0.62, 0.78, 0.32, 0.85))
	if crossed(prev, t, 3.1):
		smoke_burst(model.global_transform * (FROM + Vector3(0, 0.15, 0.15)), Vector3.UP, 0.25, 9, 0.17, 2.4, 50.0, Color(0.62, 0.78, 0.32, 0.5))
