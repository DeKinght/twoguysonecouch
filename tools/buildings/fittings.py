"""Instalacje i urządzenia na ścianach budynków, wzorowane na detalach siedziby.

Zasada: nic nie urywa się w połowie ściany. Rura albo kabel zaczyna się w ziemi lub urządzeniu,
a kończy w innym urządzeniu, nad dachem albo w kołnierzu przepustu w ścianie (flange).
Skrzynki mają fazowane krawędzie, wpuszczone drzwiczki, zawiasy, zamek, dławiki i naklejkę z atlasu labels.png.
Współrzędne na ścianie: (u, v, d) = w bok, w górę, od lica ściany.
"""
import contextlib
import math

import numpy as np

LABELS = ["voltage", "gas", "meter", "hydrant", "plate", "cooling", "cctv", "dave", "gauge", "waste", "couch", "alarm", "clear", "wires", "barcode", "nofun"]
L, D = "metal_light", "metal_dark"
TAU = math.tau


def V(*a):
    return np.array(a, float)


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


# --- bryły ---
def rb(f, u0, u1, v0, v1, d0, d1, slot, b=.012, back=False):
    """Skrzynka z miękkimi krawędziami."""
    f.used.append((u0, u1, v0, v1, d1))
    c = [[[f.P(u, v, d) for d in (d0, d1)] for v in (v0, v1)] for u in (u0, u1)]
    if b < getattr(f.g, "bevel_min", .006):      # drobiazgi: fazy i tak nie widać
        f.g.hexa(c, slot, "d", () if back else ("z0",))
    else:
        f.g.soft_hexa(c, slot, "d", () if back else ("z0",), 0.0, b)


def lathe(g, o, axis, prof, slot, n=14):
    """Bryła obrotowa: prof = [(promień, wysokość wzdłuż osi)...]; ścianki gładkie dookoła."""
    o, w = np.asarray(o, float), unit(np.asarray(axis, float))
    s = unit(np.cross(w, V(0, 1, 0) if abs(w[1]) < .9 else V(1, 0, 0)))
    t = np.cross(w, s)
    dirs = [s * math.cos(TAU * i / n) + t * math.sin(TAU * i / n) for i in range(n + 1)]
    for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
        k = math.hypot(r1 - r0, h1 - h0)
        if k < 1e-6:
            continue
        nr, nh = (h1 - h0) / k, -(r1 - r0) / k
        for i in range(n):
            a, b = dirs[i], dirs[i + 1]
            na, nb = a * nr + w * nh, b * nr + w * nh
            q, m = [o + a * r0 + w * h0, o + b * r0 + w * h0, o + b * r1 + w * h1, o + a * r1 + w * h1], [na, nb, nb, na]
            if r0 < 1e-6:
                q, m = [q[0], q[2], q[3]], [m[0], m[2], m[3]]
            elif r1 < 1e-6:
                q, m = q[:3], m[:3]
            g.poly(q, slot, na + nb, "d", normals=m)


def sweep(g, pts, r, slot, n=8, bend=None):
    """Rura po łamanej z zaokrąglonymi kolanami."""
    n = min(n, 5 if r < .013 else 6 if r < .025 else n)
    P = [np.asarray(p, float) for p in pts]
    bend = bend or r * 3
    Q = [P[0]]
    for a, p, b in zip(P, P[1:], P[2:]):
        e, h = a - p, b - p
        k = min(bend, np.linalg.norm(e) * .48, np.linalg.norm(h) * .48)
        e, h = p + unit(e) * k, p + unit(h) * k
        for t in ((0, .5, 1) if r < .04 else (0, .25, .5, .75, 1)):
            Q.append(e * (1 - t) ** 2 + p * 2 * t * (1 - t) + h * t * t)
    Q.append(P[-1])
    T = [unit(Q[min(i + 1, len(Q) - 1)] - Q[max(i - 1, 0)]) for i in range(len(Q))]
    s = unit(np.cross(T[0], V(0, 1, 0) if abs(T[0][1]) < .9 else V(1, 0, 0)))
    R = []
    for q, t in zip(Q, T):
        s = unit(s - t * np.dot(s, t))
        w = np.cross(t, s)
        N = [s * math.cos(TAU * i / n) + w * math.sin(TAU * i / n) for i in range(n)]
        R.append((q, N))
    for (p, A), (q, B) in zip(R, R[1:]):
        for i in range(n):
            j = (i + 1) % n
            g.poly([p + A[i] * r, p + A[j] * r, q + B[j] * r, q + B[i] * r], slot, A[i] + A[j], "d", normals=[A[i], A[j], B[j], B[i]])
    for (q, N), t in ((R[0], -T[0]), (R[-1], T[-1])):
        g.poly([q + a * r for a in N], slot, t, "d")


def tube(f, pts, r, slot, step=.9, n=8, bend=None):
    """Rura na ścianie: kolana i obejmy przykręcone do muru na prostych odcinkach."""
    sweep(f.g, [f.P(*p) for p in pts], r, slot, n, bend)
    for a, b in zip(pts, pts[1:]):
        f.used.append((min(a[0], b[0]) - r, max(a[0], b[0]) + r, min(a[1], b[1]), max(a[1], b[1]), max(a[2], b[2]) + r))
        k = math.hypot(b[0] - a[0], b[1] - a[1])
        if k < .45 or abs(a[2] - b[2]) > .01 or a[2] > .5:
            continue
        m = max(1, round(k / step))
        for i in range(m):
            t = (i + .5) / m
            u, v = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            e, w = (r + .006, .011) if abs(b[1] - a[1]) > abs(b[0] - a[0]) else (.011, r + .006)
            rb(f, u - e, u + e, v - w, v + w, 0, a[2] + r + .006, L, .004)
            x, y = (r + .03, .011) if e > w or r + .006 == e else (.011, r + .03)
            rb(f, u - x, u + x, v - y, v + y, 0, .006, L, .002)


def flange(f, u, v, r, slot=L):
    """Kołnierz: tu rura wchodzi w ścianę."""
    lathe(f.g, f.P(u, v, 0), f.n, [(r * 2.1, 0), (r * 2.1, .008), (r * 1.5, .014), (r * 1.4, .035), (0, .035)], slot, 14)
    for i in range(4):
        a = TAU * (i + .5) / 4
        bolt(f, u + math.cos(a) * r * 1.8, v + math.sin(a) * r * 1.8, .008, .006)


def sleeve(f, u, d, r, slot="black"):
    """Tuleja przy ziemi."""
    lathe(f.g, f.P(u, 0, d), V(0, 1, 0), [(r * 1.7, 0), (r * 1.7, .10), (r * 1.35, .13), (r, .13)], slot, 10)


def bolt(f, u, v, d, r=.009, slot=L):
    lathe(f.g, f.P(u, v, d), f.n, [(r, 0), (r * .8, r * .8), (0, r * .8)], slot, 5)


def label(f, u, v, w, h, d, name):
    """Naklejka z atlasu na wysokości d nad ścianą."""
    f.quad(u - w / 2, u + w / 2, v - h / 2, v + h / 2, d, "label", "d", (LABELS.index(name) + .5) / 16)


def slats(f, u0, u1, v0, v1, d, n, slot=D):
    """Przetłoczone szczeliny wentylacyjne: ciemny otwór i daszek nad każdym."""
    k = (v1 - v0) / n
    for i in range(n):
        v = v0 + k * i
        f.quad(u0, u1, v + k * .12, v + k * .62, d + .001, "black", "d")
        f.g.poly([f.P(u0, v + k * .78, d), f.P(u1, v + k * .78, d), f.P(u1, v + k * .42, d + .012), f.P(u0, v + k * .42, d + .012)], slot, f.n + V(0, 1, 0), "d")


