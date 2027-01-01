class_name WorkerEmotes
extends RefCounted
## Pozy emotek robotnika: funkcje czasu, które WorkerMotion nakłada na zwykłe stanie (stopy zostają na ziemi, brzuch oddycha).
## Rekwizyty i dźwięki ma EmoteFx danej emotki - czasy zdarzeń bierzemy stamtąd, żeby się nie rozjechały.
##
## Miejsca na ciele (układ postaci, [m]): usta, nos, kieszeń na piersi, kieszeń na biodrze.
const MOUTH := Vector3(0.01, 0.955, -0.235)
const NOSE := Vector3(0.0, 1.05, -0.24)
const BIB := Vector3(0.05, 0.64, -0.28)
const POCKET := Vector3(0.27, 0.42, -0.06)
const R: int = 1
const L: int = 0

## Długości [s].
const LENGTHS: Dictionary = {"smoke": 9.7, "beer": 9.8, "pee": 7.0, "nap": 11.0, "boss": 6.4, "fart": 4.8, "cash": 6.6, "nose": 5.8,
		"dance": 9.0, "wave": 2.8, "mycie": 5.6, "suszenie": 5.0, "kubek": 5.4, "kawa": 7.4, "siad": 900.0, "tron": 14.0, "prysznic": 9.0, "lustro": 6.0, "logo_l": 600.0, "logo_p": 600.0,
		"gra": 1.0e9}

## Emotki ze sprężystym tułowiem (WorkerMotion._follow); liczba mnoży tłumienie: 1 = żywo, więcej = spokojniej.
const SOFT: Dictionary = {"smoke": 1.25, "beer": 1.1, "pee": 1.1, "nap": 1.7, "boss": 1.0, "fart": 1.0, "cash": 1.1, "nose": 1.0, "dance": 1.0, "wave": 0.95}


static func has(id: String) -> bool:
	return LENGTHS.has(id)


static func pose(m: WorkerMotion, id: String, t: float) -> void:
	match id:
		"smoke": _smoke(m, t)
		"beer": _beer(m, t)
		"pee": _pee(m, t)
		"nap": _nap(m, t)
		"boss": _boss(m, t)
		"fart": _fart(m, t)
		"cash": _cash(m, t)
		"nose": _nose(m, t)
		"dance": _dance(m, t)
		"wave": _wave(m, t)
		"mycie": _wash(m, t)
		"suszenie": _dry(m, t)
		"kubek": _cup(m, t, false)
		"kawa": _cup(m, t, true)
		"siad": _sit(m, t)
		"tron": _throne(m, t)
		"prysznic": _shower(m, t)
		"lustro": _mirror(m, t)
		"gra": if m.live_pose.is_valid(): m.live_pose.call(m, t)
		"logo_l": _logo(m, 1.0)
		"logo_p": _logo(m, -1.0)


# --- Rzeczy w Siedzibie (HqGadget). Postać stoi przodem do rzeczy, a przy siadaniu tyłem. ---------------------------

## Szoruje łapy nad umywalką, strząsa wodę i sprawdza pod światło, czy czyste.
static func _wash(m: WorkerMotion, t: float) -> void:
	var scrub: float = on(t, 0.2, 3.7, 0.4)
	var shake: float = on(t, 3.6, 4.4, 0.15)
	var look: float = on(t, 4.35, 5.5, 0.25)
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		var rub := Vector3(sin(t * 15.0 + i * PI) * 0.035, cos(t * 15.0 + i * PI) * 0.022, sin(t * 7.0) * 0.02)
		m.hand(i, Vector3(s * 0.045, 0.86, -0.50) + rub, scrub, 0.0, 0.0)
		m.hand(i, Vector3(s * 0.17, 0.84 + absf(sin(t * 26.0)) * 0.06, -0.46), shake, 0.0, 0.0)
		m.hand(i, Vector3(s * 0.15, 1.02, -0.38), look, 0.0, 0.0)
		m.wrist(i, 30.0, look)
		m.curl(i, 0.25 if scrub > 0.3 else 0.05)
	m.chest(Vector3(-11.0 * scrub - 5.0 * shake + 4.0 * look, sin(t * 7.5) * 3.0 * scrub, 0))
	m.head(Vector3(-14.0 * scrub - 4.0 * look, 14.0 * sin((t - 4.4) * 5.5) * look, 0))
	m.hips(Vector3(sin(t * 7.5) * 0.012 * scrub, -0.015 * scrub, 0.02))


## Łapy pod suszarką, obraca je i chucha dla pewności.
static func _dry(m: WorkerMotion, t: float) -> void:
	var w: float = on(t, 0.1, 3.9, 0.35)
	var wipe: float = on(t, 3.8, 4.9, 0.25)
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		m.hand(i, Vector3(s * 0.07 + sin(t * 9.0 + i * PI) * 0.03, 0.87 + sin(t * 31.0 + i) * 0.006, -0.40), w, 0.0, 0.0)
		m.wrist(i, 22.0 * sin(t * 4.5), w)
		m.hand(i, Vector3(s * 0.20, 0.46 + 0.07 * sin(t * 14.0), -0.24), wipe, 0.0, 0.0)
		m.curl(i, 0.1)
	m.chest(Vector3(-4.0 * w, 0, sin(t * 4.5) * 2.0 * w))
	m.head(Vector3(-8.0 * w + 6.0 * wipe, 0, 6.0 * sin(t * 2.2) * w))


## Kubek z wodą (duszkiem i do kosza) albo z kawą (dmucha, siorbie, a potem dostaje kopa).
static func _cup(m: WorkerMotion, t: float, coffee: bool) -> void:
	var U := EmoteUse
	var front := Vector3(0.13, 0.80, -0.42)
	var lips := MOUTH + Vector3(0.03, -0.01, -0.10)
	if coffee:
		m.hand(R, k(t, [[0.1, Vector3(0.16, 0.80, -0.50)], [0.8, Vector3(0.16, 0.80, -0.50)], [1.3, front], [U.T_SIP - 0.4, front + Vector3(-0.05, 0.08, 0.05)], [U.T_SIP, lips],
				[U.T_SIP_END, lips], [U.T_SIP_END + 0.4, front], [7.2, front]]), on(t, 0.0, 7.3, 0.35), on(t, U.T_SIP - 0.3, U.T_SIP_END + 0.2), 1.0)
		m.curl(R, 0.6)
		var kick: float = on(t, 4.7, 6.7, 0.15)
		m.hand(L, Vector3(-0.44, 1.16 + 0.05 * sin(t * 30.0), -0.10), kick, 0.0, 0.0)
		m.curl(L, 0.95 * kick)
		m.chest(Vector3(4.0 * on(t, U.T_SIP, U.T_SIP_END) + 6.0 * kick, 0, sin(t * 38.0) * 1.6 * kick))
		m.head(Vector3(-9.0 * on(t, 1.3, U.T_SIP - 0.2) + 9.0 * on(t, U.T_SIP, U.T_SIP_END) + 8.0 * kick, sin(t * 44.0) * 2.4 * kick, 0))
		m.hips(Vector3(0, absf(sin(t * 13.0)) * 0.035 * kick, 0))
		for i in 2:
			m.foot(i, Vector3(0, maxf(0.0, sin(t * 13.0 + i * PI)) * 0.07, 0), 0.0, 0.0, kick)
		return
	m.hand(R, k(t, [[0.1, Vector3(0.10, 0.62, -0.52)], [1.1, Vector3(0.10, 0.62, -0.52)], [1.6, front], [1.9, lips], [3.2, lips], [3.6, front], [4.0, front],
			[4.35, Vector3(0.30, 1.06, 0.0)], [4.62, Vector3(0.22, 0.92, -0.52)], [5.2, front]]), on(t, 0.0, 5.3, 0.35), on(t, 1.6, 3.4), 1.0)
	m.curl(R, 0.6 if t < 4.5 else 0.05)
	var gulp: float = on(t, 1.9, 3.2, 0.2)
	m.chest(Vector3(-9.0 * on(t, 0.1, 1.3) + 7.0 * gulp, 0, 0))
	m.head(Vector3(-8.0 * on(t, 0.1, 1.3) + 22.0 * gulp + absf(sin(t * 8.0)) * 3.0 * gulp + 10.0 * on(t, 3.3, 3.9), 0, 0))
	m.hand(L, MOUTH + Vector3(-0.02, 0.0, -0.10), on(t, 3.4, 4.0, 0.2), 1.0, 0.0)


## Siada na brzegu mebla za sobą (wysokość siedziska SEAT): krótkie nogi dyndają w powietrzu.
static func _seat(m: WorkerMotion, t: float, end: float) -> float:
	var up: float = smoothstep(0.12, 0.55, t) * (1.0 - smoothstep(end - 0.5, end - 0.1, t))
	var hop: float = on(t, 0.0, 0.6, 0.2) + on(t, end - 0.55, end, 0.2)
	m.hips(Vector3(0, 0.055 * up + 0.10 * hop, 0.40 * up))
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		m.foot(i, Vector3(s * 0.02, 0.20 + 0.025 * sin(t * 3.1 + i * 1.7), 0.03 + 0.05 * sin(t * 3.1 + i * 1.7)), -12.0 + 14.0 * sin(t * 3.1 + i * 1.7), s * -9.0, up)
	return up


