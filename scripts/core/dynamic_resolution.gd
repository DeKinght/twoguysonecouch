class_name DynamicResolution
extends Node
## Stałe 60 FPS także na słabszej / przyciętej karcie (np. laptop na baterii albo nagrzany):
## mierzy czas pracy GPU nad obrazem 3D i, gdy przekracza budżet, renderuje 3D w trochę
## niższej rozdzielczości z wyostrzaniem AMD FSR. Gdy jest zapas, wraca do pełnej.
## HUD, menu i napisy zawsze są w pełnej rozdzielczości (skaluje się tylko 3D).
## Dodawany do każdego poziomu przez RenderTuning.apply_mood.

## Budżet GPU na klatkę [ms]: 60 FPS to 16,7 ms, reszta zostaje na skrypty, fizykę i sieć.
const GPU_BUDGET_MS: float = 12.0
## Poniżej tego czasu GPU podnosimy rozdzielczość z powrotem.
const GPU_RELAX_MS: float = 8.5
const MIN_SCALE: float = 0.6
const STEP_DOWN: float = 0.08
const STEP_UP: float = 0.04
const CHECK_EVERY: float = 0.5   ## [s] ocena średniej z ostatnich klatek
const FSR_SHARPNESS: float = 0.25  ## 0 = najostrzej

var scale: float = 1.0
var _sum: float = 0.0
var _frames: int = 0
var _timer: float = 0.0
var _viewport: Viewport


var _budget: float = GPU_BUDGET_MS
var _relax: float = GPU_RELAX_MS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Test na słabszą kartę: --gpu-budget=6 (budżet i próg powrotu skalowane razem).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gpu-budget="):
			_budget = float(a.trim_prefix("--gpu-budget="))
			_relax = _budget * GPU_RELAX_MS / GPU_BUDGET_MS
	_viewport = get_viewport()
	RenderingServer.viewport_set_measure_render_time(_viewport.get_viewport_rid(), true)
	_apply()


func _exit_tree() -> void:
	# Następny poziom/menu zaczyna od pełnej rozdzielczości.
	if _viewport != null:
		_viewport.scaling_3d_scale = 1.0
		_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR


func _process(delta: float) -> void:
	_sum += RenderingServer.viewport_get_measured_render_time_gpu(_viewport.get_viewport_rid())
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
	var old := scale
	if gpu_ms > _budget:
		# Czas GPU rośnie mniej więcej z liczbą pikseli (skala^2) - celujemy prosto w budżet.
		var target: float = scale * sqrt(_budget * 0.9 / gpu_ms)
		scale = maxf(MIN_SCALE, minf(scale - STEP_DOWN, target))
	elif gpu_ms < _relax and scale < 1.0:
		scale = minf(1.0, scale + STEP_UP)
	if not is_equal_approx(old, scale):
		_apply()


func _apply() -> void:
	_viewport.scaling_3d_scale = scale
	_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	_viewport.fsr_sharpness = FSR_SHARPNESS