def door(f, u0, u1, v0, v1, d, slot, lock=1):
    """Wpuszczone drzwiczki: szczelina dookoła, zawiasy, zamek z klamką."""
    f.quad(u0, u1, v0, v1, d + .001, "black", "d")
    rb(f, u0 + .007, u1 - .007, v0 + .007, v1 - .007, d, d + .014, slot, .006)
    h = u0 + .012 if lock > 0 else u1 - .012
    for v in ((v0 * 4 + v1) / 5, (v0 + v1 * 4) / 5):
        lathe(f.g, f.P(h, v - .035, d + .014), V(0, 1, 0), [(0, 0), (.010, 0), (.010, .07), (0, .07)], L, 7)
    k, m = (u1 - .05 if lock > 0 else u0 + .05), (v0 + v1) / 2
    lathe(f.g, f.P(k, m, d + .014), f.n, [(.022, 0), (.022, .008), (.016, .014), (0, .014)], L, 12)
    rb(f, k - .006, k + .006, m - .045, m + .012, d + .026, d + .036, D, .003, True)


def cabinet(f, u, v, w, h, d, slot, name=None, vents=0, glands=2, roof=True):
    """Skrzynka: korpus, daszek z kapinosem, drzwiczki, szczeliny, naklejka i dławiki od spodu."""
    a, b = u - w / 2, u + w / 2
    rb(f, a, b, v, v + h, 0, d, slot, .014)
    if roof:
        c = [[[f.P(x, v + h + (.0 if y == 0 else .02) + (.022 if z == 0 else 0), z) for z in (0, d + .035)] for y in (0, 1)] for x in (a - .022, b + .022)]
        f.g.soft_hexa(c, slot, "d", ("z0",), 0.0, .005)
    m = .032
    door(f, a + m, b - m, v + m, v + h - m, d, slot)
    e = d + .0145
    if vents:
        for q in (v + h - m - .035 - vents * .028,):
            slats(f, u - w * .24, u + w * .24, q, q + vents * .028, e, vents, slot)
    if name:
        s = min(w * .5, h * .36)
        label(f, u - w * .04, v + h * (.40 if vents else .62), s, s, e + .0012, name)
    for i in range(glands):
        x = u + (i - (glands - 1) / 2) * .09
        lathe(f.g, f.P(x, v, d * .5), V(0, -1, 0), [(.024, 0), (.024, .015), (.017, .02), (.017, .035), (0, .035)], D, 8)


def fan(f, u, v, d, R, blades=5):
    """Wentylator w zagłębieniu, z łopatkami i osłoną z drutu."""
    g = f.g
    lathe(g, f.P(u, v, d), f.n, [(R + .025, 0), (R + .02, .014), (R, .014), (R * .97, .002)], L, 20)
    g.poly([f.P(u + math.cos(TAU * i / 20) * R, v + math.sin(TAU * i / 20) * R, d + .002) for i in range(20)], "black", f.n, "d")
    for i in range(blades):
        a = TAU * i / blades + u
        p = lambda r, t, z: f.P(u + math.cos(t) * r, v + math.sin(t) * r, d + z)
        g.poly([p(R * .2, a, .004), p(R * .9, a - .12, .004), p(R * .94, a + .55, .011), p(R * .22, a + .8, .011)], D, f.n, "d")
    lathe(g, f.P(u, v, d), f.n, [(R * .24, 0), (R * .22, .014), (0, .016)], L, 10)
    for k in (.36, .62, .86):
        lathe(g, f.P(u, v, d + .018), f.n, [(R * k - .004, 0), (R * k, .006), (R * k + .004, 0)], L, 16)
    for i in range(4):
        a = math.pi * i / 4
        g.beam(f.P(u + math.cos(a) * R, v + math.sin(a) * R, d + .02), f.P(u - math.cos(a) * R, v - math.sin(a) * R, d + .02), .007, L)


def handle(f, u, v, d, w=.12):
    sweep(f.g, [f.P(u - w / 2, v, d), f.P(u - w / 2, v, d + .035), f.P(u + w / 2, v, d + .035), f.P(u + w / 2, v, d)], .007, D, 6, .015)


# --- zestawy ---
def lamp(f, u, v):
    """Lampa na łuku; puszka przy ścianie, żarówka pod kloszem."""
    rb(f, u - .055, u + .055, v - .07, v + .07, 0, .05, D, .01)
    sweep(f.g, [f.P(u, v, .05), f.P(u, v + .16, .16), f.P(u, v + .14, .34), f.P(u, v + .03, .34)], .012, D, 7, .09)
    lathe(f.g, f.P(u, v + .05, .34), V(0, -1, 0), [(0, 0), (.035, .0), (.045, .05), (.15, .12), (.155, .135), (.14, .13)], D, 16)
    lathe(f.g, f.P(u, v - .06, .34), V(0, -1, 0), [(.05, 0), (.052, .05), (.03, .085), (0, .09)], "lamp", 10)


def power(f, u, v=.95, light=True):
    """Kabel z ziemi, licznik, puszka i lampa nad nią; odejście wchodzi w ścianę."""
    w, h, d = .46, .62, .19
    tube(f, [(u - .045, 0, d / 2), (u - .045, v - .03, d / 2)], .024, D)
    sleeve(f, u - .045, d / 2, .026)
    cabinet(f, u, v, w, h, d, L, "voltage", 0)
    label(f, u - .02, v + .17, .14, .14, d + .0157, "meter")
    t = v + h
    lathe(f.g, f.P(u - .1, t + .015, .06), V(0, 1, 0), [(.024, 0), (.024, .025), (.016, .035)], D, 8)
    tube(f, [(u - .1, t + .03, .06), (u - .1, t + .30, .06), (u - .1, t + .30, 0)], .015, L, bend=.05)
    flange(f, u - .1, t + .30, .018)
    if light:
        q = 2.62
        lathe(f.g, f.P(u + .1, t + .015, .035), V(0, 1, 0), [(.022, 0), (.022, .025), (.014, .035)], D, 8)
        tube(f, [(u + .1, t + .03, .035), (u + .1, q, .035)], .012, L)
        rb(f, u + .04, u + .16, q, q + .12, 0, .06, L, .01)
        for x in (.055, .145):
            bolt(f, u + x, q + .015, .06, .006)
            bolt(f, u + x, q + .105, .06, .006)
        tube(f, [(u + .1, q + .11, .035), (u + .1, q + .24, .035)], .012, L)
        lamp(f, u + .1, q + .30)


def gas(f, u, v=.5):
    """Skrzynka gazowa: rura z ziemi, zawór i wejście do domu."""
    w, h, d = .52, .52, .23
    tube(f, [(u - .12, 0, d / 2), (u - .12, v - .02, d / 2)], .026, "yellow")
    sleeve(f, u - .12, d / 2, .03)
    cabinet(f, u, v, w, h, d, "yellow", "gas", 3, 0)
    t = v + h
    tube(f, [(u + .12, t + .01, .09), (u + .12, t + .42, .09), (u + .12, t + .42, 0)], .02, "yellow", bend=.06)
    flange(f, u + .12, t + .42, .024, "yellow")
    lathe(f.g, f.P(u + .12, t + .14, .09), V(0, 1, 0), [(0, 0), (.034, 0), (.034, .02), (.028, .03), (.028, .06), (.034, .07), (.034, .09), (0, .09)], L, 10)
    rb(f, u + .105, u + .24, t + .177, t + .193, .128, .138, "red", .004, True)
    bolt(f, u + .12, t + .185, .115, .012)