## Kanapa w biurze: uda leżą na siedzisku (wierzch 0,45 m), kolana wystają za brzeg, łydki dyndają przed nim, a dłonie leżą na udach.
## Co jakiś czas zerka na boki i klepie się w kolano.
static func _sit(m: WorkerMotion, t: float) -> void:
	var end: float = LENGTHS["siad"]
	var up: float = smoothstep(0.12, 0.55, t) * (1.0 - smoothstep(end - 0.5, end - 0.1, t))
	var hop: float = on(t, 0.0, 0.6, 0.2) + on(t, end - 0.55, end, 0.2)
	var lazy: float = smoothstep(0.9, 1.7, t)
	m.hips(Vector3(0, 0.085 * up + 0.10 * hop, 0.27 * up))
	m.pelvis(Vector3(6.0 * up, 0, 0))
	m.chest(Vector3((4.0 + 1.4 * sin(t * 1.3)) * up, 0, 0))
	m.head(Vector3(-4.0 * up, 24.0 * sin(t * 0.55) * smoothstep(0.55, 0.95, absf(sin(t * 0.21))) * lazy, 5.0 * sin(t * 0.8) * up))
	var pat: float = maxf(0.0, sin(t * 9.0)) * on(fmod(t, 9.0), 6.0, 7.4, 0.2) * lazy
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		var swing: float = sin(t * 2.6 + i * 1.9)
		m.foot(i, Vector3(s * 0.03, 0.225 + 0.015 * absf(swing), 0.01 - 0.045 * swing), 4.0 + 12.0 * swing, s * -8.0, up)
		m.hand(i, Vector3(s * 0.165, 0.565 + 0.05 * pat * float(i == R), 0.115), on(t, 0.15, end - 0.3, 0.45), 0.0, 0.0)
		m.aim_hand(i, Vector3(-s * 0.12, -0.30, -1.0), up, Vector3(-s, 0.0, 0.0))
		m.curl(i, 0.12)


## Tron: gazeta, przewracanie stron, skupienie i ulga.
static func _throne(m: WorkerMotion, t: float) -> void:
	var up: float = _seat(m, t, LENGTHS["tron"])
	var read: float = on(t, 0.9, 12.6, 0.45)
	var push: float = on(t, EmoteUse.T_PUSH, EmoteUse.T_RELIEF, 0.3)
	var ahh: float = on(t, EmoteUse.T_RELIEF, EmoteUse.T_RELIEF + 1.6, 0.2)
	var flip: float = on(t, 4.0, 4.7, 0.2)
	m.pelvis(Vector3(-2.0 * up, 0, 0))
	m.chest(Vector3(-6.0 * up - 13.0 * push + 11.0 * ahh, 0, sin(t * 60.0) * 0.9 * push))
	m.head(Vector3(-9.0 * read * (1.0 - ahh) - 6.0 * push + 16.0 * ahh, 7.0 * sin(t * 1.6) * read * (1.0 - push), 0))
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		var at := Vector3(s * 0.27, 0.82 + 0.008 * sin(t * 2.0), -0.10)
		if i == R:
			at += Vector3(-0.20, 0.05, -0.04) * flip
		m.hand(i, at, read, 0.0, 1.0)
		m.curl(i, 0.75)


## Prysznic: szoruje pachy i plecy, śpiewa z rozłożonymi rękami.
static func _shower(m: WorkerMotion, t: float) -> void:
	var a: float = on(t, 0.3, 2.7, 0.3)
	var b: float = on(t, 2.6, 4.9, 0.3)
	var sing: float = on(t, 4.9, 8.7, 0.35)
	m.hand(L, Vector3(-0.34, 1.20, -0.05), a, 0.0, 0.0)
	m.hand(R, Vector3(-0.20, 0.80 + 0.06 * sin(t * 13.0), -0.20), a, 0.0, 0.0)
	m.hand(R, Vector3(0.34, 1.20, -0.05), b, 0.0, 0.0)
	m.hand(L, Vector3(0.20, 0.80 + 0.06 * sin(t * 13.0), -0.20), b, 0.0, 0.0)
	m.hand(R, MOUTH + Vector3(0.03, -0.05, -0.16), sing, 1.0, 0.0)
	m.curl(R, 0.8 * sing + 0.15)
	m.hand(L, Vector3(-0.50, 0.95 + 0.10 * sin(t * 3.4), -0.22), sing, 0.0, 0.0)
	m.chest(Vector3(6.0 * sing, 9.0 * sin(t * 3.4) * sing, -7.0 * a + 7.0 * b))
	m.head(Vector3(16.0 * sing + 4.0 * sin(t * 6.8) * sing, 0, 8.0 * sin(t * 3.4) * sing + 7.0 * a - 7.0 * b))
	m.hips(Vector3(0.03 * sin(t * 3.4), 0.0, 0.0) * (a + b + sing))


## Lustro: podkręca wąsa, sprawdza profile i strzela z palców do przystojniaka po drugiej stronie.
static func _mirror(m: WorkerMotion, t: float) -> void:
	var twirl: float = on(t, 0.2, 2.6, 0.3)
	var pose_: float = on(t, 2.6, 4.2, 0.3)
	var guns: float = on(t, 4.2, 5.8, 0.18)
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		m.hand(i, MOUTH + Vector3(s * (0.10 + 0.02 * sin(t * 9.0)), 0.02 + 0.02 * cos(t * 9.0), -0.06), twirl, 1.0, 0.0)
		m.hand(i, Vector3(s * 0.22, 0.90 + 0.05 * absf(sin(t * 8.0)), -0.52), guns, 0.0, 0.0)
	m.akimbo(L, pose_)
	m.akimbo(R, pose_)
	m.curl(L, 0.7 * twirl)
	m.curl(R, 0.7 * twirl)
	m.point(L, guns)
	m.point(R, guns)
	m.chest(Vector3(-5.0 * twirl + 9.0 * pose_ + 3.0 * guns, 22.0 * sin((t - 2.6) * 4.0) * pose_, 0))
	m.head(Vector3(-4.0 * twirl + 5.0 * pose_, 32.0 * sin((t - 2.6) * 4.0) * pose_, 9.0 * guns))
	m.hips(Vector3(0, -0.02 * guns, 0.02 * guns))


## Szyld firmy (tools/preview/poster_art.gd): dźwiga koniec kanapy, obiema rękami od spodu, odchylony od ciężaru, w pół kroku.
## side: po której stronie ma widza (1 = prawa ręka bliżej).
static func _logo(m: WorkerMotion, side: float) -> void:
	var near: int = R if side > 0.0 else L
	var far: int = 1 - near
	m.hand(near, Vector3(0.36 * side, 0.50, -0.47), 1.0, 0.0, 1.0)
	m.hand(far, Vector3(-0.30 * side, 0.47, -0.47), 1.0, 0.0, 1.0)
	m.curl(near, 0.7)
	m.curl(far, 0.7)
	m.hips(Vector3(0, -0.07, 0.03))
	m.chest(Vector3(9.0, 0, 0))
	m.head(Vector3(-4.0, -16.0 * side, 5.0 * side))
	m.foot(near, Vector3(0.03 * side, 0.0, -0.20 if side > 0.0 else 0.20), 0.0, 0.0, 1.0)
	m.foot(far, Vector3(-0.03 * side, 0.07, 0.24 if side > 0.0 else -0.18), 24.0 if side > 0.0 else -8.0, 0.0, 1.0)


# --- Klocki ruchu -------------------------------------------------------------------------------------------------

## Wartość z kluczy [[czas, wartość, jak], ...]. Jak się dojeżdża do klucza: "" łagodnie, "o" szybko i hamuje, "i" rozpędza się,
## "b" przestrzeliwuje i wraca. Na końcach stoi.
static func k(t: float, keys: Array) -> Variant:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(keys.size() - 1):
		var b: float = keys[i + 1][0]
		if t < b:
			var u: float = (t - float(keys[i][0])) / (b - float(keys[i][0]))
			match keys[i + 1][2] if keys[i + 1].size() > 2 else "":
				"o": u = 1.0 - pow(1.0 - u, 3.0)
				"i": u = u * u * u
				"b": u = 1.0 + 2.9 * pow(u - 1.0, 3.0) + 1.9 * pow(u - 1.0, 2.0)
				_: u = u * u * (3.0 - 2.0 * u)
			return lerp(keys[i][1], keys[i + 1][1], u)
	return keys[keys.size() - 1][1]


## Trwa od a do b (z miękkimi brzegami `soft`).
static func on(t: float, a: float, b: float, soft: float = 0.25) -> float:
	return smoothstep(a, a + soft, t) * (1.0 - smoothstep(b - soft, b, t))


## Uderzenie w chwili a: skok i wygasanie.
static func hit(t: float, a: float, fade: float = 0.3) -> float:
	return smoothstep(a - 0.05, a, t) * exp(-maxf(t - a, 0.0) / (fade * 0.4)) if t > a - 0.05 and t < a + fade * 3.0 else 0.0


## Co uderzenie na drugą stronę: w pierwszej połowie szybki ruch, potem chwila w pozie (-1 albo 1).
static func flip(beat: float) -> float:
	var n: int = floori(beat)
	return lerpf(-1.0, 1.0, smoothstep(0.0, 0.55, beat - n)) * (1.0 if n % 2 == 0 else -1.0)


