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


## Wartość z kluczy [[czas, wartość], ...] - łagodnie między nimi, na końcach stoi.
static func k(t: float, keys: Array) -> Variant:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(keys.size() - 1):
		var b: float = keys[i + 1][0]
		if t < b:
			return lerp(keys[i][1], keys[i + 1][1], smoothstep(float(keys[i][0]), b, t))
	return keys[keys.size() - 1][1]


## Trwa od a do b (z miękkimi brzegami `soft`).
static func on(t: float, a: float, b: float, soft: float = 0.25) -> float:
	return smoothstep(a, a + soft, t) * (1.0 - smoothstep(b - soft, b, t))


static func _smoke(m: WorkerMotion, t: float) -> void:
	var S := EmoteSmoke
	var away := Vector3(0.31, 0.80, -0.30)
	var lips := MOUTH + Vector3(0.05, -0.02, -0.06)
	var at: Vector3 = k(t, [[0.15, BIB], [S.T_CIG_OUT, BIB], [S.T_TO_LIPS - 0.1, lips], [S.T_TO_LIPS + 0.1, lips], [1.7, POCKET], [1.95, POCKET],
			[2.45, lips + Vector3(0.05, -0.05, -0.06)], [S.T_FLAME_OFF, lips + Vector3(0.05, -0.05, -0.06)], [S.T_LIGHTER_IN, POCKET],
			[S.T_TAKE - 0.1, lips], [S.T_DRAG1_END, lips], [S.T_DRAG1_END + 0.4, away], [S.T_DRAG2 - 0.45, away], [S.T_DRAG2 - 0.05, lips],
			[S.T_DRAG2_END, lips], [8.3, Vector3(0.24, 0.80, -0.30)], [S.T_FLICK, Vector3(0.18, 0.86, -0.52)], [9.0, Vector3(0.2, 0.8, -0.48)]])
	var near: float = maxf(on(t, 0.8, 1.5), maxf(on(t, 2.1, 3.8), maxf(on(t, 4.2, 5.6), on(t, 7.0, 8.1))))
	m.hand(R, at, on(t, 0.0, 9.6, 0.4), near, 1.0)
	m.curl(R, 0.42 if t < 1.7 or t > 4.2 else 0.85)
	m.hand(L, MOUTH + Vector3(-0.09, 0.0, -0.09), on(t, 2.2, 3.85, 0.35), 1.0, 1.0)
	m.curl(L, 0.35)
	var drag: float = maxf(on(t, S.T_TAKE, S.T_DRAG1_END + 0.2), on(t, S.T_DRAG2 - 0.1, S.T_DRAG2_END + 0.2))
	var blow: float = on(t, S.T_EXHALE - 0.15, S.T_PUFF + 0.35)
	m.chest(Vector3(7.0 * drag + 9.0 * blow - 5.0 * on(t, S.T_NOSE, 8.6), -6.0 * near, 0))
	m.head(Vector3(-12.0 * on(t, 2.2, 3.8) + 4.0 * drag + 17.0 * blow - 9.0 * on(t, S.T_NOSE - 0.1, 8.6), 5.0 * blow, 0))
	m.hips(Vector3(-0.02 * on(t, 4.0, 9.0, 0.8), -0.01 * drag, 0.02 * blow))