def ac(f, u, v):
    """Klimatyzator: agregat na wspornikach, dwie otulone rurki i skroplina do przepustu w ścianie."""
    w, h, d0, d1 = .84, .58, .10, .40
    a, b = u - w / 2, u + w / 2
    rb(f, a, b, v, v + h, d0, d1, L, .02, True)
    rb(f, a - .008, b + .008, v + h - .01, v + h + .018, d0 - .008, d1 + .012, L, .008, True)
    f.quad(b - .235, b - .231, v + .02, v + h - .02, d1 + .001, "black", "d")
    fan(f, u - .13, v + h / 2 - .005, d1, .225)
    slats(f, b - .20, b - .05, v + .07, v + .29, d1, 6, L)
    label(f, b - .125, v + .43, .13, .13, d1 + .002, "cooling")
    for x in (a + .1, b - .1):
        rb(f, x - .02, x + .02, v - .32, v + .02, 0, .02, D, .005)
        rb(f, x - .016, x + .016, v - .035, v - .005, 0, d1 + .02, D, .005)
        f.g.beam(f.P(x, v - .30, .02), f.P(x, v - .03, d1 - .08), .022, D)
        for q in (v - .29, v - .10):
            bolt(f, x, q, .02, .009)
        for z in (.15, .34):
            lathe(f.g, f.P(x, v - .006, z), V(0, 1, 0), [(.025, 0), (.025, .012)], "black", 8)
    rb(f, b - .01, b + .035, v + .05, v + .26, .16, .30, L, .01, True)     # osłona zaworów
    x = b + .13
    for i, (q, r, s) in enumerate(((.09, .013, "white"), (.17, .019, "white"))):
        z = .20 + i * .05
        lathe(f.g, f.P(b + .03, v + q, z), f.u, [(.016, 0), (.016, .025)], "copper", 8)
        sweep(f.g, [f.P(b + .05, v + q, z), f.P(x, v + q, z), f.P(x, v + .36 + i * .055, z - .02), f.P(x, v + .36 + i * .055, 0)], r, s, 8, .06)
    f.used.append((b, x + .08, v, v + h, .3))
    rb(f, x - .07, x + .07, v + .30, v + .48, 0, .02, "white", .008)       # rozeta przepustu


def lathe_tap(f, u, v):
    flange(f, u, v, .016)
    sweep(f.g, [f.P(u, v, 0), f.P(u, v, .13), f.P(u, v - .08, .15)], .014, "copper", 8, .05)
    lathe(f.g, f.P(u, v + .01, .08), V(0, 1, 0), [(.018, 0), (.012, .03), (.012, .045), (0, .045)], "copper", 8)
    rb(f, u - .045, u + .045, v + .055, v + .068, .07, .09, "red", .004, True)


def hose(f, u, v):
    """Kran i wąż zwinięty na wieszaku; koniec węża nakręcony na kran."""
    lathe_tap(f, u - .24, v + .05)
    c = (u + .1, v - .05)
    rb(f, c[0] - .05, c[0] + .05, c[1] + .05, c[1] + .17, 0, .02, D, .006)
    lathe(f.g, f.P(c[0], c[1] + .04, 0), f.n, [(.10, 0), (.10, .14), (.125, .15), (.125, .16), (0, .16)], D, 14)
    for r, d in ((.19, .03), (.20, .062), (.19, .094)):
        lathe(f.g, f.P(c[0], c[1] - .03, d), f.n, [(r - .016, .016), (r, 0), (r + .016, .016), (r, .032), (r - .016, .016)], "copper", 16)
    sweep(f.g, [f.P(u - .24, v - .02, .15), f.P(u - .24, v - .36, .13), f.P(u - .1, v - .42, .1), f.P(c[0] - .1, c[1] - .20, .08)], .014, "copper", 7, .12)
    sweep(f.g, [f.P(c[0] + .15, c[1] - .16, .08), f.P(c[0] + .19, .10, .12), f.P(c[0] + .12, .02, .3), f.P(c[0] - .1, .02, .38)], .014, "copper", 7, .14)
    f.used.append((u - .3, u + .32, 0, v + .15, .2))


def heatpump(f, u):
    """Pompa ciepła na podstawie z betonu; rurki w korytku wchodzą w ścianę."""
    w, v, h, d0, d1 = .94, .14, .80, .20, .54
    a, b = u - w / 2, u + w / 2
    rb(f, a - .05, b + .05, 0, .09, .12, .64, "concrete", .015, True)
    for x in (a + .1, b - .1):
        rb(f, x - .03, x + .03, .09, v, .17, .58, "black", .006, True)
    rb(f, a, b, v, v + h, d0, d1, L, .025, True)
    rb(f, a - .008, b + .008, v + h - .01, v + h + .02, d0 - .008, d1 + .012, L, .008, True)
    fan(f, u - .13, v + h / 2, d1, .31)
    f.quad(b - .245, b - .241, v + .02, v + h - .02, d1 + .001, "black", "d")
    slats(f, b - .21, b - .05, v + .08, v + .36, d1, 7, L)
    label(f, b - .13, v + .60, .14, .14, d1 + .002, "cooling")
    label(f, b - .13, v + .44, .14, .09, d1 + .002, "plate")
    for i, q in enumerate((.20, .29)):
        sweep(f.g, [f.P(b, v + q, .33 + i * .05), f.P(b + .12, v + q, .33 + i * .05), f.P(b + .12, v + q + .12, .05), f.P(b + .12, v + q + .12, 0)], .022, "black", 8, .07)
    rb(f, b + .05, b + .19, v + .24, v + .50, 0, .025, "white", .008)
    f.used.append((b, b + .2, 0, v + h, .6))


def rainpipe(f, u, v0, v1, slot="zinc", neck=0.0):
    """Rura spustowa: lej albo łabędzia szyja pod rynną, obejmy, kolano przy ziemi."""
    d, r = .085, .045
    if neck:
        P = [(u, v1 + .06, neck), (u, v1 - .10, neck), (u, v1 - .42, d)]
    else:
        P = [(u, v1 - .22, d)]
        c = [[[f.P(u + s * (.13 if y else .055), v1 + (0 if y else -.24), (0 if z == 0 else (.22 if y else .14))) for z in (0, 1)] for y in (0, 1)] for s in (-1, 1)]
        f.g.soft_hexa(c, slot, "d", ("z0",), 0.0, .01)
        rb(f, u - .145, u + .145, v1 - .02, v1 + .025, 0, .235, slot, .006)
    P += [(u, .24, d), (u, .11, .24)]
    sweep(f.g, [f.P(*p) for p in P], r, slot, 9, .10)
    f.used.append((u - .08, u + .08, v0, v1, .2))
    f.pipes.append((u, v1))
    m = max(1, round((v1 - .7) / 1.7))
    for i in range(m + 1):
        v = .5 + (v1 - 1.05) * i / m
        lathe(f.g, f.P(u, v, d), V(0, 1, 0), [(r, 0), (r + .009, 0), (r + .009, .03), (r, .03)], slot, 9)
        rb(f, u - .012, u + .012, v, v + .03, 0, d - r, D, .003)


def barrel(f, u, pu):
    """Beczka na deszczówkę: podstawa, obręcze, kranik i odejście od rury spustowej."""
    g, d = f.g, .40
    for s in (-.17, .17):
        for k in (.14, .52):
            rb(f, u + s - .09, u + s + .09, 0, .20, k, k + .19, "concrete", .012, True)
    rb(f, u - .33, u + .33, .20, .25, .08, .74, "wood_dark", .01, True)
    lathe(g, f.P(u, .25, d), V(0, 1, 0), [(.25, 0), (.265, .03), (.29, .22), (.305, .25), (.29, .28), (.30, .42), (.29, .56), (.305, .59), (.29, .62), (.265, .82), (.25, .85), (.27, .855), (.27, .885), (.0, .91)], "blue", 20)
    lathe(g, f.P(u, .36, d + .27), f.n, [(.022, 0), (.022, .02), (.013, .03), (.013, .06), (0, .06)], L, 8)
    rb(f, u - .006, u + .006, .385, .42, d + .30, d + .34, "red", .002, True)
    label(f, u, .72, .16, .16, d + .301, "nofun")
    s = 1 if u > pu else -1
    sweep(g, [f.P(pu + s * .03, 1.42, .085), f.P(u - s * .06, 1.36, .16), f.P(u - s * .02, 1.12, .34)], .028, "zinc", 8, .12)
    lathe(g, f.P(pu, 1.35, .085), V(0, 1, 0), [(.045, 0), (.062, .01), (.062, .13), (.045, .14)], D, 10)