## Dłoń na miejscu i ułożona: dokąd palce, gdzie patrzy jej wnętrze. head: punkt jedzie z głową, grab: punkt we wnętrzu dłoni.
static func put(m: WorkerMotion, i: int, at: Vector3, fingers: Vector3, inside: Vector3, w: float, head: float = 0.0, grab: float = 0.0) -> void:
	m.hand(i, at, w, head, grab)
	m.palm(i, fingers, inside, w)


## To samo lewą ręką, z punktami podanymi jak dla prawej (lustro).
static func _left(m: WorkerMotion, at: Vector3, fingers: Vector3, inside: Vector3, w: float, head: float = 0.0, grab: float = 0.0) -> void:
	var flip_x := Vector3(-1, 1, 1)
	put(m, L, at * flip_x, fingers * flip_x, inside * flip_x, w, head, grab)


## Stopa naprawdę robi krok: odrywa się, staje w `to` między a i b, a potem wraca.
static func step(m: WorkerMotion, i: int, t: float, a: float, b: float, to: Vector3, turn: float = 0.0, pitch: float = 0.0, dur: float = 0.24) -> void:
	if t < a or t > b:
		return
	var go: float = smoothstep(a, a + dur, t)
	var back: float = smoothstep(b - dur, b, t)
	var w: float = go * (1.0 - back)
	var lift: float = 0.045 * (sin(PI * go) + sin(PI * back))
	m.foot(i, to * w + Vector3.UP * lift, pitch * w, turn * w, 1.0)


# --- Emotki z koła ------------------------------------------------------------------------------------------------

## Fajka. Zgarbiony odpala w osłonie dłoni, potem luz: ciężar na jednej nodze, kciuk za szelką, buch z odchyleniem i pstryk z zamachu.
static func _smoke(m: WorkerMotion, t: float) -> void:
	var S := EmoteSmoke
	var cig: Vector3 = S.CIG_DIR                                        # papieros w ustach: od warg do żaru
	var lips: Vector3 = S.LIPS + cig * 0.027                             # tu łapią go palce
	var spark: Vector3 = S.LIPS + cig * (S.FILTER_LEN + S.PAPER_LEN) + Vector3(-0.022, -0.112, -0.01)
	var away := Vector3(0.47, 0.90, -0.20)
	var held: float = maxf(on(t, 0.55, 1.5, 0.2), maxf(on(t, 4.2, 5.45, 0.3), on(t, 6.95, 8.1, 0.3)))
	var loose: float = on(t, 5.35, 7.25, 0.35)
	# Papieros w „nożycach”: wskazujący i środkowy, dłoń z boku twarzy.
	m.hold(R, k(t, [[0.15, BIB + Vector3(-0.02, 0.02, 0.0)], [S.T_CIG_OUT, BIB + Vector3(-0.02, 0.02, 0.0)], [0.9, Vector3(0.12, 0.84, -0.40)], [S.T_TO_LIPS - 0.05, lips], [S.T_TO_LIPS + 0.15, lips]]), S.BETWEEN,
			Vector3(-0.38, 0.90, 0.25), -cig, on(t, 0.0, 1.75, 0.35), on(t, 0.95, 1.6))
	m.hand(R, POCKET, on(t, 1.45, 2.25, 0.25), 0.0, 0.0)
	# Zapalniczka w pięści, płomień dokładnie pod żarem.
	m.hold(R, k(t, [[S.T_LIGHTER_OUT, spark + Vector3(0.06, -0.10, 0.0)], [2.35, spark + Vector3(0.0, -0.012, 0.0)], [S.T_FAIL, spark + Vector3(0.0, -0.012, 0.0)], [S.T_FLAME, spark]]), S.LIGHTER, Vector3(-0.97, 0.0, -0.25), Vector3(-0.25, 0.0, 0.97),
			on(t, 2.0, 3.85, 0.3), on(t, 2.0, 3.85, 0.3))
	m.hand(R, POCKET, on(t, 3.65, 4.3, 0.25), 0.0, 0.0)
	# Buch, luz z papierosem obok głowy, drugi buch i pstryk.
	m.hold(R, k(t, [[S.T_TAKE - 0.15, lips], [S.T_DRAG1_END, lips], [S.T_DRAG1_END + 0.5, away, "b"], [S.T_DRAG2 - 0.5, away], [S.T_DRAG2 - 0.05, lips], [S.T_DRAG2_END + 0.05, lips],
			[8.35, Vector3(0.42, 0.92, -0.16)], [S.T_FLICK, Vector3(0.32, 0.96, -0.40), "i"], [9.1, Vector3(0.33, 0.86, -0.38), "o"]]), S.BETWEEN,
			k(t, [[S.T_DRAG1_END, Vector3(-0.38, 0.90, 0.25)], [S.T_DRAG1_END + 0.5, Vector3(0.05, 0.95, -0.3)], [S.T_DRAG2 - 0.5, Vector3(0.05, 0.95, -0.3)], [S.T_DRAG2 - 0.05, Vector3(-0.38, 0.90, 0.25)],
			[S.T_DRAG2_END + 0.05, Vector3(-0.38, 0.90, 0.25)], [8.35, Vector3(-0.1, 0.95, -0.2)], [S.T_FLICK + 0.05, Vector3(-0.1, 0.35, -0.9), "i"]]),
			k(t, [[S.T_DRAG1_END, -cig], [S.T_DRAG1_END + 0.5, Vector3(-0.85, 0.0, 0.5)], [S.T_DRAG2 - 0.5, Vector3(-0.85, 0.0, 0.5)], [S.T_DRAG2 - 0.05, -cig], [S.T_DRAG2_END + 0.05, -cig], [8.35, Vector3(-0.9, 0.0, 0.4)]]),
			on(t, 4.0, 9.6, 0.35), held)
	m.curl(R, k(t, [[0.0, 0.5], [1.5, 0.5], [1.8, 0.8], [3.95, 0.8], [4.3, 0.55], [8.4, 0.55], [S.T_FLICK - 0.03, 0.8], [S.T_FLICK + 0.07, 0.0], [9.3, 0.15]]))
	m.two(R, 0.8 * maxf(on(t, 0.4, 1.6, 0.2), on(t, 4.1, S.T_FLICK - 0.02, 0.2)))
	# Lewa: osłania płomień, potem kciuk za szelką.
	put(m, L, MOUTH + Vector3(-0.10, -0.20, -0.10), Vector3(0.1, 0.95, -0.25), Vector3(0.95, 0.1, 0.25), on(t, 2.15, 3.85, 0.35), 1.0)
	put(m, L, Vector3(-0.17, 0.63, -0.25), Vector3(0.75, -0.35, -0.3), Vector3(0.0, 0.1, 1.0), on(t, 3.9, 9.3, 0.45))
	m.curl(L, k(t, [[2.0, 0.3], [3.8, 0.3], [4.2, 0.75]]))
	var light: float = on(t, 2.2, 3.75, 0.35)
	var fail: float = hit(t, S.T_FAIL + 0.03, 0.25)
	var drag: float = maxf(on(t, S.T_TAKE, S.T_DRAG1_END + 0.25, 0.3), on(t, S.T_DRAG2 - 0.1, S.T_DRAG2_END + 0.2, 0.25))
	var blow: float = on(t, S.T_EXHALE - 0.2, S.T_PUFF + 0.45, 0.25)
	var nose: float = on(t, S.T_NOSE - 0.1, 8.55, 0.18)
	var cool: float = on(t, 3.9, 9.4, 0.5)
	var fling: float = hit(t, S.T_FLICK, 0.5)
	m.chest(Vector3(-8.0 * light - 5.0 * fail + 9.0 * drag + 13.0 * blow - 7.0 * nose - 5.0 * fling + 2.0 * cool,
			12.0 * maxf(held, light * 0.4) - 9.0 * loose - 13.0 * on(t, 8.15, S.T_FLICK, 0.3) + 12.0 * fling, 5.0 * cool + 2.0 * sin(t * 1.5) * loose))
	m.head(Vector3(-5.0 * light + 3.0 * fail + 5.0 * drag + 19.0 * blow - 13.0 * nose + 5.0 * fling, -7.0 * held + 13.0 * loose * (1.0 - blow) + 7.0 * sin(t * 1.3) * loose, -7.0 * cool + 9.0 * fail))
	m.hips(Vector3(-0.045 * cool, -0.028 * light - 0.012 * cool + 0.022 * drag, 0.015 * blow))
	m.pelvis(Vector3(-3.0 * blow, 0, -6.0 * cool))
	step(m, R, t, 3.95, 9.45, Vector3(0.05, 0, -0.07), -24.0, 0.0, 0.3)
	m.belly(0.09 * drag - 0.09 * blow - 0.06 * nose + 0.05 * light)
	m.puff(0.04 * drag - 0.05 * blow)
	# Tupie czubkiem w rytm spokoju.
	m.foot(R, Vector3(0.05, 0, -0.07), 16.0 * maxf(0.0, sin(t * 6.0)) * on(t, 5.9, 7.1, 0.2), -24.0, on(t, 5.9, 7.1, 0.1))