static func _beer(m: WorkerMotion, t: float) -> void:
	var B := EmoteBeer
	var can := MOUTH + Vector3(0.0, 0.0, -0.10)
	var front := Vector3(0.10, 0.79, -0.43)
	var hold := Vector3(0.27, 0.78, -0.36)
	var bonk := Vector3(0.20, 1.17, -0.13)
	var at: Vector3 = k(t, [[0.1, BIB], [B.T_CAN_OUT, BIB], [1.05, front], [B.T_DRINK - 0.4, front], [B.T_DRINK, can], [B.T_DRINK_END, can],
			[B.T_DRINK_END + 0.35, hold], [6.95, hold], [7.22, Vector3(0.42, 1.06, -0.20)], [B.T_CRUSH - 0.03, bonk], [B.T_CRUSH + 0.18, bonk],
			[7.98, Vector3(0.14, 0.88, -0.43)], [8.22, Vector3(0.14, 0.88, -0.43)], [B.T_TOSS - 0.22, Vector3(0.24, 0.62, -0.38)],
			[B.T_TOSS + 0.04, Vector3(0.30, 1.13, 0.0)], [9.0, Vector3(0.30, 1.05, -0.05)]])
	var near: float = maxf(on(t, 1.9, 4.95, 0.35), on(t, 7.05, 7.85, 0.3))
	m.hand(R, at, on(t, 0.0, 9.6, 0.45), near, 1.0)
	m.curl(R, 0.5 if t < B.T_TOSS else 0.0)
	m.hand(L, k(t, [[1.0, Vector3(-0.04, 0.88, -0.40)], [B.T_OPEN - 0.05, Vector3(0.02, 0.89, -0.42)], [B.T_OPEN + 0.08, Vector3(0.0, 0.96, -0.38)]]),
			on(t, 0.75, 1.95, 0.3), 0.0, 1.0)
	# Ocieranie wąsa przedramieniem.
	var wipe: float = smoothstep(B.T_WIPE, B.T_WIPE_END, t)
	m.hand(L, Vector3(lerpf(0.20, -0.20, wipe), 0.98, -0.33), on(t, 5.95, 7.05, 0.3), 1.0, 0.0)
	m.curl(L, 0.75)
	var drink: float = on(t, B.T_DRINK - 0.15, B.T_DRINK_END + 0.1, 0.35)
	var down: float = smoothstep(B.T_DRINK, B.T_DRINK_END, t)
	var gulp: float = 0.0
	for g: float in B.T_GULPS:
		gulp += on(t, g - 0.08, g + 0.28, 0.12)
	var load_up: float = on(t, 5.2, B.T_BURP + 0.05, 0.2)
	var burp: float = on(t, B.T_BURP, B.T_BURP + 0.75, 0.14)
	var hit: float = on(t, B.T_CRUSH - 0.03, B.T_CRUSH + 0.35, 0.08)
	m.chest(Vector3(drink * (5.0 + 6.0 * down) - 7.0 * load_up + 8.0 * burp, 0, -3.0 * hit))
	m.head(Vector3(drink * (10.0 + 17.0 * down) + gulp * 4.0 - 13.0 * load_up + 13.0 * burp + sin(t * 70.0) * 1.8 * burp, 0,
			-9.0 * on(t, 7.1, B.T_CRUSH, 0.2) + 12.0 * hit))
	m.head(Vector3(-10.0, -8.0, 0) * on(t, 7.75, 8.35))
	m.hips(Vector3(0, -0.012 * gulp - 0.02 * load_up, 0.02 * drink))


static func _pee(m: WorkerMotion, t: float) -> void:
	var w: float = on(t, 0.1, 6.8, 0.6)
	var going: float = on(t, EmotePee.T_START - 0.2, EmotePee.T_STOP + 0.1, 0.5)
	var shake: float = on(t, EmotePee.T_STOP + 0.15, EmotePee.T_STOP + 0.8, 0.12)
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		m.hand(i, Vector3(s * 0.135, 0.45 + 0.03 * on(t, 5.95, 6.4, 0.15), -0.25), w, 0.0, 0.0)
		m.aim_hand(i, Vector3(-s * 0.8, -0.5, -0.35), w)
		m.curl(i, 0.7)
		m.foot(i, Vector3(s * 0.06, 0, -0.02), 0.0, s * -14.0, on(t, 0.2, 6.5, 0.4))
	m.hips(Vector3(sin(t * 1.7) * 0.012 * going, absf(sin(t * 24.0)) * 0.014 * shake - 0.015 * w, -0.05 * going))
	m.chest(Vector3(9.0 * going, sin(t * 1.7) * 3.0 * going, 0))
	m.head(Vector3(12.0 * on(t, 1.3, 3.1) - 20.0 * maxf(on(t, 0.3, 1.3), maxf(on(t, 3.1, 3.9), on(t, 4.9, 6.5))), 26.0 * on(t, 3.9, 4.9),
			7.0 * sin(t * 2.6) * on(t, 1.3, 3.1)))