def duct(f, u, top):
    """Okrągły kanał wentylacyjny: kołnierz w ścianie, kolano, obejmy, komin z daszkiem ponad dachem."""
    g, r, d = f.g, .15, .27
    v = 2.75
    rb(f, u - .24, u + .24, v - .24, v + .24, 0, .025, "zinc", .008)
    for i in (-.2, .2):
        for k in (-.2, .2):
            bolt(f, u + i, v + k, .025, .01)
    sweep(g, [f.P(u, v, 0), f.P(u, v, d), f.P(u, top + .8, d)], r, "zinc", 14, .24)
    for q in np.arange(v + .45, top + .5, 1.15):
        lathe(g, f.P(u, q, d), V(0, 1, 0), [(r, 0), (r + .012, .006), (r + .012, .03), (r, .036)], "zinc", 14)
    for q in np.arange(v + .8, top - .2, 1.7):
        rb(f, u - r - .02, u + r + .02, q, q + .035, .0, .02, D, .004)
        for s in (-1, 1):
            rb(f, u + s * (r + .01) - .008, u + s * (r + .01) + .008, q, q + .035, 0, d, D, .004)
        lathe(g, f.P(u, q, d), V(0, 1, 0), [(r, 0), (r + .016, 0), (r + .016, .035), (r, .035)], D, 14)
    q = top + .8
    lathe(g, f.P(u, q - .02, d), V(0, 1, 0), [(r, 0), (r + .02, 0), (r + .02, .02), (r * .9, .02), (r * .9, -.05), (0, -.05)], "zinc", 14)
    for i in range(3):
        a = TAU * i / 3
        o = V(math.cos(a), 0, math.sin(a)) * r * .9
        g.beam(f.P(u, q, d) + o, f.P(u, q + .15, d) + o, .015, D)
    lathe(g, f.P(u, q + .13, d), V(0, 1, 0), [(0, .02), (r * 1.6, 0), (r * 1.62, .015), (0, .14)], "zinc", 14)
    f.used.append((u - .25, u + .25, 2.45, top, .45))


def ladder(f, u, v0, v1, d=.2, cage=True):
    """Drabina techniczna z rur, na przykręconych stopach, z koszem i poręczami ponad attyką."""
    for s in (-.22, .22):
        P = [f.P(u + s, v0, d), f.P(u + s, v1 + 1.0, d)]
        if cage:
            P.append(f.P(u + s, v1 + 1.0, -.35))
        sweep(f.g, P, .021, D, 7, .14)
    for v in np.arange(v0 + .2, v1 + .1, .3):
        f.g.beam(f.P(u - .22, v, d), f.P(u + .22, v, d), .024, D)
    n = max(2, round((v1 - v0) / 1.7))
    for i in range(n):
        v = v0 + .35 + (v1 - v0 - .6) * i / (n - 1)
        for s in (-.22, .22):
            rb(f, u + s - .018, u + s + .018, v - .012, v + .012, 0, d, D, .004)
            rb(f, u + s - .045, u + s + .045, v - .05, v + .05, 0, .01, D, .003)
            for q in (-.033, .033):
                bolt(f, u + s + q, v + q, .01, .008)
    if cage and v1 - v0 > 3:
        A = [(-.24, d), (-.34, d + .22), (-.25, d + .50), (0, d + .62), (.25, d + .50), (.34, d + .22), (.24, d)]
        for v in np.arange(v0 + 2.3, v1 + .8, .75):
            for (a, b), (c, e) in zip(A, A[1:]):
                f.g.beam(f.P(u + a, v, b), f.P(u + c, v, e), .022, D)
        for a, b in A[1:-1]:
            f.g.beam(f.P(u + a, v0 + 2.3, b), f.P(u + a, v1 + .75, b), .02, D)
    label(f, u, v0 + 1.55, .3, .3, d + .03, "nofun")
    f.used.append((u - .4, u + .4, v0, v1, d + .1))


def grille(f, u, v, w, h, slot=L):
    """Czerpnia: rama z kątownika, lamele pod kątem, śruby."""
    a, b = u - w / 2, u + w / 2
    f.quad(a, b, v, v + h, .004, "black", "d")
    e = min(.035, h * .13)
    for q in ((a, b, v, v + e), (a, b, v + h - e, v + h), (a, a + e, v, v + h), (b - e, b, v, v + h)):
        rb(f, *q, 0, .035, slot, .005)
    n = max(3, int((h - 2 * e) / .06))
    k = (h - 2 * e) / n
    for i in range(n):
        q = v + e + k * i
        for s in (1, -1):
            f.g.poly([f.P(a + e, q + k * .95, .006), f.P(b - e, q + k * .95, .006), f.P(b - e, q + k * .25, .032), f.P(a + e, q + k * .25, .032)], slot, (f.n + V(0, 1, 0)) * s, "d")
    for x in (a + e / 2, b - e / 2):
        for y in (v + e / 2, v + h - e / 2):
            bolt(f, x, y, .035, .006)


def switchgear(f, u, top):
    """Szafa sterownicza na cokole, drabinka kablowa do puszki pod okapem i przepustu."""
    g, w, h, d = f.g, .92, 1.62, .34
    a, b = u - w / 2, u + w / 2
    rb(f, a - .03, b + .03, 0, .14, 0, d + .05, "concrete", .015)
    rb(f, a, b, .14, .14 + h, 0, d, L, .016)
    c = [[[f.P(x, .14 + h + y * .03 + (.04 if z == 0 else 0), z * (d + .05)) for z in (0, 1)] for y in (0, 1)] for x in (a - .03, b + .03)]
    g.soft_hexa(c, L, "d", ("z0",), 0.0, .006)
    door(f, a + .03, u - .003, .18, .10 + h, d, L, 1)
    door(f, u + .003, b - .03, .18, .10 + h, d, L, -1)
    e = d + .0145
    label(f, u - w * .24, 1.42, .2, .2, e + .001, "voltage")
    label(f, u + w * .24, 1.43, .22, .15, e + .001, "plate")
    label(f, u - w * .24, 1.12, .2, .2, e + .001, "dave")
    for s in (-1, 1):
        slats(f, u + s * w * .24 - .14, u + s * w * .24 + .14, .28, .52, e, 7, L)
    for i, s in enumerate(("red", "yellow", "copper")):
        lathe(g, f.P(u + w * .24 - .07 + i * .07, 1.25, e), f.n, [(.022, 0), (.022, .008), (.014, .01), (.012, .022), (0, .026)], s, 10)
    t, q = .14 + h + .06, top - .55
    for x in (-.13, .13):
        rb(f, u + x - .008, u + x + .008, t, q, .02, .075, "zinc", .003)
    for v in np.arange(t + .15, q, .35):
        rb(f, u - .13, u + .13, v - .012, v + .012, .02, .034, "zinc", .003)
    for x, r, s in ((-.085, .017, "black"), (-.045, .013, "black"), (-.01, .012, L), (.03, .017, "black"), (.075, .011, "terracotta")):
        sweep(g, [f.P(u + x, t - .03, .055), f.P(u + x, q + .02, .055)], r, s, 6)
    rb(f, u - .17, u + .17, q, q + .24, 0, .13, L, .012)
    rb(f, u - .15, u + .15, q + .02, q + .22, .13, .138, L, .004)
    for x in (-.135, .135):
        for v in (.035, .205):
            bolt(f, u + x, q + v, .138, .007)
    f.used.append((u - .2, u + .2, t, q + .25, .15))


def hydrant(f, u):
    """Szafka hydrantowa: czerwona rura z ziemi, zawór z pokrętłem i manometrem."""
    v, w, h, d = .95, .62, .66, .22
    tube(f, [(u - .38, 0, .09), (u - .38, v + .20, .09), (u - w / 2, v + .20, .09)], .032, "red", bend=.09)
    sleeve(f, u - .38, .09, .036)
    lathe(f.g, f.P(u - .38, .62, .09), V(0, 1, 0), [(.032, 0), (.05, .01), (.05, .10), (.032, .11)], "red", 10)
    lathe(f.g, f.P(u - .38, .67, .13), f.n, [(.014, 0), (.014, .06)], D, 8)
    lathe(f.g, f.P(u - .38, .67, .185), f.n, [(.055, 0), (.066, .008), (.055, .016), (.045, .008), (.055, 0)], "yellow", 14)
    for i in range(3):
        a = math.pi * i / 3
        f.g.beam(f.P(u - .38 + math.cos(a) * .05, .67 + math.sin(a) * .05, .19), f.P(u - .38 - math.cos(a) * .05, .67 - math.sin(a) * .05, .19), .011, "yellow")
    cabinet(f, u, v, w, h, d, "red", "hydrant", 0, 0)