## Browar. Puszka zza szelek, otwarcie od siebie, duszkiem z odchyleniem do tyłu, beknięcie całym ciałem, puszka o kask i rzut przez ramię.
static func _beer(m: WorkerMotion, t: float) -> void:
	var B := EmoteBeer
	# Puszka trzymana całą dłonią: [czas, środek puszki, dokąd wieczko, gdzie patrzy wnętrze dłoni].
	var up := Vector3(0, 1, 0)
	var side := Vector3(-0.95, 0, -0.3)
	var bib := BIB + Vector3(0.0, -0.01, 0.0)
	var front := Vector3(0.07, 0.70, -0.35)
	var chill := Vector3(0.33, 0.75, -0.30)
	var bonk := Vector3(0.33, 1.13, -0.12)
	var look_at := Vector3(0.17, 0.86, -0.38)
	var at: Vector3 = k(t, [[0.1, bib], [B.T_CAN_OUT, bib], [0.95, Vector3(0.17, 0.86, -0.37), "b"], [1.2, front], [B.T_DRINK - 0.4, front], [B.T_DRINK, B.lips_center(t)], [B.T_DRINK_END + 0.1, B.lips_center(t)],
			[B.T_DRINK_END + 0.6, chill, "b"], [6.9, chill], [7.24, Vector3(0.50, 1.02, -0.13)], [B.T_CRUSH - 0.03, bonk, "i"], [B.T_CRUSH + 0.2, bonk], [7.98, look_at], [8.22, look_at],
			[B.T_TOSS - 0.24, Vector3(0.32, 0.66, -0.34)], [B.T_TOSS + 0.06, Vector3(0.36, 1.13, 0.05), "i"], [9.05, Vector3(0.37, 1.10, 0.02), "o"]])
	var lid: Vector3 = k(t, [[0.95, up], [B.T_DRINK - 0.4, up], [B.T_DRINK, B.lips_axis(t)], [B.T_DRINK_END + 0.1, B.lips_axis(t)], [B.T_DRINK_END + 0.6, Vector3(-0.1, 1, 0.1)], [6.9, Vector3(-0.1, 1, 0.1)],
			[7.24, Vector3(-0.8, 0.25, 0.45)], [B.T_CRUSH + 0.2, Vector3(-0.8, 0.25, 0.45)], [7.98, Vector3(-0.2, 1, 0.15)], [8.22, Vector3(-0.2, 1, 0.15)], [B.T_TOSS - 0.22, Vector3(-0.5, 0.8, 0.1)], [B.T_TOSS + 0.04, Vector3(-0.8, 0.0, 0.5)]])
	var face_to: Vector3 = k(t, [[B.T_CAN_OUT, Vector3(-0.3, 0, 1)], [0.95, side], [B.T_DRINK - 0.4, side], [B.T_DRINK, Vector3(-1, 0, -0.12)], [B.T_DRINK_END + 0.1, Vector3(-1, 0, -0.12)], [B.T_DRINK_END + 0.6, side], [6.9, side],
			[7.24, Vector3(-0.5, 0, -0.8)], [B.T_CRUSH + 0.2, Vector3(-0.5, 0, -0.8)], [7.98, side], [8.5, side], [B.T_TOSS + 0.04, Vector3(-0.5, 0, -0.85)]])
	var near: float = on(t, 1.9, 5.05, 0.35)
	var palm_to: Vector3 = (face_to - lid.normalized() * lid.normalized().dot(face_to)).normalized()
	m.hold(R, at, B.GRIP, palm_to.cross(lid), palm_to, on(t, 0.0, 9.6, 0.45), near)
	m.reach(R, 0.24 * near)
	m.curl(R, k(t, [[0.0, 0.2], [B.T_CAN_OUT, 0.45], [B.T_TOSS - 0.02, 0.45], [B.T_TOSS + 0.08, 0.0], [9.3, 0.1]]))
	# Lewa: palcem za zawleczkę i do góry, potem na biodro.
	var open: float = on(t, 0.85, 1.95, 0.3)
	var ring: Vector3 = front + Vector3(0.0, B.CAN_HEIGHT * 0.5 + 0.015, 0.0)
	m.hold(L, k(t, [[1.0, ring + Vector3(-0.07, 0.07, 0.02)], [1.3, ring], [B.T_OPEN - 0.04, ring], [B.T_OPEN + 0.12, ring + Vector3(-0.09, 0.12, 0.03), "o"]]), Vector3(0.195, 0.055, -0.02), Vector3(0.88, -0.42, -0.2), Vector3(-0.35, -0.85, 0.2), open)
	m.curl(L, 0.55)
	m.point(L, open)
	m.akimbo(L, on(t, 2.0, 5.2, 0.4))
	# Ocieranie wąsa przedramieniem.
	var wipe: float = smoothstep(B.T_WIPE, B.T_WIPE_END, t)
	m.hand(L, Vector3(lerpf(0.22, -0.24, wipe), 0.985, -0.33), on(t, 5.95, 7.05, 0.3), 1.0, 0.0)
	m.elbow_out(L, on(t, 5.95, 7.05, 0.3))
	m.akimbo(L, on(t, 7.15, 8.3, 0.3))
	put(m, L, Vector3(-0.44, 0.66, -0.12), Vector3(-0.7, -0.1, -0.5), Vector3(0, -1, 0.1), on(t, 8.3, 9.4, 0.3))      # przeciwwaga rzutu
	var drink: float = on(t, B.T_DRINK - 0.2, B.T_DRINK_END + 0.15, 0.4)
	var down: float = smoothstep(B.T_DRINK, B.T_DRINK_END - 0.3, t)
	var gulp: float = 0.0
	for g: float in B.T_GULPS:
		gulp += on(t, g - 0.08, g + 0.28, 0.12)
	var pop: float = hit(t, B.T_OPEN, 0.3)
	var aah: float = on(t, B.T_AAH - 0.1, 5.3, 0.15)
	var load_up: float = on(t, 5.2, B.T_BURP + 0.05, 0.25)
	var burp: float = on(t, B.T_BURP, B.T_BURP + 0.7, 0.1)
	var shake: float = sin(t * 62.0) * burp
	var crush: float = on(t, 6.95, B.T_CRUSH, 0.25)
	var bang: float = hit(t, B.T_CRUSH, 0.45)
	var look: float = on(t, 7.8, 8.4, 0.2)
	var wind: float = on(t, 8.2, B.T_TOSS, 0.28)
	var toss: float = hit(t, B.T_TOSS + 0.02, 0.7)
	m.chest(Vector3(5.0 * pop + drink * (4.0 + 9.0 * down) + 1.5 * gulp + 5.0 * aah - 15.0 * load_up + 13.0 * burp + 4.0 * crush - 8.0 * bang - 11.0 * wind + 15.0 * toss,
			7.0 * on(t, 0.2, 1.9, 0.4) + 25.0 * drink - 10.0 * crush + 8.0 * bang + 13.0 * wind - 17.0 * toss, -3.0 * crush - 6.0 * bang + 4.0 * toss + shake * 0.8))
	m.head(Vector3(-9.0 * on(t, 0.9, 1.8) + 8.0 * pop + drink * (6.0 + 12.0 * down) + gulp * 4.5 + 9.0 * aah - 15.0 * load_up + 17.0 * burp + shake * 2.2 - 10.0 * look + 5.0 * toss,
			9.0 * pop - 14.0 * drink - 9.0 * crush - 22.0 * on(t, 8.65, 9.5, 0.2), -6.0 * aah - 10.0 * crush + 19.0 * bang + 7.0 * on(t, 6.0, 7.0)))
	m.hips(Vector3(-0.03 * drink, -0.03 * load_up + 0.03 * burp - 0.014 * gulp - 0.045 * bang - 0.045 * wind + 0.03 * toss, -0.05 * drink * down + 0.03 * load_up - 0.03 * burp))
	m.pelvis(Vector3(-5.0 * drink * down + 4.0 * load_up, 4.0 * wind - 6.0 * toss, -4.0 * drink))
	# Brzuch rośnie z każdym łykiem i opada z beknięciem.
	m.belly(0.11 * down * (1.0 - smoothstep(B.T_BURP, B.T_BURP + 0.3, t)) + 0.05 * gulp + 0.07 * load_up - 0.12 * burp + 0.06 * hit(t, 6.1, 0.3))
	m.puff(-0.05 * gulp - 0.08 * load_up + 0.10 * burp + 0.03 * shake - 0.11 * bang)
	step(m, L, t, 1.95, 7.0, Vector3(-0.05, 0, -0.05), 12.0)
	step(m, R, t, 8.05, 9.5, Vector3(0.04, 0, -0.09), -10.0)


## Ósemka, którą rysuje biodrami (EmotePee celuje strumieniem w tę samą stronę, bo jest przypięty do bioder).
static func pee_aim(t: float) -> Vector3:
	return Vector3(sin((t - 2.0) * 2.9), 0, 0.6 * sin((t - 2.0) * 5.8)) * smoothstep(1.9, 2.5, t) * (1.0 - smoothstep(EmotePee.T_STOP - 0.5, EmotePee.T_STOP, t))