static func _nap(m: WorkerMotion, t: float) -> void:
	# Siada, kładzie się na plecach, ręce pod głowę, noga na nogę; budzi się nagle.
	var down: float = k(t, [[0.05, 0.0], [0.95, 0.45], [1.3, 0.45], [2.0, 1.0], [9.3, 1.0], [9.7, 0.62], [10.0, 0.5], [10.8, 0.0]])
	var sat: float = smoothstep(0.0, 0.42, down)
	var lay: float = smoothstep(0.45, 1.0, down)
	var snore: float = sin((t - 2.0) * TAU / EmoteNap.BREATH) * lay
	m.hips(Vector3(0, -0.215 * sat - 0.0 * lay, 0.16 * sat))
	m.pelvis(Vector3(16.0 * sat * (1.0 - lay) + 82.0 * lay, 0, 0))
	m.chest(Vector3(-22.0 * sat * (1.0 - lay) + 3.0 * snore * lay, 0, 0))
	m.head(Vector3(-16.0 * lay + 6.0 * snore, 0, 7.0 * lay))
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		m.hand(i, Vector3(s * 0.25, 0.10, 0.36), on(t, 0.3, 2.9, 0.6) + on(t, 8.8, 10.9, 0.7), 0.0, 0.0)
		m.hand(i, Vector3(s * 0.30, 0.17, 0.72), on(t, 1.5, 10.1, 1.0), 0.0, 0.0)
		m.aim_hand(i, Vector3(-s * 0.9, -0.15, 0.35), on(t, 1.5, 10.1, 1.0))
		m.curl(i, 0.25)
	m.foot(L, Vector3(0.02, 0, -0.12), 0.0, 0.0, sat)
	m.foot(R, Vector3(0.0, 0, -0.14), 0.0, 0.0, sat * (1.0 - on(t, 2.2, 9.35, 0.5)))
	m.foot(R, Vector3(-0.17, 0.20 + 0.012 * sin(t * 5.0), -0.20), 42.0 + 7.0 * sin(t * 5.0), 0.0, on(t, 2.2, 9.35, 0.5))


static func _boss(m: WorkerMotion, t: float) -> void:
	m.akimbo(L, on(t, 0.1, 4.75, 0.35))
	var blow: float = on(t, EmoteBoss.T_WHISTLE, EmoteBoss.T_WHISTLE + 0.75, 0.1)
	m.hand(R, MOUTH + Vector3(0.05, -0.02, -0.05), on(t, 0.1, 1.55, 0.3), 1.0, 1.0)
	var there: float = on(t, 1.55, 2.5, 0.22)
	var here: float = on(t, 2.45, 3.4, 0.22)
	var wag: float = on(t, 3.35, 4.7, 0.25)
	m.hand(R, Vector3(0.52, 0.90, -0.28), there, 0.0, 0.0)
	m.hand(R, Vector3(-0.16, 0.88, -0.48), here, 0.0, 0.0)
	m.hand(R, Vector3(0.29 + 0.07 * sin((t - 3.4) * 15.0), 0.98, -0.34), wag, 0.0, 0.0)
	m.point(R, maxf(there, maxf(here, wag)))
	m.wrist(R, 40.0, maxf(there, maxf(here, wag)))
	m.curl(L, 0.55)
	var claps: float = on(t, 4.75, 6.1, 0.25)
	if claps > 0.0:
		var gap: float = 1.0
		for c: float in EmoteBoss.T_CLAPS:
			gap = minf(gap, clampf(absf(t - c) / 0.13, 0.0, 1.0))
		for i in 2:
			m.hand(i, Vector3((-1.0 if i == L else 1.0) * (0.10 + 0.11 * gap), 0.76, -0.38), claps, 0.0, 0.0)
			m.curl(i, 0.0)
			m.aim_hand(i, Vector3(0.45 if i == L else -0.45, 0.35, -0.8), claps)
	m.chest(Vector3(6.0 * on(t, 0.2, 4.7) + 4.0 * blow, -20.0 * there + 18.0 * here, 0))
	m.head(Vector3(5.0 * on(t, 1.4, 4.7) + 5.0 * blow - 4.0 * claps, -24.0 * there + 26.0 * here, 4.0 * sin((t - 3.4) * 7.5) * wag))
	m.hips(Vector3(0, 0.012 * blow - 0.012 * claps * absf(sin(t * 12.0)), 0))