def bottles(f, u):
    """Butle w stojaku z łańcuchem, reduktory i rurka do przepustu."""
    g = f.g
    rb(f, u - .47, u + .47, 0, .05, .04, .42, D, .008, True)
    for k, s in ((-.29, "blue"), (0, "red"), (.29, L)):
        lathe(g, f.P(u + k, .05, .22), V(0, 1, 0), [(.10, 0), (.115, .02), (.115, 1.18), (.105, 1.26), (.075, 1.33), (.04, 1.37), (.04, 1.41), (0, 1.41)], s, 16)
        lathe(g, f.P(u + k, 1.45, .22), V(0, 1, 0), [(.018, 0), (.018, .09), (.034, .10), (.034, .12), (0, .125)], "copper", 8)
        lathe(g, f.P(u + k, 1.50, .25), f.n, [(.012, 0), (.012, .05), (.036, .05), (.036, .075), (0, .077)], "copper", 10)
        label(f, u + k, 1.50, .05, .05, .328, "gauge")
        label(f, u + k, .92, .12, .12, .337, "gas" if s == "red" else "plate")
        sweep(g, [f.P(u + k, 1.50, .20), f.P(u + k, 1.66, .10), f.P(u + k, 1.80, .06)], .009, "black", 6, .08)
    tube(f, [(u - .34, 1.80, .06), (u + .42, 1.80, .06), (u + .42, 2.02, .06), (u + .42, 2.02, 0)], .017, "copper", bend=.05)
    flange(f, u + .42, 2.02, .02)
    for q in (.42, 1.02):
        for s in (-.45, .45):
            rb(f, u + s - .018, u + s + .018, q, q + .04, 0, .36, D, .005)
        rb(f, u - .47, u + .47, q, q + .04, .345, .365, D, .005, True)


def camera(f, u, v):
    """Kamera z puszką, przewodem do ściany i tabliczką."""
    rb(f, u - .05, u + .05, v - .05, v + .05, 0, .045, "white", .01)
    sweep(f.g, [f.P(u, v, .04), f.P(u, v, .14), f.P(u, v - .05, .18)], .014, "white", 7, .04)
    a, b = f.P(u + .02, v - .06, .10), f.P(u - .10, v - .17, .40)
    x = unit(b - a)
    lathe(f.g, a, x, [(0, 0), (.04, 0), (.045, .01), (.045, .26), (.05, .27), (.05, .30), (.035, .30), (.03, .285), (0, .285)], "white", 14)
    lathe(f.g, a + x * .286, x, [(.026, 0), (.018, .006), (0, .008)], "black", 10)
    label(f, u + .38, v - .12, .34, .34, .012, "cctv")
    rb(f, u + .20, u + .56, v - .30, v + .06, 0, .01, "white", .003)


def alarm(f, u, v):
    rb(f, u - .17, u + .17, v, v + .30, 0, .08, "white", .025)
    label(f, u, v + .15, .25, .25, .0815, "alarm")
    lathe(f.g, f.P(u, v + .30, .04), V(0, 1, 0), [(.035, 0), (.035, .025), (.02, .05), (0, .055)], "red", 10)


def plate(f, u, v, name):
    """Tablica z blachy na czterech śrubach."""
    rb(f, u - .24, u + .24, v, v + .48, 0, .014, L, .004)
    label(f, u, v + .24, .44, .44, .0155, name)
    for x in (-.225, .225):
        for y in (.015, .465):
            bolt(f, u + x, v + y, .014, .007)


def bins(f, u, rng):
    """Dwa pojemniki na kółkach."""
    for k, s in ((-.34, D), (.34, "copper")):
        x, z = u + k, .12 + rng.uniform(0, .08)
        c = [[[f.P(x + i * (.28 if y else .22), .07 + y * .88, z + (0 if e == 0 else (.62 if y else .48))) for e in (0, 1)] for y in (0, 1)] for i in (-1, 1)]
        f.g.soft_hexa(c, s, "d", (), 0.0, .03)
        rb(f, x - .30, x + .30, .90, .95, z - .01, z + .65, s, .012, True)
        c = [[[f.P(x + i * .29, .955 + y * (.05 if e else .10), z + (-.02 if e == 0 else .67)) for e in (0, 1)] for y in (0, 1)] for i in (-1, 1)]
        f.g.soft_hexa(c, s, "d", (), 0.0, .018)
        for i in (-.16, .16):
            rb(f, x + i - .012, x + i + .012, .25, .86, z + .52, z + .60, s, .006, True)
        for i in (-.24, .24):
            lathe(f.g, f.P(x + i - .025, .1, z + .04), f.u, [(0, 0), (.09, 0), (.1, .01), (.1, .04), (.09, .05), (0, .05)], "black", 14)
        sweep(f.g, [f.P(x - .2, .98, z - .02), f.P(x - .2, 1.0, z - .08), f.P(x + .2, 1.0, z - .08), f.P(x + .2, .98, z - .02)], .014, "black", 6, .03)
        lathe(f.g, f.P(x, .955, z + .655), f.n, [(.0, 0)] + [(.0, .001)], D, 6)
        # naklejka lekko nad pochyłym przodem
        q = lambda a, v: f.P(x + a, v, z + .485 + (v - .07) / .88 * .14 + .006)
        f.g.poly([q(-.11, .52), q(.11, .52), q(.11, .74), q(-.11, .74)], "label", f.n, "d", (LABELS.index("waste") + .5) / 16, [(0, 0), (1, 0), (1, 1), (0, 1)])


def drums(f, u):
    """Dwie beczki z obręczami, korkami i etykietą."""
    for k, d, s in ((-.32, .36, "blue"), (.32, .38, "rust")):
        lathe(f.g, f.P(u + k, 0, d), V(0, 1, 0), [(.28, 0), (.30, .01), (.30, .03), (.285, .04), (.285, .27), (.30, .285), (.30, .30), (.285, .315), (.285, .56), (.30, .575), (.30, .59), (.285, .605),
                                                  (.285, .84), (.30, .85), (.30, .88), (.285, .885), (.28, .865), (0, .865)], s, 20)
        for x, r in ((.14, .035), (-.15, .022)):
            lathe(f.g, f.P(u + k + x, .865, d), V(0, 1, 0), [(r, 0), (r, .015), (r * .7, .022), (0, .022)], L, 10)
        label(f, u + k, .44, .16, .12, d + .2865, "clear" if s == "rust" else "barcode")


def cellar(f, u, v):
    """Okienko piwnicy: opaska z betonu, ciemna wnęka, kute pręty."""
    f.quad(u - .36, u + .36, v + .05, v + .41, .004, "black", "d")
    for q in ((u - .43, u + .43, v, v + .06), (u - .43, u + .43, v + .40, v + .46), (u - .43, u - .36, v, v + .46), (u + .36, u + .43, v, v + .46)):
        rb(f, *q, 0, .045, "concrete", .008)
    for k in range(6):
        f.g.beam(f.P(u - .30 + k * .12, v + .05, .03), f.P(u - .30 + k * .12, v + .41, .03), .018, D)
    f.g.beam(f.P(u - .36, v + .23, .03), f.P(u + .36, v + .23, .03), .022, D)