## Sikanie bez trzymanki: majstruje przy rozporku, ręce na biodra, brzuch do przodu, gwiżdże w niebo i rysuje ósemki. Na koniec podskoki.
static func _pee(m: WorkerMotion, t: float) -> void:
	var fly: float = maxf(on(t, 0.15, 1.15, 0.3), on(t, 5.85, 6.55, 0.25))
	var going: float = on(t, EmotePee.T_START - 0.25, EmotePee.T_STOP + 0.1, 0.45)
	var shake: float = on(t, EmotePee.T_STOP + 0.05, EmotePee.T_STOP + 0.65, 0.1)
	var shiver: float = on(t, 1.55, 2.0, 0.12)                                  # ulga: dreszcz od stóp do głów
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		put(m, i, Vector3(s * 0.07, 0.47 + 0.05 * sin(t * 17.0 + i * PI) * fly, -0.31), Vector3(-s * 0.7, -0.6, -0.3), Vector3(0, -0.1, 1), fly)
		m.curl(i, 0.55)
		m.akimbo(i, on(t, 1.05, 5.95, 0.35))
		step(m, i, t, 0.1 + 0.22 * i, 6.45 + 0.2 * i, Vector3(s * 0.075, 0, -0.01), s * -18.0)
	var draw: Vector3 = pee_aim(t) * going
	m.hips(Vector3(0.075 * draw.x, -0.03 * going + 0.02 * absf(draw.x) - 0.04 * fly + 0.035 * absf(sin(t * 21.0)) * shake, -0.075 * going + 0.035 * draw.z - 0.03 * shake))
	m.pelvis(Vector3(9.0 * going + 8.0 * draw.z, -24.0 * draw.x, 9.0 * draw.x + 7.0 * sin(t * 21.0) * shake))
	m.chest(Vector3(-24.0 * fly + 6.0 * going - 5.0 * shake, 19.0 * draw.x + sin(t * 44.0) * 2.5 * shiver, -11.0 * draw.x))
	var sky: float = on(t, 1.35, 3.75, 0.35)
	var peek: float = on(t, 3.7, 4.55, 0.22)                                     # czy ktoś nie patrzy
	var down: float = on(t, 4.5, 5.9, 0.25)
	m.head(Vector3(-14.0 * fly + 17.0 * sky - 20.0 * down, 42.0 * peek * k(t, [[3.95, 1.0], [4.25, -1.0]]), 9.0 * sin(t * 5.2) * sky + sin(t * 48.0) * 3.0 * shiver))
	# Na odchodne klepie się w brzuch.
	var pat: float = on(t, 6.35, 6.95, 0.18)
	m.belly(0.05 * on(t, 0.9, 1.35, 0.15) - 0.07 * on(t, EmotePee.T_START, 2.4, 0.3) + 0.05 * sin(t * 26.0) * pat)
	m.puff(-0.05 * on(t, 0.9, 1.4, 0.15) + 0.05 * on(t, 1.4, 2.1, 0.15))
	put(m, R, Vector3(0.12, 0.60 + 0.02 * sin(t * 26.0), -0.29), Vector3(-0.8, 0.2, -0.2), Vector3(0, 0, 1), pat)


## Drzemka: ziewa i przeciąga się, siada, kładzie z rękami pod głową i nogą na nodze. Brzuch chodzi jak miech, a pobudka jest nagła.
static func _nap(m: WorkerMotion, t: float) -> void:
	var yawn: float = on(t, 0.0, 1.05, 0.35)
	var down: float = k(t, [[0.85, 0.0], [1.55, 0.45, "i"], [1.9, 0.45], [2.95, 1.0], [EmoteNap.T_WAKE, 1.0], [9.7, 0.42], [10.1, 0.45], [10.8, 0.0]])
	var sat: float = smoothstep(0.0, 0.42, down)
	var lay: float = smoothstep(0.45, 1.0, down)
	var snore: float = sin((t - 2.0) * TAU / EmoteNap.BREATH) * lay
	var thud: float = hit(t, 1.55, 0.4)
	var startle: float = on(t, EmoteNap.T_WAKE + 0.1, 10.15, 0.34)
	m.hips(Vector3(0, 0.02 * yawn - 0.215 * sat, 0.16 * sat))
	m.pelvis(Vector3(16.0 * sat * (1.0 - lay) + 82.0 * lay, 0, 0))
	m.chest(Vector3(11.0 * yawn - 22.0 * sat * (1.0 - lay) - 8.0 * thud + 6.0 * snore * lay + 7.0 * startle, 5.0 * sin(t * 5.0) * yawn, 0))
	m.head(Vector3(15.0 * yawn - 9.0 * thud - 16.0 * lay + 8.0 * snore + 8.0 * startle, 30.0 * sin((t - 9.4) * 9.5) * startle, 7.0 * lay))
	var under: float = smoothstep(1.95, 3.0, t) * (1.0 - smoothstep(EmoteNap.T_WAKE + 0.2, EmoteNap.T_WAKE + 0.6, t))
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		put(m, i, Vector3(s * 0.40, 1.00 + 0.02 * sin(t * 4.0), 0.03), Vector3(s * 0.35, 0.9, 0.1), Vector3(0, 0.2, -1), yawn)
		m.hand(i, Vector3(s * 0.27, 0.10, 0.36), on(t, 1.05, 3.2, 0.5) + on(t, 9.95, 10.9, 0.4), 0.0, 0.0)
		# Miejsce pod głową wstaje razem z tułowiem, więc dłonie nie przelatują przez ciało.
		m.hand(i, Vector3(s * 0.43, 0.76, 0.06).lerp(Vector3(s * 0.30, 0.17, 0.72), lay) + Vector3(s * 0.08, 0.06, 0) * sin(PI * lay), under, 0.0, 0.0)
		m.aim_hand(i, Vector3(-s * 0.9, -0.15, 0.35), under)
		put(m, i, Vector3(s * 0.40, 0.62 + 0.05 * sin(t * 27.0 + i * PI), 0.0), Vector3(s * 0.5, 0.7, -0.4), Vector3(0, 0, -1), startle)
		m.curl(i, k(t, [[0.0, 0.9], [0.9, 0.9], [1.2, 0.2], [9.2, 0.25], [9.4, 0.0], [10.2, 0.2]]))
	m.belly(0.10 * snore + 0.06 * yawn - 0.06 * startle + 0.10 * thud)
	m.puff(0.07 * yawn - 0.04 * snore + 0.09 * hit(t, EmoteNap.T_WAKE + 0.12, 0.5))
	# Przez sen drapie się po brzuchu.
	var itch: float = on(t, 5.5, 7.1, 0.4)
	put(m, R, Vector3(0.14 + 0.035 * sin(t * 15.0), 0.40, 0.36), Vector3(-0.85, 0.05, -0.35), Vector3(0, -1, 0), itch)
	var cross: float = on(t, 2.75, EmoteNap.T_WAKE + 0.06, 0.3)
	var jolt: float = on(t, EmoteNap.T_WAKE, 9.75, 0.12)
	m.foot(L, Vector3(0.02, 0.07 * jolt, -0.12), 20.0 * jolt, 0.0, sat)
	m.foot(R, Vector3(0.0, 0.07 * jolt, -0.14), 20.0 * jolt, 0.0, sat * (1.0 - cross))
	m.foot(R, Vector3(-0.17, 0.20 + 0.016 * sin(t * 5.0), -0.20), 42.0 + 10.0 * sin(t * 5.0), 0.0, cross)


