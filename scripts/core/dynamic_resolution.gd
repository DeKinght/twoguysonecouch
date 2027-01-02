class_name DynamicResolution
extends Node
## Stałe 60 FPS także na słabszej / przyciętej karcie (np. laptop na baterii albo nagrzany):
## mierzy czas pracy GPU nad obrazem 3D i, gdy przekracza budżet, renderuje 3D w trochę
## niższej rozdzielczości z wyostrzaniem AMD FSR. Gdy jest zapas, wraca do pełnej.
## HUD, menu i napisy zawsze są w pełnej rozdzielczości (skaluje się tylko 3D).
## Dodawany do każdego poziomu przez RenderTuning.apply_mood.

## Budżet GPU na klatkę [ms]: 60 FPS to 16,7 ms, reszta zostaje na przygotowanie klatki, fizykę i sieć.
const GPU_BUDGET_MS: float = 12.8
## Stopnie rozdzielczości. Każda zmiana każe karcie założyć bufory od nowa (krótkie szarpnięcie), dlatego jest ich mało,
## w dół schodzimy od razu do właściwego, a w górę dopiero, gdy zapas trwa CALM sekund i wiadomo, że następny się zmieści.
const STEPS: Array[float] = [1.0, 0.9, 0.8, 0.7, 0.6]
const CHECK_EVERY: float = 0.4   ## [s] ocena średniej z ostatnich klatek
const CALM: float = 6.0
const FSR_SHARPNESS: float = 1.2  ## 0 = najostrzej, 2 = wcale. Ostrzej anteny, barierki i szprosy mrugają przy każdym ruchu (0.25: dwa razy więcej niż w pełnej rozdzielczości)
## Jakość "Automatyczna": tyle sekund z obrazem poniżej 80% i karta dalej nie wyrabia = niższy poziom efektów.
const DROP_QUALITY_AFTER: float = 4.0
## Najniższy stopień, a karta dalej liczy klatkę dłużej niż RENEW_MS: pewnie bufory obrazu leżą w zwykłym RAM-ie (pełna pamięć karty).
const RENEW_MS: float = 20.0
const RENEW_AFTER: float = 3.0

var scale: float = 1.0
static var _step: int = 0   ## zostaje między mapami - nowa mapa nie zaczyna od przeciążenia karty
var _calm: float = 0.0
var _hard: float = 0.0
var _sum: float = 0.0
var _frames: int = 0
var _timer: float = 0.0
var _viewport: Viewport
var _loading: bool = true
var _stuck: float = 0.0
var _renewed: bool = false
var _renewing: bool = false


var _budget: float = GPU_BUDGET_MS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Test na słabszą kartę: --gpu-budget=6 .
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gpu-budget="):
			_budget = float(a.trim_prefix("--gpu-budget="))
	_viewport = get_viewport()
	scale = STEPS[_step]
	RenderingServer.viewport_set_measure_render_time(_viewport.get_viewport_rid(), true)
	if Couch.split():
		RenderingServer.viewport_set_measure_render_time(Couch.view.get_viewport_rid(), true)
	_apply()


func _exit_tree() -> void:
	# Następny poziom/menu zaczyna od pełnej rozdzielczości.
	if _viewport != null:
		_viewport.scaling_3d_scale = 1.0
		_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR


func _process(delta: float) -> void:
	if LoadingScreen.busy():
		_loading = true
		_renewed = false
		return
	if _loading:
		_loading = false
		renew()
	if _renewing:
		return
	for v: Viewport in Couch.views():        # na podzielonym ekranie karta rysuje dwa obrazy, a skalę drugiego kopiuje Couch
		_sum += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
	_frames += 1
	_timer += delta
	if _timer < CHECK_EVERY:
		return
	var gpu_ms: float = _sum / maxi(_frames, 1)
	_sum = 0.0
	_frames = 0
	_timer = 0.0
	if gpu_ms <= 0.0:
		return  # pomiar niedostępny (np. sterownik bez znaczników czasu)
	var old: int = _step
	if gpu_ms > _budget:
		_calm = 0.0
		# Czas karty rośnie mniej więcej z liczbą pikseli (skala^2): pierwszy stopień, który się zmieści.
		var target: float = scale * sqrt(_budget * 0.92 / gpu_ms)
		while _step < STEPS.size() - 1 and STEPS[_step] > target:
			_step += 1
	elif _step > 0:
		var up: float = STEPS[_step - 1] / scale
		_calm = _calm + CHECK_EVERY if gpu_ms * up * up < _budget * 0.85 else 0.0
		if _calm >= CALM:
			_step -= 1
			_calm = 0.0
	_hard = _hard + CHECK_EVERY if _step >= 2 and gpu_ms > _budget * 0.8 else 0.0
	if _hard >= DROP_QUALITY_AFTER and Settings.lower_auto_quality():
		_hard = 0.0
	if old != _step:
		scale = STEPS[_step]
		_apply()
	_stuck = _stuck + CHECK_EVERY if _step == STEPS.size() - 1 and gpu_ms > RENEW_MS else 0.0
	if _stuck >= RENEW_AFTER and not _renewed:
		_renewed = true
		renew()


## Karta oddaje wszystkie bufory obrazu i zakłada je od nowa. Podczas wczytywania pamięć karty bywa pełna po brzegi i wtedy Windows
## kładzie je w zwykłym RAM-ie, skąd same nie wracają: pełny ekran chodził w 30 FPS, dopóki ktoś nie przełączył okna (F11).
func renew() -> void:
	if _renewing:
		return
	_renewing = true
	_viewport.scaling_3d_scale = 0.25          # najpierw małe, żeby stare zdążyły zniknąć
	for i in 4:
		await get_tree().process_frame
	_renewing = false
	_sum = 0.0
	_frames = 0
	_timer = 0.0
	_apply()


func _apply() -> void:
	_viewport.scaling_3d_scale = scale
	_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	_viewport.fsr_sharpness = FSR_SHARPNESS
