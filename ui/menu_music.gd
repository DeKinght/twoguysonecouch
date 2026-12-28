class_name MenuMusic
extends AudioStreamPlayer
## Muzyka w tle menu głównego: spokojne kawałki z radia busa, jeden po drugim. Suwak: Ustawienia -> Dźwięk -> Muzyka.
## Gra w korzeniu drzewa, więc przy wejściu do gry powoli cichnie, zamiast urwać się razem ze sceną.

const DIR: String = "res://assets/audio/radio/"
const SONGS: Array[String] = ["hold_1", "hold_5", "hold_3"]
const LOUD: float = 0.22             ## głośność w menu (1.0 = pełna)
const SOFT: float = 0.09             ## w lobby, gdzie ekipa rozmawia
const FADE: float = 1.5              ## [s] od ciszy do pełnej głośności

static var _now: MenuMusic
static var _song: int = 0            ## następne wejście do menu gra dalej, a nie od pierwszego kawałka

var _target: float = LOUD


static func enter() -> void:
	if not is_instance_valid(_now) or _now.is_queued_for_deletion():
		_now = MenuMusic.new()
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_now)
	_now._target = LOUD


static func soften(on: bool) -> void:
	if is_instance_valid(_now):
		_now._target = SOFT if on else LOUD


static func leave() -> void:
	if is_instance_valid(_now):
		_now._target = 0.0


func _init() -> void:
	bus = &"Music"
	volume_linear = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	finished.connect(_next)
	_next()


func _next() -> void:
	stream = load(DIR + SONGS[_song] + ".ogg")
	_song = (_song + 1) % SONGS.size()
	play()


func _process(delta: float) -> void:
	volume_linear = move_toward(volume_linear, _target, minf(delta, 0.05) * LOUD / FADE)   # przycięcie przy wczytywaniu nie ucina muzyki
	if _target == 0.0 and volume_linear == 0.0:
		queue_free()