## Kierownik: gwizdek z nabraniem powietrza, „ty tam!”, „a ty tu!” z wypadem w bok, grożenie palcem, tupnięcie i trzy klaśnięcia.
static func _boss(m: WorkerMotion, t: float) -> void:
	var breath: float = on(t, 0.15, EmoteBoss.T_WHISTLE, 0.25)
	var blow: float = on(t, EmoteBoss.T_WHISTLE, EmoteBoss.T_WHISTLE + 0.75, 0.08)
	# Gwizdek w lewej: kamera emotki stoi z prawej, więc widać go w ustach.
	_left(m, MOUTH + Vector3(0.14, -0.08, -0.05), Vector3(-0.9, 0.3, -0.1), Vector3(0, 0.1, 1), on(t, 0.05, 1.45, 0.28), 1.0, 1.0)
	m.akimbo(R, on(t, 0.1, 1.4, 0.35))
	m.akimbo(L, on(t, 1.4, 2.5, 0.3))
	# „Ty tam!”: prawa ręka w prawo, zamach zza ucha.
	var there: float = smoothstep(1.15, 1.6, t) * (1.0 - smoothstep(2.25, 2.5, t))
	put(m, R, k(t, [[1.5, Vector3(0.38, 0.90, 0.02)], [1.74, Vector3(0.55, 0.86, -0.06), "b"], [2.0, Vector3(0.52, 0.88, -0.05)], [2.16, Vector3(0.57, 0.85, -0.07), "b"]]),
			Vector3(0.97, 0.03, -0.25), Vector3(-0.2, -0.35, -0.9), there)
	# „A ty tu!”: lewa ręka w podłogę po lewej.
	var here: float = on(t, 2.4, 3.45, 0.2)
	put(m, L, k(t, [[2.4, Vector3(-0.30, 0.98, -0.02)], [2.64, Vector3(-0.46, 0.64, -0.24), "b"], [2.95, Vector3(-0.45, 0.68, -0.23)], [3.1, Vector3(-0.47, 0.62, -0.26), "b"]]),
			Vector3(-0.75, -0.55, -0.35), Vector3(0.1, -0.5, -0.85), here)
	m.akimbo(R, here)
	# Grozi palcem pod nosem.
	var wag: float = on(t, 3.35, 4.65, 0.22)
	var tick: float = sin((t - 3.4) * 14.0)
	put(m, R, Vector3(0.43 + 0.05 * tick, 0.92, -0.17), Vector3(0.55 * sin((t - 3.4) * 14.0 - 0.7), 1.0, -0.15), Vector3(-0.9, 0, -0.4), wag)
	m.akimbo(L, on(t, 3.35, 4.75, 0.25))
	m.curl(L, 0.55)
	m.curl(R, 0.45 if t < 1.4 else 0.95 * (1.0 - smoothstep(4.6, 4.8, t)))
	m.point(R, maxf(there, wag))
	m.point(L, here)
	# Klaszcze: szeroki zamach, trzask, odbicie.
	var claps: float = on(t, 4.65, 6.15, 0.22)
	var gap: float = 1.0
	var clap: float = 0.0
	for c: float in EmoteBoss.T_CLAPS:
		gap = minf(gap, smoothstep(0.0, 0.15, absf(t - c)))
		clap += hit(t, c, 0.22)
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		put(m, i, Vector3(s * (0.05 + 0.30 * gap), 0.66 + 0.10 * gap, -0.30 + 0.06 * gap), Vector3(-s * 0.1, 0.5, -0.85), Vector3(-s, 0, 0), claps)
	if claps > 0.5:
		m.curl(L, 0.05)
		m.curl(R, 0.05)
	var stomp: float = hit(t, 3.5, 0.5)
	m.belly(0.14 * breath - 0.11 * blow + 0.05 * clap)
	m.puff(0.05 * breath - 0.09 * blow + 0.02 * sin(t * 55.0) * blow - 0.03 * clap)
	m.chest(Vector3(9.0 * breath - 8.0 * blow + 4.0 * there - 6.0 * here - 10.0 * wag - 7.0 * clap, -6.0 * on(t, 0.1, 1.4) - 24.0 * there + 22.0 * here + 5.0 * wag, -8.0 * there + 9.0 * here + 2.0 * tick * wag))
	m.head(Vector3(5.0 * breath + 4.0 * blow + sin(t * 55.0) * 1.3 * blow + 4.0 * wag - 5.0 * claps - 5.0 * clap, -21.0 * there + 24.0 * here - 3.0 * wag, 5.0 * there - 6.0 * here + 7.0 * sin((t - 3.4) * 14.0 - 1.3) * wag))
	m.hips(Vector3(0.055 * there - 0.055 * here, 0.02 * breath - 0.02 * blow - 0.03 * there - 0.035 * here - 0.03 * stomp - 0.032 * clap, -0.03 * wag))
	m.pelvis(Vector3(-4.0 * wag, -8.0 * there + 8.0 * here, -4.0 * there + 4.0 * here))
	step(m, R, t, 1.45, 2.5, Vector3(0.10, 0, -0.03), -32.0)
	step(m, L, t, 2.45, 3.4, Vector3(-0.10, 0, -0.04), 32.0)
	step(m, R, t, 3.26, 4.7, Vector3(0.0, 0, -0.10), 0.0)


## Pierd: niewinne spojrzenia, skupienie na jednej nodze, odrzut, ulga, a potem odganianie i ucieczka bokiem na palcach.
static func _fart(m: WorkerMotion, t: float) -> void:
	var end: float = EmoteFart.T_BLAST + EmoteFart.LASTS
	var look: float = k(t, [[0.05, 0.0], [0.25, 1.0, "o"], [0.5, 1.0], [0.7, -1.0, "o"], [0.9, -1.0], [1.1, 0.0]])
	var strain: float = on(t, 0.95, EmoteFart.T_BLAST + 0.03, 0.35)
	var lift: float = on(t, 0.95, end + 0.15, 0.28)
	var blast: float = on(t, EmoteFart.T_BLAST, end, 0.05)
	var kickback: float = hit(t, EmoteFart.T_BLAST, 0.5)
	var relief: float = on(t, end, 3.1, 0.2)
	var jitter: float = sin(t * 75.0) * (0.3 * strain + blast)
	m.head(Vector3(-11.0 * strain + 15.0 * blast + 13.0 * relief, 38.0 * look, 11.0 * lift + jitter * 1.6 - 5.0 * relief))
	m.hips(Vector3(-0.065 * lift, -0.035 * strain + 0.02 * blast + jitter * 0.004 - 0.01 * lift, -0.05 * blast - 0.03 * kickback + 0.03 * strain))
	m.pelvis(Vector3(-11.0 * lift, 0, 12.0 * lift))
	m.chest(Vector3(-11.0 * strain - 4.0 * lift + 8.0 * blast + 9.0 * relief, 12.0 * look - 9.0 * lift, 5.0 * lift + jitter))
	m.belly(0.13 * strain - 0.16 * blast + 0.03 * jitter + 0.04 * relief)
	m.puff(-0.10 * strain + 0.10 * kickback + 0.05 * relief)
	m.foot(R, Vector3(0.13, 0.15 + 0.04 * kickback + jitter * 0.008, -0.01), -16.0, -12.0, lift)
	m.akimbo(R, lift)
	for i in 2:       # pięści zaciśnięte z wysiłku, potem rozluźnione
		m.curl(i, 0.95 * strain + 0.15)
	put(m, L, Vector3(-0.36, 0.70 + 0.10 * blast, -0.24), Vector3(-0.1, 0.9, -0.5), Vector3(0.9, 0, 0.1), on(t, 0.8, end + 0.3, 0.55))
	# Odgania sprzed nosa i udaje, że to nie on.
	var fan: float = on(t, 3.0, 4.5, 0.25)
	var flap: float = sin(t * 17.0)
	put(m, L, MOUTH + Vector3(-0.16 + 0.06 * flap, 0.02, -0.17), Vector3(0.45 * sin(t * 17.0 - 0.7), 0.95, -0.2), Vector3(0.95, 0, 0.3), fan, 0.5)
	put(m, R, Vector3(0.40, 0.66, -0.20), Vector3(0.5, -0.1, -0.8), Vector3(0, 1, 0), on(t, 3.25, 4.35, 0.25))      # „no co?”
	if fan > 0.3:
		m.curl(L, 0.0)
		m.curl(R, 0.05)
	m.chest(Vector3(9.0, -14.0, -6.0) * fan)
	m.head(Vector3(9.0, -24.0 + 5.0 * sin(t * 6.0), -6.0) * fan)
	m.hips(Vector3(0.05, 0.0, 0.0) * fan)
	step(m, R, t, 3.0, 4.6, Vector3(0.09, 0, 0.02), -16.0)
	step(m, L, t, 3.3, 4.75, Vector3(0.06, 0, 0.0), 0.0)