static func _fart(m: WorkerMotion, t: float) -> void:
	var look: float = on(t, 0.0, 0.55, 0.2) - on(t, 0.45, 1.05, 0.2)
	var strain: float = on(t, 0.95, EmoteFart.T_BLAST + 0.05, 0.3)
	var lift: float = on(t, 0.95, EmoteFart.T_BLAST + EmoteFart.LASTS + 0.15, 0.3)
	var blast: float = on(t, EmoteFart.T_BLAST, EmoteFart.T_BLAST + EmoteFart.LASTS, 0.06)
	var jitter: float = sin(t * 75.0) * (0.35 * strain + blast)
	m.head(Vector3(-8.0 * strain + 9.0 * blast, 34.0 * look, 9.0 * lift + jitter * 1.5))
	m.hips(Vector3(-0.055 * lift, -0.02 * lift + jitter * 0.004, -0.045 * blast))
	m.pelvis(Vector3(-9.0 * lift, 0, 11.0 * lift))
	m.chest(Vector3(-9.0 * lift, -7.0 * lift, 2.0 * lift + jitter))
	m.foot(R, Vector3(0.10, 0.13 + jitter * 0.008, -0.02), -14.0, 0.0, lift)
	m.akimbo(R, lift)
	m.hand(L, Vector3(-0.27, 0.62, -0.26), lift, 0.0, 0.0)
	m.curl(L, 0.9 if strain > 0.2 else 0.3)
	# Odgania sprzed nosa i udaje, że to nie on.
	var fan: float = on(t, 2.95, 4.55, 0.3)
	m.hand(L, MOUTH + Vector3(-0.10 + 0.10 * sin(t * 19.0), 0.05, -0.17), fan, 0.4, 0.0)
	m.hand(R, Vector3(0.12, 0.58, -0.27), fan, 0.0, 0.0)
	m.chest(Vector3(6.0, -8.0, 0) * fan)
	m.head(Vector3(7.0, -26.0, 0) * fan)


static func _cash(m: WorkerMotion, t: float) -> void:
	var look: float = on(t, 0.05, 0.6, 0.2) - on(t, 0.5, 1.15, 0.2)
	m.head(Vector3(-4.0 * absf(look), 40.0 * look, 0))
	m.chest(Vector3(-7.0 * on(t, 0.1, 6.0, 0.5), 9.0 * look, 0))
	var give: float = on(t, 4.55, 5.65, 0.25)
	m.hand(L, k(t, [[1.0, Vector3(-0.27, 0.42, -0.06)], [1.25, Vector3(-0.27, 0.42, -0.06)], [1.7, Vector3(-0.07, 0.72, -0.40)], [3.4, Vector3(-0.07, 0.72, -0.40)], [3.7, Vector3(-0.09, 0.62, -0.40)], [4.5, Vector3(-0.09, 0.62, -0.40)],
			[4.85, Vector3(-0.05, 0.80, -0.56)], [5.6, Vector3(-0.05, 0.80, -0.56)], [6.1, Vector3(-0.27, 0.42, -0.06)]]), on(t, 0.9, 6.5, 0.35), 0.0, 0.0)
	m.curl(L, 0.6)
	var count: float = on(t, EmoteCash.T_COUNT, EmoteCash.T_COUNT_END, 0.2)
	var flick: float = fposmod(t * EmoteCash.RATE, 1.0)
	m.hand(R, Vector3(0.05 + 0.10 * flick, 0.84 + 0.05 * sin(flick * PI), -0.50), count, 0.0, 0.0)
	var psst: float = on(t, 3.5, 4.55, 0.25)
	m.hand(R, MOUTH + Vector3(0.10, -0.05, -0.10), psst, 1.0, 0.0)
	m.point(R, psst)
	m.curl(R, 0.4)
	m.akimbo(R, on(t, 4.6, 6.2, 0.35))
	m.head(Vector3(-15.0 * count, 6.0 * count + 14.0 * psst, 8.0 * psst))
	m.head(Vector3(-7.0 * absf(sin((t - 4.8) * 7.0)) * give, 0, 5.0 * give))
	m.hips(Vector3(0, -0.02 * on(t, 0.1, 6.0, 0.5), -0.03 * give))


