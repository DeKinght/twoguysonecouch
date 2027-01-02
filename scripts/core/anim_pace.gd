class_name AnimPace
extends Node
## Oszczędza procesor na ludziach: animację szkieletu liczymy co klatkę tylko z bliska. Daleko - rzadziej (i tak zajmuje parę
## pikseli), poza kadrem - kilka razy na sekundę (żeby cień i pierwsza chwila po obrocie głowy się zgadzały), a schowanego
## (inne piętro, zamknięty dom) wcale. Czas animacji się nie rozjeżdża: pominięte klatki nadrabia jednym krokiem.

const NEAR: float = 9.0              ## do tej odległości każda klatka [m]
const MID: float = 22.0
const MID_STEP: float = 1.0 / 32.0   ## co druga klatka przy 60 FPS [s]
const FAR_STEP: float = 1.0 / 16.0
const AWAY_STEP: float = 1.0 / 8.0   ## poza kadrem
const BESIDE: float = 3.0            ## tuż obok gracza zawsze płynnie: kamera zaraz się odwróci
const LOOK: float = 0.1              ## co tyle sprawdza, gdzie jest kamera [s]
const HIDDEN: float = INF

static var full: bool = false        ## testy bez kamery przy postaci: wszystko co klatkę

var body: Node3D
var anim: AnimationPlayer
var props: bool = false              ## niesie laskę, teczkę albo telefon: układa je animacja, więc rzadsza zostawiałaby je o krok w tyle
var step: float = 0.0                ## 0 = każda klatka, HIDDEN = wcale
var dt: float = 0.0                  ## ile czasu przesuwa ostatni krok (dla rąk i rekwizytów liczonych po animacji) [s]
var _gap: float = 0.0
var _look: float = 0.0


## `body` ma początek w stopach. Od teraz animację popycha ten węzeł.
static func attach(p_body: Node3D, p_anim: AnimationPlayer) -> AnimPace:
	var p := AnimPace.new()
	p.name = "AnimPace"
	p.body = p_body
	p.anim = p_anim
	p._look = randf() * LOOK
	p_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	p_anim.add_child(p)
	return p


## Czy ktoś może to zobaczyć (mimika, drobne ruchy).
func seen() -> bool:
	return step < AWAY_STEP


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		step = pace_of(body)
		if props and seen():
			step = 0.0
	if step == HIDDEN or not anim.active:
		return
	_gap += delta
	if _gap >= step:
		dt = _gap
		_gap = 0.0
		anim.advance(dt)


static func pace_of(who: Node3D) -> float:
	if full:
		return 0.0
	if not who.is_visible_in_tree():
		return HIDDEN
	var best: float = INF
	for cam: Camera3D in Couch.eyes():           # na podzielonym ekranie patrzą dwie osoby
		best = minf(best, _pace_for(cam, who.global_position))
	return 0.0 if best == INF else best


static func _pace_for(cam: Camera3D, at: Vector3) -> float:
	var far: float = cam.global_position.distance_to(at)
	if far < BESIDE:
		return 0.0
	if not (cam.is_position_in_frustum(at + Vector3.UP * 0.9) or cam.is_position_in_frustum(at + Vector3.UP * 1.7) or cam.is_position_in_frustum(at)
			or _edge(cam, at, far)):
		return AWAY_STEP
	return 0.0 if far < NEAR else (MID_STEP if far < MID else FAR_STEP)


## Zaraz za brzegiem kadru: bok postaci już widać, a do następnego sprawdzenia kamera zdąży się trochę obrócić.
static func _edge(cam: Camera3D, at: Vector3, far: float) -> bool:
	var side: Vector3 = cam.global_basis.x * (0.8 + far * 0.25)
	return cam.is_position_in_frustum(at + Vector3.UP * 0.9 + side) or cam.is_position_in_frustum(at + Vector3.UP * 0.9 - side)