## Bez faktury: skulony rozgląda się całym sobą, śliniony kciuk, liczenie, „ćśś”, krok w przód i podsuwa plik pod nos.
static func _cash(m: WorkerMotion, t: float) -> void:
	var look: float = k(t, [[0.05, 0.0], [0.3, 1.0, "o"], [0.55, 1.0], [0.8, -1.0, "o"], [1.05, -1.0], [1.3, 0.0]])
	var sly: float = on(t, 0.05, 6.1, 0.4)
	var give: float = on(t, 4.5, 5.85, 0.28)
	var nudge: float = hit(t, 5.0, 0.3) + hit(t, 5.35, 0.3)
	# Lewa trzyma rulon całą dłonią: pod okiem przy liczeniu, a na koniec podaje go na otwartej dłoni.
	var C := EmoteCash
	var pocket := Vector3(-0.33, 0.36, -0.02)
	var chest_at := Vector3(-0.07, 0.665, -0.36)
	var low := Vector3(-0.13, 0.64, -0.34)
	var out := Vector3(-0.14, 0.80, -0.55)
	m.hold(L, k(t, [[1.0, pocket], [1.25, pocket], [1.7, chest_at, "b"], [3.4, chest_at], [3.75, low], [4.45, low], [4.85, out, "b"], [5.7, out], [6.15, pocket]])
			+ Vector3(0.0, 0.07, 0.04) * (hit(t, 4.92, 0.2) + hit(t, 5.27, 0.2)) + Vector3(0, -0.02, -0.05) * nudge, C.GRIP,
			k(t, [[1.3, Vector3(0.1, -0.95, -0.25)], [1.7, Vector3(0.75, 0.2, -0.6)], [3.5, Vector3(0.75, 0.2, -0.6)], [3.8, Vector3(0.5, 0.1, -0.85)], [4.5, Vector3(0.5, 0.1, -0.85)], [4.85, Vector3(0.1, 0.12, -1.0)], [5.75, Vector3(0.1, 0.12, -1.0)], [6.1, Vector3(0.1, -0.95, -0.25)]]),
			k(t, [[1.3, Vector3(0.95, 0, 0.2)], [1.7, Vector3(0.45, -0.35, 0.8)], [3.5, Vector3(0.45, -0.35, 0.8)], [3.8, Vector3(0.7, 0.3, 0.6)], [4.5, Vector3(0.7, 0.3, 0.6)], [4.85, Vector3(0.25, 0.95, 0.1)], [5.75, Vector3(0.25, 0.95, 0.1)], [6.1, Vector3(0.95, 0, 0.2)]]),
			on(t, 0.85, 6.5, 0.35))
	m.curl(L, k(t, [[1.0, 0.1], [1.25, 0.42], [4.5, 0.42], [4.85, 0.18], [5.7, 0.18], [5.95, 0.42]]))
	# Ślini kciuk, a potem szczypie banknot po banknocie i ściąga go z rulonu.
	var lick: float = on(t, 1.2, 1.78, 0.2)
	m.hold(R, MOUTH + Vector3(0.02, -0.01, -0.03), Vector3(0.122, 0.10, 0.014), Vector3(-0.75, 0.55, -0.2), Vector3(-0.2, 0.0, 1.0), lick, 1.0)
	var count: float = on(t, C.T_COUNT - 0.25, C.T_COUNT_END + 0.2, 0.25)      # palce są przy rulonie, zanim ruszy pierwszy banknot
	var flick: float = fposmod((t - C.T_COUNT) * C.RATE, 1.0)
	var pull: float = smoothstep(0.1, 0.55, flick) * (1.0 - smoothstep(0.68, 1.0, flick))
	m.hold(R, chest_at + Vector3(0.05, 0.085, -0.01) + Vector3(0.17, 0.035 * sin(pull * PI) + 0.02 * pull, 0.0) * pull, C.PINCH, Vector3(-0.85, -0.25 + 0.35 * pull, -0.35), Vector3(-0.15, -0.95, 0.1), count)
	# „Ćśś”: palec pionowo na wąsie.
	var psst: float = on(t, 3.52, 4.65, 0.32)
	put(m, R, MOUTH + Vector3(0.06, -0.15, -0.09), Vector3(-0.2, 1.0, 0.05), Vector3(-0.9, 0, 0.35), psst, 1.0)
	m.curl(R, 0.5)
	m.point(R, psst)
	m.akimbo(R, on(t, 4.55, 6.2, 0.35))
	m.chest(Vector3(-9.0 * sly + 3.0 * absf(look) - 5.0 * count - 3.0 * psst - 3.0 * give - 4.0 * nudge, 17.0 * look + 5.0 * count + 9.0 * psst - 7.0 * give - 5.0 * pull * count, 4.0 * psst))
	m.head(Vector3(5.0 * absf(look) - 6.0 * count - 2.0 * pull * count + 8.0 * psst + 8.0 * give - 8.0 * nudge, 34.0 * look + 9.0 * count - 7.0 * pull * count + 21.0 * sin((t - 3.5) * 3.2) * psst + 8.0 * give, 8.0 * psst + 9.0 * give))
	m.belly(-0.05 * sly + 0.05 * nudge)
	m.puff(-0.05 * lick + 0.05 * absf(look))
	m.hips(Vector3(0.022 * look - 0.02 * give, -0.045 * sly - 0.01 * absf(look), -0.05 * give - 0.025 * nudge))
	m.pelvis(Vector3(5.0 * sly, 8.0 * look, 0))
	step(m, L, t, 4.45, 6.05, Vector3(0.0, 0, -0.13), 6.0)


## Dłubanie (lewą, bo kamera emotki stoi z prawej i nos zostaje widoczny): palec szuka, coraz głębiej, „pop” z odrzutem głowy, oględziny na odległość ręki, kulka, pstryk i wytarcie o spodnie.
static func _nose(m: WorkerMotion, t: float) -> void:
	var dig: float = on(t, 0.2, EmoteNose.T_OUT + 0.06, 0.28)
	var deep: float = smoothstep(0.9, 2.3, t) * dig
	var turn: float = (t - 0.5) * lerpf(7.0, 9.0, smoothstep(1.0, 2.0, t))
	var nostril := NOSE + Vector3(0.165 - 0.02 * deep, -0.16 + 0.015 * deep, -0.05)
	_left(m, nostril + Vector3(cos(turn) * 0.014, sin(turn) * 0.016, 0), Vector3(-0.88, 0.42 + 0.12 * cos(turn), 0.05), Vector3(0.0, 0.1, 1.0), dig, 1.0)
	m.elbow_out(L, dig * (0.25 + 0.2 * sin(turn)))
	var pop: float = hit(t, EmoteNose.T_OUT + 0.02, 0.45)
	var show_it: float = on(t, EmoteNose.T_OUT, EmoteNose.T_FLICK + 0.1, 0.22)
	var roll: float = on(t, 3.35, EmoteNose.T_FLICK, 0.2)
	_left(m, k(t, [[EmoteNose.T_OUT, Vector3(0.24, 0.92, -0.32)], [2.8, Vector3(0.38, 0.84, -0.27), "b"], [3.15, Vector3(0.30, 0.86, -0.28)], [3.9, Vector3(0.28, 0.84, -0.29)], [EmoteNose.T_FLICK - 0.1, Vector3(0.34, 0.86, -0.14)],
			[EmoteNose.T_FLICK + 0.05, Vector3(0.26, 0.88, -0.36), "i"]]) + Vector3(sin(t * 22.0) * 0.006, 0, 0) * roll, Vector3(-0.1, 0.95, -0.25), Vector3(-0.7, 0, 0.7), show_it)
	var after: float = on(t, EmoteNose.T_FLICK - 0.08, EmoteNose.T_FLICK + 0.65, 0.2)
	_left(m, Vector3(0.27, 0.86, -0.33), Vector3(-0.05, 0.35, -0.9), Vector3(-0.7, -0.6, 0.1), after)
	var wipe: float = on(t, EmoteNose.T_FLICK + 0.35, 5.7, 0.25)
	_left(m, Vector3(0.34, 0.45 + 0.055 * sin(t * 13.0), 0.02), Vector3(0.05, -0.95, -0.2), Vector3(-1, 0, 0), wipe)
	m.curl(L, 0.6 * (1.0 - wipe) * (1.0 - after))
	m.point(L, maxf(dig, show_it * (1.0 - roll)))
	m.akimbo(R, on(t, 0.3, 4.3, 0.4))
	var flick: float = hit(t, EmoteNose.T_FLICK, 0.45)
	var see: float = show_it * (1.0 - smoothstep(4.0, 4.2, t))
	m.head(Vector3(10.0 * dig + 10.0 * deep * sin(turn) * 0.5, -14.0 * cos(turn) * dig, -(9.0 * dig + 10.0 * sin(turn) * dig + 6.0 * deep)))
	m.head(Vector3(12.0 * pop - 5.0 * see, (24.0 + 7.0 * sin(t * 4.2)) * see + 6.0 * flick, 12.0 * see * k(t, [[2.7, 1.0], [3.2, -0.6]])))
	m.head(Vector3(7.0, 0, 0) * on(t, EmoteNose.T_FLICK + 0.05, 5.0, 0.2))          # patrzy, jak leci
	m.chest(Vector3(5.0 * dig + 5.0 * deep + 9.0 * pop - 6.0 * see - 8.0 * flick, -11.0 * dig + 9.0 * see - 9.0 * flick, 7.0 * dig + 3.0 * deep * sin(turn) + 5.0 * wipe))
	m.hips(Vector3(0.035 * dig - 0.02 * see - 0.02 * wipe, -0.018 * deep - 0.03 * pop, 0.02 * pop))
	m.pelvis(Vector3(0, -4.0 * dig, -5.0 * dig + 4.0 * wipe))
	m.belly(0.07 * deep - 0.06 * pop)
	m.puff(0.05 * deep * sin(turn) - 0.11 * pop + 0.04 * see)
	step(m, L, t, 0.35, 2.75, Vector3(-0.06, 0, -0.04), 20.0)
	# Przy grzebaniu noga sama się podnosi na palce.
	m.foot(L, Vector3(-0.06, 0.0, -0.04), -24.0 * deep * (0.5 + 0.5 * sin(turn)), 20.0, on(t, 0.9, 2.4, 0.2))