static func _nose(m: WorkerMotion, t: float) -> void:
	var dig: float = on(t, 0.25, EmoteNose.T_OUT + 0.1, 0.3)
	var twist := Vector3(cos(t * 9.0) * 0.012, sin(t * 9.0) * 0.014, 0)
	m.hand(R, NOSE + Vector3(0.115, -0.085, -0.055) + twist, dig, 1.0, 0.0)
	var show_it: float = on(t, EmoteNose.T_OUT, EmoteNose.T_FLICK + 0.3, 0.25)
	var roll: float = on(t, 3.35, EmoteNose.T_FLICK, 0.2)
	m.hand(R, Vector3(0.10, 0.90, -0.42) + Vector3(sin(t * 22.0) * 0.008, 0, 0) * roll, show_it, 0.0, 0.0)
	m.hand(R, Vector3(0.16, 0.90, -0.56), on(t, EmoteNose.T_FLICK - 0.16, EmoteNose.T_FLICK + 0.6, 0.2), 0.0, 0.0)
	m.hand(R, Vector3(0.27, 0.42 + 0.05 * sin(t * 12.0), -0.08), on(t, EmoteNose.T_FLICK + 0.3, 5.7, 0.3), 0.0, 0.0)
	m.point(R, maxf(dig, show_it * (1.0 - roll)))
	m.curl(R, 0.6)
	m.akimbo(L, on(t, 0.3, 4.4, 0.4))
	m.head(Vector3(9.0, 0, 0) * dig + Vector3(-1.0, 9.0 * cos(t * 9.0), 11.0 + 4.0 * sin(t * 9.0)) * dig * 0.7)
	m.head(Vector3(-15.0, -7.0, -6.0) * show_it)
	m.chest(Vector3(3.0, 0, 0) * dig)


static func _dance(m: WorkerMotion, t: float) -> void:
	var beat: float = t / EmoteDance.BEAT
	var w: float = on(t, 0.0, 8.9, 0.4)
	var side: float = sin(beat * PI)                      # raz w lewo, raz w prawo
	var bob: float = absf(cos(beat * PI))                 # w dół na każde uderzenie
	m.hips(Vector3(0.055 * side, -0.05 * bob, 0) * w)
	m.pelvis(Vector3(0, 10.0 * side, -8.0 * side) * w)
	m.chest(Vector3(4.0, -16.0 * side, 9.0 * side) * w)
	m.head(Vector3(-7.0 * bob + 3.0, 10.0 * side, 6.0 * side) * w)
	# 1. pięści w górę na zmianę, 2. disco: palec w sufit i w podłogę, 3. obrót, 4. finał z rękami w górze
	var pump: float = on(t, 0.0, 3.1, 0.25)
	var disco: float = on(t, 2.95, 5.6, 0.25)
	var turn: float = on(t, 5.45, 7.3, 0.25)
	var end: float = on(t, 7.15, 8.9, 0.25)
	for i in 2:
		var s: float = -1.0 if i == L else 1.0
		var up: float = 0.5 + 0.5 * side * s
		m.hand(i, Vector3(s * 0.24, 0.72 + 0.34 * up, -0.34), pump, 0.0, 0.0)
		m.hand(i, Vector3(s * 0.34, 0.62, -0.26), turn, 0.0, 0.0)
		m.hand(i, Vector3(s * (0.36 + 0.05 * side * s), 1.06 + 0.05 * bob, -0.17), end, 0.0, 0.0)
		m.wrist(i, 45.0, maxf(pump, maxf(turn, end)))
		m.curl(i, 0.95 if pump > 0.5 or turn > 0.5 else 0.05)
		var lift: float = maxf(-side * s, 0.0)
		m.foot(i, Vector3(s * 0.03, 0.06 * lift, -0.02 * lift), 0.0, s * -8.0, w)
	var high: float = smoothstep(-0.95, 0.95, side)
	m.hand(R, Vector3(-0.12, 0.44, -0.30).lerp(Vector3(0.42, 1.14, -0.16), high), disco, 0.0, 0.0)
	m.point(R, disco)
	m.wrist(R, 45.0, disco)
	m.akimbo(L, disco)
	m.spin(TAU * smoothstep(5.55, 7.15, t))


static func _wave(m: WorkerMotion, t: float) -> void:
	var w: float = on(t, 0.05, 2.7, 0.35)
	m.hand(R, Vector3(0.38 + 0.07 * sin(t * 13.0), 1.04, -0.18), w, 0.0, 0.0)
	m.curl(R, 0.0)
	m.wrist(R, 45.0, w)
	m.akimbo(L, w)
	m.head(Vector3(5.0, 0, 8.0 + 3.0 * sin(t * 6.5)) * w)
	m.chest(Vector3(3.0, 0, 5.0) * w)
	m.hips(Vector3(-0.025, 0.010 * absf(sin(t * 6.5)), 0) * w)