def rooftop(g, front, back, x, z, y, w, d, h):
    """Centrala dachowa: blaszany korpus z panelami, wentylatory na górze, kanał wchodzący w dach."""
    c = [[[V(x + i * w / 2, y + (.14 if j == 0 else h), z + k * d / 2) for k in (-1, 1)] for j in (0, 1)] for i in (-1, 1)]
    g.soft_hexa(c, L, "d", (), 0.0, .025)
    for i in (-1, 1):
        q = [[[V(x + i * w * .36 + a * .06, y + b * .14, z + e * (d / 2 + .04)) for e in (-1, 1)] for b in (0, 1)] for a in (-1, 1)]
        g.soft_hexa(q, D, "d", ("y0",), 0.0, .01)
    for f in (front, back):
        k = max(2, round(w / .8))
        for i in range(k):
            a, b = -w / 2 + .05 + (w - .1) * i / k, -w / 2 + .05 + (w - .1) * (i + 1) / k
            f.quad(a, b, .20, h - .06, .001, "black", "d")
            rb(f, a + .008, b - .008, .208, h - .068, 0, .014, L, .006)
            if i % 2 == 0:
                slats(f, a + .07, b - .07, .28, h * .72, .0145, max(4, int(h * 9)), L)
            else:
                handle(f, (a + b) / 2, h * .5, .014)
                label(f, (a + b) / 2, h * .74, .2, .2, .016, "cooling" if i % 4 == 1 else "voltage")
    n = max(1, round(w / 1.0))
    r = min(w / n, d) * .38
    top = _Top(g, V(x, y + h, z))
    for i in range(n):
        u = -w / 2 + w * (i + .5) / n
        lathe(g, V(x + u, y + h, z), V(0, 1, 0), [(r + .05, 0), (r + .04, .10), (r, .10), (r, .02)], L, 20)
        fan(top, u, 0, .05, r * .98)
    s = 1 if x <= 0 else -1            # kanał z boku, zawija w dach
    a = x + s * w / 2
    for (p0, p1, q0, q1) in ((a, a + s * .42, .32, .78), (a + s * .10, a + s * .46, 0, .40)):
        q = [[[V(p, y + v, z + e * .24) for e in (-1, 1)] for v in (q0 * min(h, 1), q1 * min(h, 1))] for p in sorted((p0, p1))]
        g.soft_hexa(q, "zinc", "d", (), 0.0, .02)
    q = [[[V(p, y + v, z + e * .32) for e in (-1, 1)] for v in (0, .07)] for p in sorted((a + s * .02, a + s * .54))]
    g.soft_hexa(q, D, "d", ("y0",), 0.0, .01)


class _Top:
    """Pozioma "ściana" (dach urządzenia), żeby fan() działał też do góry."""
    def __init__(self, g, o):
        self.g, self.o, self.n, self.used = g, o, V(0, 1, 0), []

    def P(self, u, v, d=0.0):
        return self.o + V(u, d, v)


# --- słoiki z przetworami (półki w domach i skrzynka do przeniesienia) ---
def jar(g, o, n, kind="ogorki", r=.045, h=.15, cloth=True, pattern="krata_czerwona", seed=1, m=18, lite=False):
    """Szklany słoik: zawartość widoczna przez szkło, kraciasta szmatka na sznurku albo zakrętka, naklejka z kreską pisma.

    o = środek dna, n = przód (etykieta), g musi mieć ball() (sculptor() albo generator mebli). lite = bez drobiazgów, do skrzynki z tuzinem."""
    import random
    q = random.Random(seed * 7 + 3); u = np.cross(V(0, 1, 0), n); up = V(0, 1, 0); top = h * .72; R = r * .90
    full = lambda sl, k=1.0, t=top: lathe(g, o, up, [(0, .006), (R * k * .96, .006), (R * k, .012), (R * k, t - .004), (R * k * .8, t), (0, t + .001)], "@" + sl, m)
    if kind == "ogorki":
        full("tk_oliwka", .62, top * .96)
        for i in range(7):
            t = TAU * i / 7 + q.uniform(-.1, .1); c = o + (u * math.cos(t) + n * math.sin(t)) * R * .66; k = R * q.uniform(.27, .33); y0, y1 = .010 + q.uniform(0, .01), top * q.uniform(.86, 1.0)
            lathe(g, c, up + (u * math.cos(t) + n * math.sin(t)) * q.uniform(-.06, .06), [(0, y0), (k * .7, y0 + k * .4), (k, y0 + k * 1.5), (k * 1.04, (y0 + y1) / 2), (k, y1 - k * 1.5), (k * .7, y1 - k * .4), (0, y1)], ("@tk_zielen", "@tk_oliwka", "@pistacja")[i % 3], 6 if lite else 8)
        g.ball(*(o + n * R * .74 + u * R * .1 + V(0, top * .22, 0)), R * .2, R * .17, R * .12, "bl_biala", 8, 6)
        for i in range(0 if lite else 4):
            t = q.uniform(0, TAU); c = o + (u * math.cos(t) + n * math.sin(t)) * R * .5; sweep(g, [c + V(0, top * .9, 0), c + V(R * .1, top * 1.05, 0), c + V(R * .2, top * 1.12, R * .1)], .0014, "@tk_zielen", 4)
    elif kind in ("sliwki", "brzoskwinie"):
        a, b = ("tk_fiolet", "sk_bordo") if kind == "sliwki" else ("pomarancz", "tk_musztarda"); full(b, .70, top * .95); k = R * (.30 if kind == "sliwki" else .37); rows = max(3, int(top / (k * 1.75)))
        for j in range(rows):
            y = .008 + k + (top - 2 * k - .008) * j / (rows - 1)
            for i in range(6):
                t = TAU * (i + .5 * (j % 2)) / 6; g.ball(*(o + (u * math.cos(t) + n * math.sin(t)) * (R - k * .92) + V(0, y, 0)), k * .96, k * .92, k * .96, a if (i + j) % 4 else b, *((7, 4) if lite else (8, 6)))
    elif kind == "kapusta":
        full("tk_krem", .97)
        for i in range(12 if lite else 26):
            t = q.uniform(0, TAU); y = q.uniform(.02, top - .01); d = lambda e, z: o + (u * math.cos(t + e) + n * math.sin(t + e)) * R * .985 + V(0, y + z, 0); sweep(g, [d(0, 0), d(.22, q.uniform(-.008, .008)), d(.42, q.uniform(-.012, .012))], .0016, ("@pomarancz", "@bl_biala", "@tk_krem")[i % 3], 4)
    else:
        full({"dzem": "bl_czerwona", "buraki": "sk_bordo", "miod": "tk_musztarda"}.get(kind, "sk_bordo"), .99)
        if kind == "dzem":
            for i in range(9):
                t = TAU * i / 9 + q.uniform(-.2, .2); g.ball(*(o + (u * math.cos(t) + n * math.sin(t)) * R * .93 + V(0, q.uniform(.02, top - .015), 0)), R * .14, R * .13, R * .14, "sk_bordo", 7, 5)
    lathe(g, o, up, [(0, 0), (r * .93, 0), (r, .007), (r, h * .74), (r * .94, h * .81), (r * .80, h * .87), (r * .78, h * .90), (r * .78, h * .985)], "@sloik", m + 4)
    lathe(g, o, up, [(r * .93, .001), (r * 1.01, .006), (r * 1.01, .010), (r, .013)], "@sloik", m + 4)
    lt = h * .985
    if cloth:                        # szmatka: czapeczka i pofalowana falbana
        lathe(g, o, up, [(r * .81, lt - .014), (r * .83, lt - .002), (r * .76, lt + .008), (r * .3, lt + .011), (0, lt + .011)], "@" + pattern, m + 4); w = 16 if lite else 26
        wv = lambda i: (r * (1.12 + .07 * math.cos(i * 2.42 + seed)), lt - .036 + .004 * math.sin(i * 1.7))
        for i in range(w):
            t0, t1 = TAU * i / w, TAU * (i + 1) / w; a, b = wv(i), wv((i + 1) % w); P = [o + (u * math.cos(t) + n * math.sin(t)) * k + V(0, y, 0) for t, k, y in ((t0, r * .80, lt - .013), (t1, r * .80, lt - .013), (t1, b[0], b[1]), (t0, a[0], a[1]))]; e = u * math.cos((t0 + t1) / 2) + n * math.sin((t0 + t1) / 2)
            g.poly(P, "@" + pattern, e + V(0, .4, 0)); g.poly(P, "@" + pattern, -e - V(0, .4, 0))
        lathe(g, o, up, [(r * .80, lt - .017), (r * .855, lt - .015), (r * .855, lt - .011), (r * .80, lt - .009)], "@sznur", m); c = o + n * r * .87 + V(0, lt - .013, 0)
        for s in () if lite else (-1, 1):
            sweep(g, [c, c + u * s * .012 + V(0, .007, 0) + n * .003, c + u * s * .017 + V(0, .000, 0) + n * .004, c + n * .002], .0014, "@sznur", 4); sweep(g, [c, c + u * s * .006 + V(0, -.018, 0) + n * .004], .0013, "@sznur", 4)
    else:                            # zakrętka z karbowaniem
        col = ("@zloto", "@bl_czerwona", "@bl_biala")[seed % 3]; lathe(g, o, up, [(r * .80, lt - .016), (r * .86, lt - .015), (r * .86, lt + .001), (r * .83, lt + .005), (r * .70, lt + .005), (r * .66, lt + .003), (0, lt + .003)], col, m + 4)
        for i in range(0 if lite else 20):
            t = TAU * i / 20; c = o + (u * math.cos(t) + n * math.sin(t)) * r * .862; sweep(g, [c + V(0, lt - .013, 0), c + V(0, lt - .001, 0)], .0014, col, 4)
    lo, hi, A = h * .22, h * .54, .62           # naklejka owinięta na szkle
    pt = lambda a, y, e=.0008: o + (n * math.cos(a) + u * math.sin(a)) * (r + e) + V(0, y, 0); k = 4 if lite else 6
    for i in range(k):
        a0, a1 = -A + 2 * A * i / k, -A + 2 * A * (i + 1) / k; e = n * math.cos((a0 + a1) / 2) + u * math.sin((a0 + a1) / 2)
        for y0, y1, sl, z in ((lo, hi, "@papier", .0008), (hi - .006, hi - .003, "@bl_czerwona", .0012), (lo + .003, lo + .005, "@bl_czerwona", .0012)):
            g.poly([pt(a0, y0, z), pt(a1, y0, z), pt(a1, y1, z), pt(a0, y1, z)], sl, e)
    for y, w in () if lite else ((lo + (hi - lo) * .58, .72), (lo + (hi - lo) * .34, .46)):
        sweep(g, [pt((-1 + 2 * i / 9) * A * w, y + (.0022 if i % 2 else -.0022), .0014) for i in range(10)], .0009, "@tk_granat", 4)