## Taniec: krok dostawny z pstrykaniem, disco, kręcenie brzuchem, obrót na jednej nodze i finał w rozkroku.
static func _dance(m: WorkerMotion, t: float) -> void:
	var beat: float = t / EmoteDance.BEAT
	var side: float = flip(beat)                              # -1 lewa, 1 prawa
	var bounce: float = sin(PI * fposmod(beat, 1.0))          # w górę między uderzeniami
	var a: float = on(t, 0.0, 2.1, 0.22)
	var b: float = on(t, 1.95, 4.3, 0.3)
	var c: float = smoothstep(3.95, 4.4, t) * (1.0 - smoothstep(5.38, 5.6, t))
	var d: float = on(t, 5.45, 7.1, 0.2)
	var e: float = on(t, 6.95, 8.95, 0.25)
	var q: float = k(t, [[7.78, 1.0], [8.3, -1.0]])            # w ostatnim takcie przeskakuje na drugą stronę
	var hop: float = sin(PI * clampf((t - 7.84) / 0.42, 0.0, 1.0))
	# 1. Krok dostawny: ciężar z nogi na nogę, wolna stopa dostawia czubek, ręce ścierają ladę i pstrykają.
	m.hips(Vector3(0.085 * side, -0.045 + 0.04 * bounce, 0) * a)
	m.pelvis(Vector3(0, 12.0 * side, -7.0 * side) * a)
	m.chest(Vector3(-4.0, -20.0 * side, 12.0 * side) * a)
	m.head(Vector3(4.0 - 8.0 * (1.0 - bounce), 12.0 * side, -9.0 * side) * a)
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		var mine: float = 0.5 + 0.5 * side * s                # 1 = ciężar na tej nodze
		put(m, i, Vector3(s * 0.33 + 0.10 * side, 0.62 + 0.09 * mine + 0.03 * bounce, -0.24), Vector3(0.45 * side, 0.45, -0.7), Vector3(-s * 0.8, -0.3, 0.2), a)
		m.foot(i, Vector3(s * 0.05 - s * 0.05 * (1.0 - mine), 0.035 * bounce * (1.0 - mine), -0.05 * (1.0 - mine)), -26.0 * (1.0 - mine), -s * 14.0, a)
	# 2. Disco: palec w sufit po skosie i w dół przez brzuch, biodro w przeciwną stronę.
	var high: float = 0.5 + 0.5 * side
	m.hips(Vector3(-0.08 * side, -0.035 - 0.035 * (1.0 - high) + 0.02 * bounce, 0) * b)
	m.pelvis(Vector3(0, -12.0 * side, 9.0 * side) * b)
	m.chest(Vector3(lerpf(-11.0, 9.0, high), lerpf(24.0, -17.0, high), 7.0 * side) * b)
	m.head(Vector3(lerpf(-10.0, 15.0, high), lerpf(14.0, -24.0, high), 4.0 * side) * b)
	put(m, R, Vector3(-0.06, 0.55, -0.34).lerp(Vector3(0.45, 1.05, -0.02), high) + Vector3(0.14, 0.05, -0.10) * sin(PI * high), Vector3(-0.6, -0.65, -0.3).slerp(Vector3(0.55, 0.85, -0.1), high).normalized(),
			Vector3(0.1, -0.1, 1.0).lerp(Vector3(-0.3, 0.1, -1.0), high).normalized(), b)
	m.akimbo(L, b)
	m.foot(R, Vector3(0.09, 0, -0.03), 0.0, -22.0, b)
	m.foot(L, Vector3(-0.03, 0, 0.02), 0.0, 22.0 * high, b)
	# 3. Hula z brzuchem, ręce za głową.
	var hula: float = (t - 4.0) * TAU / (EmoteDance.BEAT * 1.5)
	m.hips(Vector3(0.075 * sin(hula), -0.05 + 0.014 * sin(hula * 2.0), 0.06 * cos(hula)) * c)
	m.pelvis(Vector3(13.0 * cos(hula), 0, -11.0 * sin(hula)) * c)
	m.chest(Vector3(-11.0 * cos(hula) + 4.0, 0, 10.0 * sin(hula)) * c)
	m.head(Vector3(6.0 + 3.0 * cos(hula), 9.0 * sin(hula * 0.5), 6.0 * sin(hula + 0.6)) * c)
	# 4. Zamach i obrót na jednej nodze, ręce przy piersi.
	var wind: float = on(t, 5.45, 5.85, 0.16)
	var tuck: float = on(t, 5.75, 7.2, 0.28)
	m.hips(Vector3(0, -0.06 * wind + 0.035 * tuck, 0))
	m.chest(Vector3(-4.0 * wind + 5.0 * tuck, 26.0 * wind, 0))
	m.head(Vector3(4.0 * tuck, 20.0 * wind - 16.0 * tuck, 0))
	m.foot(L, Vector3(0.05, 0.10, -0.03), -25.0, 0.0, tuck)
	m.foot(R, Vector3(-0.06, 0.0, 0.0), -24.0, 0.0, tuck)
	m.spin(TAU * k(t, [[5.5, 0.0], [5.78, -0.06], [6.95, 2.0]]))
	# 5. Finał: rozkrok, palec w niebo, dwa dobicia i ukłon głową.
	var land: float = hit(t, 7.0, 0.5)
	var pump: float = hit(t, 7.5, 0.35) + hit(t, 8.32, 0.45)
	m.hips(Vector3(-0.045 * q, -0.055 - 0.045 * land - 0.045 * pump + 0.10 * hop, -0.03 * pump) * e)
	m.pelvis(Vector3(6.0 * pump, -6.0 * q, 7.0 * q) * e)
	m.chest(Vector3(7.0 - 9.0 * pump, -14.0 * q, 12.0 * q) * e)
	m.head(Vector3(13.0 - 16.0 * pump, -17.0 * q, 3.0 * q) * e)
	m.foot(R, Vector3(0.11, 0.055 * hop, -0.03), -14.0 * hop, -26.0, e)
	m.foot(L, Vector3(-0.11, 0.055 * hop, 0.0), -14.0 * hop, 24.0, e)
	var right: float = e * smoothstep(-0.9, 0.9, q)
	var left: float = e * smoothstep(-0.9, 0.9, -q)
	put(m, R, Vector3(0.45, 1.06 - 0.12 * pump, -0.03), Vector3(0.45, 0.9, -0.1), Vector3(-0.2, 0.1, -1.0), right)
	_left(m, Vector3(0.45, 1.06 - 0.12 * pump, -0.03), Vector3(0.45, 0.9, -0.1), Vector3(-0.2, 0.1, -1.0), left)
	m.akimbo(L, right * (1.0 - left))
	m.akimbo(R, left * (1.0 - right))
	m.belly(0.06 * sin(hula * 2.0) * c + 0.10 * land + 0.07 * pump - 0.06 * hop)
	m.puff(-0.07 * land + 0.05 * hop + 0.03 * bounce * a)
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		put(m, i, Vector3(s * 0.44, 0.97, -0.02), Vector3(-s * 0.45, 0.85, 0.2), Vector3(0, 0.1, -1), c)
		m.foot(i, Vector3(s * 0.065, 0, 0), 0.0, -s * 18.0, c)
		put(m, i, Vector3(s * 0.09, 0.72, -0.33), Vector3(-s * 0.7, 0.55, -0.3), Vector3(0, 0, 1), tuck)
		put(m, i, Vector3(0.10 - s * -0.28, 0.66, -0.26), Vector3(-0.6, 0.1, -0.6), Vector3(0, -1, 0), wind)
		m.curl(i, 0.95 if tuck > 0.4 or wind > 0.4 else (0.25 + 0.6 * smoothstep(0.35, 0.6, fposmod(beat, 1.0)) if a > 0.5 else 0.15))
	m.point(R, maxf(b, right))
	m.point(L, left)


## Cześć: zamach z dołu, szerokie machnięcia nad głową z dłonią do widza, całe ciało kiwa się w drugą stronę, na koniec salut.
static func _wave(m: WorkerMotion, t: float) -> void:
	var dip: float = on(t, 0.0, 0.34, 0.16)
	var w: float = on(t, 0.2, 2.15, 0.22)
	var swing: float = sin((t - 0.42) * 12.5)
	var late: float = sin((t - 0.42) * 12.5 - 0.75)
	m.hand(R, Vector3(0.40, 0.56, -0.12), dip, 0.0, 0.0)
	put(m, R, Vector3(0.435 + 0.055 * swing, 1.035 - 0.02 * absf(swing), -0.06), Vector3(0.18 + 0.5 * late, 1.0, -0.12), Vector3(-0.1, 0.1, -1.0), w)
	# Salut dwoma palcami od daszka.
	var salute: float = on(t, 1.98, 2.72, 0.18)
	put(m, R, k(t, [[2.05, Vector3(0.31, 1.02, -0.10)], [2.28, Vector3(0.31, 1.02, -0.10)], [2.42, Vector3(0.46, 0.98, -0.20), "b"]]),
			k(t, [[2.25, Vector3(-0.45, 0.88, -0.1)], [2.42, Vector3(0.25, 0.8, -0.55), "b"]]), Vector3(-0.1, -0.35, -0.9), salute)
	m.curl(R, 0.04)
	m.akimbo(L, on(t, 0.15, 2.7, 0.3))
	var flick: float = hit(t, 2.36, 0.35)
	m.chest(Vector3(-8.0 * dip + 5.0 * w - 5.0 * flick, 7.0 * dip - 9.0 * w, -9.0 * dip + 12.0 * w - 5.0 * late * w))
	m.head(Vector3(-7.0 * dip + 8.0 * w - 9.0 * flick, -4.0 * w, 6.0 * dip - 7.0 * w + 6.0 * late * w + 6.0 * salute))
	m.hips(Vector3(-0.05 * w - 0.01 * swing * w, -0.045 * dip + 0.022 * w + 0.012 * absf(swing) * w, 0))
	m.pelvis(Vector3(0, 0, -6.0 * w + 2.5 * late * w))
	m.foot(R, Vector3(0.05, 0.0, 0.02), -24.0, -16.0, w)
	m.foot(L, Vector3(0, 0, 0), -15.0 * maxf(0.0, swing), 0.0, w)      # podskakuje na palcach
	m.belly(0.09 * dip - 0.03 * w)
	m.puff(-0.06 * dip + 0.06 * hit(t, 0.42, 0.5) - 0.03 * flick)
