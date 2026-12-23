class_name EmoteWave
extends EmoteFx
## Emotka "Cześć": gwizdnięcie i machanie ręką nad głową.

func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["wave"]


func update(prev: float, t: float) -> void:
	if crossed(prev, t, 0.3):
		play("whistle_hey")