def smooth(prof, k=4):
    """Profil toczony wygładzony krzywą (Catmull-Rom); końce i punkty na osi zostają."""
    out = []; n = len(prof)
    for i in range(n - 1):
        a, b, c, d = prof[max(i - 1, 0)], prof[i], prof[i + 1], prof[min(i + 2, n - 1)]
        for j in range(k):
            t = j / k; out.append(tuple(max(0, .5 * (2 * q + (r - p_) * t + (2 * p_ - 5 * q + 4 * r - s_) * t * t + (3 * q - p_ - 3 * r + s_) * t ** 3)) for p_, q, r, s_ in zip(a, b, c, d)))
    return out + [prof[-1]]


def tub(g, o, n, r=.10, h=.24, col="@bl_czarna", band="@bl_czerwona", lid="@bl_czarna", art=None, m=26):
    """Pudło z odżywką: barki, karbowana zakrętka, owinięta etykieta z paskami; art(o, n, w, h) maluje środek etykiety."""
    up = V(0, 1, 0); u = np.cross(up, n)
    lathe(g, o, up, [(0, 0), (r * .92, 0), (r * .985, .006), (r, .016), (r, h * .74)], col, m); lathe(g, o, up, smooth([(r, h * .74), (r * .985, h * .79), (r * .90, h * .835), (r * .84, h * .85)], 3), col, m)
    lathe(g, o, up, [(r * .80, h * .845), (r * .93, h * .850), (r * .945, h * .862), (r * .945, h * .975), (r * .92, h * .992), (r * .82, h), (r * .78, h * .992), (0, h * .992)], lid, m)
    for i in range(30):
        t = TAU * i / 30; c = o + (u * math.cos(t) + n * math.sin(t)) * r * .945; sweep(g, [c + V(0, h * .868, 0), c + V(0, h * .968, 0)], .0024, lid, 4)
    lo, hi = h * .12, h * .70; k = 20
    for y0, y1, sl, e in ((lo, hi, "@bl_biala", .0008), (lo, lo + h * .075, band, .0014), (hi - h * .105, hi, band, .0014), (hi - h * .125, hi - h * .115, "@zloto", .0014)):
        lathe(g, o, up, [(r + e, y0), (r + e, y1)], sl, m)
    if art:
        art(o + n * (r + .0022), n, r * 1.28, (hi - lo) - h * .22, lo + h * .085)
    for q in range(3):                 # drobny druk z boku
        a = .95; p = lambda a_, y: o + (n * math.cos(a_) + u * math.sin(a_)) * (r + .0018) + V(0, y, 0); y = lo + h * (.14 + .07 * q); sweep(g, [p(a, y), p(a + .25, y), p(a + .45 - .1 * (q % 2), y)], .0012, "@tk_szary", 4)


def blender(g, o, n):
    """Blender kielichowy z różowym koktajlem: podstawa z pokrętłem, szklany dzbanek z podziałką, pokrywka."""
    up = V(0, 1, 0); u = np.cross(up, n)
    lathe(g, o, up, smooth([(0, 0), (.088, 0), (.096, .010), (.092, .060), (.078, .105), (.066, .122), (0, .124)], 3), "@bl_czerwona", 28); lathe(g, o, up, [(.094, .014), (.0965, .020), (.0955, .026)], "@chrom", 28); lathe(g, o, up, [(.066, .120), (.070, .126), (.066, .136), (.058, .138)], "@bl_czarna", 26)
    c = o + n * .080 + V(0, .052, 0); lathe(g, c, n, [(.026, 0), (.025, .012), (.020, .016), (0, .016)], "@chrom", 20); sweep(g, [c + n * .0165, c + n * .017 + V(0, .017, 0)], .002, "@bl_czerwona", 4)
    for i in range(3):
        q = o + n * .0885 + u * (i - 1) * .017 + V(0, .024, 0); g.soft_hexa([[[q + u * a + V(0, y, 0) + n * d for d in (-.004, .006)] for y in (-.004, .004)] for a in (-.006, .006)], "@bl_biala", b=.002)
    lathe(g, o, up, [(0, .142), (.052, .142), (.060, .200), (.067, .272), (.066, .276), (0, .274)], "@bl_roz", 22); lathe(g, o, up, [(.056, .138), (.060, .142), (.078, .330), (.082, .372), (.078, .372), (.074, .330)], "@sloik", 26)
    lathe(g, o, up, [(.080, .366), (.086, .370), (.086, .386), (.078, .392), (.030, .392), (.028, .408), (0, .410)], "@bl_czarna", 26)
    sweep(g, [o + u * .074 + V(0, .345, 0), o + u * .126 + V(0, .335, 0), o + u * .118 + V(0, .195, 0), o + u * .063 + V(0, .178, 0)], .0095, "@bl_czarna", 9, .03)
    for i in range(5):
        y = .180 + i * .034; k = .0625 + (y - .142) * .098; q = o + n * k + V(0, y, 0); sweep(g, [q - u * .010, q + u * (.004 + .006 * (i % 2))], .0010, "@bl_biala", 4)


# --- szuflady i drzwiczki do otwierania (scripts/houses/storage.gd) ---
def _part_name(g, kind, f, u_hinge=None):
    """Szuflada_3_p / Drzwiczki_4_ma: numer, zwrot frontu (p = +Z, m = -Z), zawias przy mniejszym (a) albo większym (b) x."""
    g.part_n = getattr(g, "part_n", 0) + 1; s = "p" if f.n[2] > 0 else "m"
    if u_hinge is not None:
        s += "a" if f.P(u_hinge[0], 0, 0)[0] < f.P(u_hinge[1], 0, 0)[0] else "b"
    return f"{kind}_{g.part_n}_{s}"


