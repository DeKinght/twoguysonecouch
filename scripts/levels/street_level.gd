extends "res://scripts/levels/level.gd"
## Mapa "Osiedle": trzy domy do opróżnienia i dostawczak na ulicy.
## Zlecenie (czas, licznik w pace, podsumowanie) prowadzi JobManager;
## strefą załadunku jest paka auta ($Van.cargo_zone).

@export var job_time_limit: float = 900.0
@export var job_base_pay: int = 6000


func _ready() -> void:
	var job := JobManager.new()
	job.name = "Job"  # ta sama nazwa na każdym peerze (ścieżka RPC)
	job.zone = ($Van as Van).cargo_zone
	job.zone.collision_mask = 4  # przedmioty
	job.time_limit = job_time_limit
	job.base_pay = job_base_pay
	add_child(job)
	super()