@contextlib.contextmanager
def drawer(g, f, u0, u1, v0, v1, depth, slot="@drewno_jasne", junk="ubrania", hole=True):
    """Szuflada: wewnątrz bloku rysuje się jej front, a pudełko z drobiazgami dokłada się samo. (u0, u1, v0, v1) = obrys frontu."""
    m = .012; a, b, lo, hi = u0 + m, u1 - m, v0 + m, v1 - m * 2.2; name = _part_name(g, "Szuflada", f)
    if hole:
        f.quad(u0 + .004, u1 - .004, v0 + .004, v1 - .004, .0012, "@czarny", "d")
    with g.part(name):
        for p in ((a, a + .008, lo, hi, -depth, 0), (b - .008, b, lo, hi, -depth, 0), (a, b, lo, hi, -depth, -depth + .008), (a, b, lo, hi, -.006, .001)):
            rb(f, *p, slot, .001, True)
        rb(f, a, b, lo, lo + .006, -depth, 0, slot, .001, True)
        stuff(f, a + .012, b - .012, lo + .006, hi, -depth + .012, -depth * .60, junk, g.part_n)
        y = max(lo + .008, hi - .125)                    # ściereczka albo sterta pod znaleziskiem: w głębokiej szufladzie widać je zza frontu
        rb(f, a + .012, b - .012, lo + .005, y, -depth * .58, -.012, "@krata_niebieska" if g.part_n % 2 else "@krata_czerwona", .002, True)
        yield
    g.spots.append((name, f.P((u0 + u1) / 2, y + .001, -depth * .33)))


@contextlib.contextmanager
def leaf(g, f, u0, u1, v0, v1, left, spot):
    """Drzwiczki: w bloku rysuje się skrzydło; left = zawias przy u0, spot = (u, v, d) miejsca na rzecz w środku."""
    name = _part_name(g, "Drzwiczki", f, (u0, u1) if left else (u1, u0))
    with g.part(name):
        yield
    g.spots.append((name, f.P(*spot)))


def hollow(f, u0, u1, v0, v1, depth, slot, inner=None, shelves=(), junk="garnki", t=.018, seed=1):
    """Pusty korpus szafki z półkami i zawartością przy plecach; front otwarty na d = 0."""
    inner = inner or slot
    for p in ((u0, u0 + t, v0, v1), (u1 - t, u1, v0, v1), (u0 + t, u1 - t, v0, v0 + t), (u0 + t, u1 - t, v1 - t, v1)):
        rb(f, *p, -depth, 0, slot, .003, True)
    rb(f, u0 + t, u1 - t, v0 + t, v1 - t, -depth, -depth + .010, inner, .001, True)
    lv = [v0 + t] + list(shelves) + [v1 - t]
    for y in shelves:
        rb(f, u0 + t, u1 - t, y - .016, y, -depth + .01, -.030, inner, .003, True)
    for i, (y, top) in enumerate(zip(lv, lv[1:])):
        stuff(f, u0 + t + .02, u1 - t - .02, y, top - .03, -depth + .02, -depth * .50, junk, seed * 5 + i)


def stuff(f, u0, u1, y, top, d0, d1, kind, seed):
    """Zawartość szuflad i szafek: tania w trójkątach, ułożona z tyłu, żeby z przodu zostało miejsce na znalezisko."""
    import random
    q = random.Random(seed * 13 + 5); g = f.g; w = u1 - u0; dm = (d0 + d1) / 2; C = ("@tk_granat", "@tk_roz", "@tk_krem", "@tk_bordo", "@tk_zielen", "@tk_musztarda"); H = top - y
    if kind == "ubrania":
        n = max(1, int(w / .22)); k = w / n
        for i in range(n):
            v = y; h = min(.034, H / 3)
            for j in range(min(2 + (i + seed) % 2, int(H / h))):
                rb(f, u0 + i * k + .008, u0 + (i + 1) * k - .008 - .01 * (j % 2), v, v + h - .002, d0, d1 - .008 * j, C[(i * 2 + j + seed) % 6], .010, True); v += h
    elif kind == "papiery":
        for j in range(4):
            e = q.uniform(-.012, .012); rb(f, u0 + w * .12 + e, u0 + w * .62 + e, y + j * .008, y + j * .008 + .006, d0 + .01, d1, ("@papier", "@tk_krem", "@bl_niebieska", "@papier")[j], .001)
        for j in range(2):
            sweep(g, [f.P(u1 - .03 - j * .02, y + .006, d0 + .02), f.P(u1 - .04 - j * .02, y + .006, d1)], .004, ("@bl_czerwona", "@zolty")[j], 5)
    elif kind == "sztucce":
        n = max(3, int(w / .075)); k = w / n
        for i in range(n):
            u = u0 + (i + .5) * k; rb(f, u + k * .5 - .003, u + k * .5 + .003, y, y + min(.035, H * .6), d0, d1, "@drewno_ciemne", .001) if i < n - 1 else None
            for j in range(2):
                o = u + (j - .5) * .018; sweep(g, [f.P(o, y + .006 + j * .004, d0 + .02), f.P(o, y + .008 + j * .004, d1 - .035)], .0032, "@chrom", 5); lathe(g, f.P(o, y + .009 + j * .004, d1 - .028), (0, 1, 0), [(.012, 0), (.013, .003), (.007, .001)], "@chrom", 8)
    elif kind == "garnki":
        n = max(1, int(w / .24)); k = w / n
        for i in range(n):
            c = f.P(u0 + (i + .5) * k, y, dm); r = min(k * .42, (d1 - d0) * .48, .10); h = min(H * .62, .13); s = ("@bl_czerwona", "@stal", "@bl_mieta", "@bl_niebieska")[(i + seed) % 4]
            lathe(g, c, (0, 1, 0), [(0, 0), (r * .92, 0), (r, .010), (r, h), (r * 1.04, h + .004), (r * .96, h + .008), (r * .5, h + .020), (.014, h + .024), (.018, h + .040), (0, h + .042)], s, 18)
    elif kind == "talerze":
        n = max(1, int(w / .24)); k = w / n
        for i in range(n):
            c = f.P(u0 + (i + .5) * k, y, dm); r = min(k * .42, (d1 - d0) * .48, .11)
            for j in range(5):
                lathe(g, c + V(0, j * .009, 0), (0, 1, 0), [(0, .001), (r * .6, 0), (r, .012), (r, .015), (r * .6, .004), (0, .004)], ("@ceramika", "@bl_niebieska")[(j + i) % 4 == 3], 18)
    elif kind == "lodowka":
        n = max(3, int(w / .10)); k = w / n
        for i in range(n):
            c = f.P(u0 + (i + .5) * k, y, dm + q.uniform(-.02, .02)); t = (i + seed) % 5; h = min(H * .8, .19)
            if t == 0:
                rb(f, u0 + i * k + .012, u0 + (i + 1) * k - .012, y, y + h, dm - .035, dm + .035, "@bl_biala", .004); rb(f, u0 + i * k + .011, u0 + (i + 1) * k - .011, y + h * .3, y + h * .6, dm - .036, dm + .036, "@bl_niebieska", .004)
            elif t in (1, 3):
                r = .030; lathe(g, c, (0, 1, 0), [(0, 0), (r, 0), (r, h * .55), (r * .4, h * .78), (r * .4, h), (0, h)], ("@tk_zielen", "@bl_czerwona")[t == 3], 12)
            elif t == 2:
                rb(f, u0 + i * k + .006, u0 + (i + 1) * k - .006, y, y + min(.06, H * .5), dm - .05, dm + .05, "@zolty", .010)
            else:
                lathe(g, c, (0, 1, 0), [(0, 0), (.036, 0), (.038, h * .4), (.034, h * .42), (0, h * .43)], "@bl_mieta", 12)
    elif kind == "wieszaki":
        yb = top - .06; sweep(g, [f.P(u0 - .02, yb, dm), f.P(u1 + .02, yb, dm)], .010, "@chrom", 8); n = max(3, int(w / .085))
        for i in range(n):
            u = u0 + (i + .5) * w / n; L = q.uniform(.55, .95) * min(H - .16, 1.0); s = C[(i * 5 + seed) % 6]; e = (d1 - d0) * .5 + .02
            sweep(g, [f.P(u, yb + .012, dm), f.P(u, yb - .03, dm)], .0025, "@stal", 4); c = [[[f.P(u + a * .022, yb - .04 - b * L, dm + z * e * (.62 if b == 0 else 1.0)) for z in (-1, 1)] for b in (1, 0)] for a in (-1, 1)]; g.soft_hexa(c, s, "d", (), 0.0, .010)
