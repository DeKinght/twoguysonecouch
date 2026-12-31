"""Śródmieście. Szerokość modelu = działka (1 moduł 8,9 / narożna 7,3; 2 moduły 17,9 / 16,2),
głębokość 7,3 (za plecami podwórko), 5,7 (ulica też z tyłu) albo 14,6-16,2 (działka na dwa moduły w głąb).
Szyldy, gzymsy i balkony wystają nad chodnik (obrys `foot` = same ściany)."""
import math

import numpy as np

import cars
from geo import Geo, V

ALL = list(range(8))
GREY = [0, 8, 9, 10, 1]


def corner(w):
    """Szerokości działek narożnych (7,3 i 16,2) - boczna ściana wychodzi na ulicę."""
    return w < 8 or 16 < w < 17


def side_shop(f, h=2.75, sh=.5):
    """Parter bocznej ściany na narożniku: witryna, okno zaplecza i plakat."""
    a = f.w / 2 - .35
    f.shop(-a, -a + f.w * .5, h, f.g.rng.choice([.25, .75]), "frame_dark", sign=True, sh=sh)
    f.win(a - .6, 1.0, 1.0, 1.5, nx=2)


def back(m, floors, y0, fh, n, blind=True):
    """Skromny tył i ściany boczne (przeważnie ślepe) kamienicy."""
    r = m.g.rng
    for i in range(floors):
        y = y0 + fh * i + .85
        m.s.row(n, y, 1.1, 1.5, .4, ny=[.65], extra=None)
        for f in (m.e, m.w):
            if not blind:
                f.row(2, y, 1.1, 1.65, .5, ny=[.66], sur="trim", lint="corn" if i == 0 else None)
            elif r.random() < .45:
                f.win(r.choice([-1, 1]) * f.w * .22, y + .2, .7, 1.0, nx=1)
    m.s.door(0, 1.0, 2.1, .02, "metal_dark", reg=False)
    m.s.pipe(-m.s.w / 2 + .2, .1, y0 + floors * fh)
    m.s.pipe(m.s.w * .12, .1, y0 + floors * fh)


def kamienica(name, w, d, floors=4, slot="plaster", cols=3, shops=2, roof="flat", bay=False, balc="", win="corn",
              gate=False, escape=False, fh=3.15, g0=3.7, tank=False, awning=False, clock=False):
    g = Geo(name)
    x, z = w / 2, d / 2
    H = g0 + fh * floors
    par = {"flat": .55, "tile": .0, "mansard": .1}[roof]
    m = g.mass(-x, x, -z, z, 0, H + par, slot)
    n = m.n
    n.zone(0, "stone" if slot == "brick" else "plaster2")
    n.zone(g0 - .15, slot)
    # parter: witryny + brama na podwórko / klatka
    a, b = -w / 2 + .35, w / 2 - .35
    if gate:
        u = b - .85
        n.door(u, 1.3, 2.4, .02, "door_wood", light=.45, sur="trim", reg=False)
        b -= 2.05
    if shops:
        W = (b - a) / shops
        for i in range(shops):
            n.shop(a + W * i + .12, a + W * (i + 1) - .12, 2.75, g.rng.choice([0, .5, 1]), g.rng.choice(["frame_dark", "frame_brown", "door"]),
                   awning=awning and i == 0, sign=True, sh=.55)
    else:
        for u in ([a + .9 + (b - a - 1.8) * i / 2 for i in range(3)]):
            n.win(u, .95, 1.15, 1.9, ny=[.65], arch=.8, sur="trim")
    n.band(g0 - .15, .22, .16)
    # piętra
    bw = 2.6 if w > 8 else 2.3
    us = [-w / 2 + w * (i + .5) / cols for i in range(cols)]
    mid = cols // 2 if cols % 2 else None
    for f in range(floors):
        y = g0 + fh * f
        top = f == floors - 1
        for i, u in enumerate(us):
            if bay and i == mid and not top:
                continue
            h = 1.85 if not top else 1.6
            k = dict(fr=g.rng.choice(["frame_white"] * 3 + ["frame_brown"]), ny=[.66], sur="trim")
            if win == "arch":
                k.update(arch=1.0 if f == floors - 1 else .35)
            elif win == "corn":
                k.update(lint="tri" if f == 0 else ("corn" if not top else None))
            elif win == "brick":
                k.update(sur=None, lint="trim", ny=3, nx=3)
            has = balc and ((balc == "mid" and i == mid) or (balc == "all" and f % 2 == 0) or (balc == "side" and i != mid)) and not top
            if has and not bay:
                n.balcony(u, y + .15, min(w / cols - .3, 2.1), .85, "bars", "stone", brackets=f > 0 or not shops, junk=g.rng.random() < .35)
            else:
                n.win(u, y + .85, 1.15 if win != "brick" else 1.7, h, extra=g.rng.choice([None, None, None, "box", "ac"]) if not top else None, **k)
        if f and win == "corn":
            n.band(y, .1, .06, ext=False)
    if bay:         # wykusz przez kilka pięter
        y0, y1 = g0 + .1, g0 + fh * (floors - 1) + .1
        k = g.mass(-bw / 2, bw / 2, -z - .8, -z + .1, y0, y1, slot, solid=False)
        g.box(-bw / 2 - .1, bw / 2 + .1, y0 - .2, y0, -z - .9, -z, "trim")
        g.box(-bw / 2 + .3, bw / 2 - .3, y0 - .45, y0 - .2, -z - .6, -z, "trim")
        g.box(-bw / 2 - .1, bw / 2 + .1, y1, y1 + .18, -z - .9, -z, "trim")
        q = [(-bw / 2 + .05, y1 + .18, -z), (-bw / 2 + .05, y1 + .18, -z - .8), (bw / 2 - .05, y1 + .18, -z - .8), (bw / 2 - .05, y1 + .18, -z)]
        for i in range(3):
            g.rail(q[i], q[i + 1], .85)
        for f in range(floors - 1):
            y = g0 + fh * f
            k.n.win(0, y + .85, bw - .8, 1.85, nx=3, ny=[.66], sur="trim")
            for s in (k.e, k.w):
                s.win(.05, y + .85, .5, 1.85, nx=1, ny=[.66])
            if f:
                k.n.band(y, .12, .06)
    if slot == "brick" and win != "corn":
        n.pilasters([-w / 2 + .22, w / 2 - .22], g0, H, .44, .1, "brick", False)
    elif win == "corn":
        n.pilasters([-w / 2 + .2, w / 2 - .2], g0 + .1, H - .1, .4, .08)
    # gzyms koronujący
    n.band(H - .08, .14, .2)
    n.band(H + .06, .18, .42)
    n.dentils(H - .22)
    back(m, floors, g0, fh, max(2, cols - 1), not corner(w))
    if corner(w):
        for f in (m.e, m.w):
            f.zone(0, "stone" if slot == "brick" else "plaster2")
            f.zone(g0 - .15, slot)
            f.band(g0 - .15, .22, .12)
            f.band(H - .08, .3, .16)
            if shops:
                side_shop(f)
            if win == "corn":
                for i in range(1, floors):
                    f.band(g0 + fh * i, .1, .06, ext=False)
    m.s.row(max(2, cols - 1) if False else 1, 1.0, 1.0, 1.2, u0=-w / 2, u1=-w / 4)
    n.pipe(w / 2 - .1, .1, H - .3)
    if roof == "flat":
        g.flat(-x, x, -z, z, H, par, slot, "zinc")
        g.stairhead(x * .4, z * .35, H, 2.2, 2.0, 2.2, slot)
        g.chimney(-x * .6, z * .6, H, H + 1.5, 1.5, .45)
        g.hvac(-x * .35, -z * .1, H)
        g.antenna(x * .75, -z * .3, H, 2.4)
        g.vent(0, z * .4, H)
        if tank:
            g.tank(-x * .25, z * .3, H, 1.15, 2.1)
        if clock:   # attyka z tarczą
            n.box(-1.3, 1.3, H + .2, H + 1.6, -.25, .05, slot, back=True)
            n.box(-1.45, 1.45, H + 1.6, H + 1.75, -.35, .18, "trim", back=True)
            g.cyl(0, H + .95, -z - .02, -z - .12, .5, "white", 20, axis="z")
            g.beam((0, H + .95, -z - .14), (0, H + 1.33, -z - .14), .05, "black")
            g.beam((0, H + .95, -z - .14), (.25, H + .85, -z - .14), .05, "black")
    elif roof == "tile":      # dach dwuspadowy z lukarnami
        rise = d * .36
        m.gable_ends(rise)
        g.gable(-x, x, -z, z, H, rise, "x", .45, .02, "tile")
        for u in ([-w * .25, w * .25] if w > 7 else [0]):
            k = g.mass(u - .7, u + .7, -z + .35, 0, H, H + 1.6, "plaster", solid=False)
            k.gable_ends(.5, "z")
            k.n.win(0, H + .5, .9, 1.0, sur="trim")
            g.gable(u - .7, u + .7, -z + .35, 0, H + 1.6, .5, "z", .12, .15, "tile", th=.1, gutter=False)
        g.chimney(x * .55, z * .2, H + rise * .5, H + rise + .8, 1.3, .45)
        g.chimney(-x * .75, z * .4, H + rise * .4, H + rise + .6, .9, .45)
        g.antenna(0, z * .3, H + rise * .7, 2.2)
    else:                     # mansarda z lukarnami
        y1 = H + 2.7
        zt = -z + .75
        g.poly([V(-x, H + .1, -z), V(x, H + .1, -z), V(x, y1, zt), V(-x, y1, zt)], "shingle", V(0, .3, -1))
        g.poly([V(-x, H + .1, z), V(x, H + .1, z), V(x, y1, -zt), V(-x, y1, -zt)], "shingle", V(0, .3, 1))
        for f in (m.e, m.w):
            f.clip = [(-z, 0), (z, 0), (z, H + .1), (-zt, y1), (zt, y1), (-z, H + .1)]
            f.top = y1
        g.box(-x, x, y1, y1 + .15, zt - .1, -zt + .1, "zinc")
        g.hulls.append([V(s * x, *q) for s in (-1, 1) for q in ((H, -z), (H, z), (y1 + .15, zt), (y1 + .15, -zt))])
        for u in us:
            k = g.mass(-u - .7, -u + .7, -z - .02, zt + .4, H + .1, H + 2.1, "trim", solid=False)
            k.n.win(0, H + .45, 1.0, 1.45, ny=[.66], dep=.08)
            g.box(-u - .82, -u + .82, H + 2.1, H + 2.25, -z - .1, zt + .5, "zinc")
        for s in (-1, 1):
            g.chimney(s * x * .85, z * .1, y1, y1 + 1.3, .5, 1.2)
        g.skylight(0, z * .3, y1 + .15)
    if escape:
        m.n.escape(us[-1] if not gate else us[0], [g0 + .75 + fh * i for i in range(floors)], 2.5, 1.0)
    g.foot = [-x, x, -z, z]
    return g


def loft(name, w, d, floors=4, tank=True, escape=True):
    """Pofabryczny loft: cegła, wielkie okna ze szprosami, schody pożarowe, zbiornik na dachu."""
    g = Geo(name)
    x, z = w / 2, d / 2
    g0, fh = 4.0, 3.6
    H = g0 + fh * floors
    m = g.mass(-x, x, -z, z, 0, H + .8, "brick")
    n = m.n
    c = max(2, round(w / 3.0))
    us = [-w / 2 + w * (i + .5) / c for i in range(c)]
    ww = w / c - .95
    n.pilasters([-w / 2 + w * i / c for i in range(1, c)] + [-w / 2 + .2, w / 2 - .2], 0, H + .3, .45, .14, "brick", False)
    for i, u in enumerate(us):
        if i == c // 2:
            n.door(u, 1.5, 2.4, .02, "metal_dark", light=.6, fr="frame_dark", canopy="metal_dark")
        else:
            n.shop(u - ww / 2, u + ww / 2, 3.0, .5, sign=True, sh=.5)
    for f in range(floors):
        y = g0 + fh * f
        for u in us:
            n.win(u, y + .6, ww, 2.4, "frame_dark", 4 if ww > 2 else 3, 4, "stone", lint="stone", arch=.25 if f == floors - 1 else False, rev="brick")
        m.s.row(c, y + .6, ww * .8, 2.2, fr="frame_dark", nx=3, ny=4, rev="brick", lint="stone")
        for q in (m.e, m.w):
            if corner(w):
                q.row(2, y + .6, 2.3, 2.4, .3, fr="frame_dark", nx=4, ny=4, rev="brick", lint="stone")
            else:
                q.win(g.rng.choice([-1, 1]) * d * .2, y + .9, 1.3, 1.8, "frame_dark", 3, 3, rev="brick", lint="stone")
        n.band(y + .05, .16, .05, "stone", ext=False)
    m.s.door(0, 1.2, 2.2, .02, "metal_dark", reg=False)
    if corner(w):
        for q in (m.e, m.w):
            side_shop(q, 3.0)
            q.band(H + .3, .25, .2, "stone")
    n.band(H + .3, .25, .3, "stone")
    n.dentils(H + .1, d=.26)
    g.flat(-x, x, -z, z, H, .8, "brick", "stone")
    g.stairhead(-x * .5, z * .3, H, 2.6, 2.4, 2.6, "brick")
    if tank:
        g.tank(x * .45, z * .2, H, 1.3, 2.5)
    g.hvac(0, -z * .3, H, 2.0)
    g.vent(-x * .1, z * .6, H, 1.0, .2)
    if escape:
        m.n.escape(us[-1], [g0 + .5 + fh * i for i in range(floors)], 2.6, 1.0)
    g.foot = [-x, x, -z, z]
    return g


def pawilon(name, w, d, up=False, neon=True):
    """Parterowy albo piętrowy pawilon handlowy z rzędem witryn."""
    g = Geo(name)
    x, z = w / 2, d / 2
    h = 4.0
    H = h + (3.2 if up else 0)
    m = g.mass(-x, x, -z, z, 0, H + .5, "plaster")
    n = m.n
    n.zone(0, "plaster2")
    n.zone(h - .4, "plaster")
    k = max(1, round(w / 4.4))
    W = (w - .5) / k
    for i in range(k):
        a = -w / 2 + .25 + W * i
        n.shop(a + .12, a + W - .12, 2.8, g.rng.choice([0, .5, 1]), g.rng.choice(["frame_white", "frame_dark", "door"]), awning=g.rng.random() < .5, sh=.55)
        if i:
            n.box(a - .15, a + .15, 0, 3.0, 0, .08, "stone", skip=("y0",))
    if up:
        c = max(2, round(w / 2.6))
        n.band(h, .16, .12)
        for u in n.row(c, h + .75, 1.7, 1.55, .2, nx=2, sill="trim", fr="frame_dark", rev="frame_dark"):
            pass
        m.s.row(c, h + .8, 1.4, 1.4, .3)
    n.band(H + .1, .4, .2, "door")
    m.s.row(k, 1.4, 1.2, .9, .6)
    m.s.door(0, 1.0, 2.1, .02, "metal_dark", reg=False)
    g.flat(-x, x, -z, z, H, .5, "plaster")
    for i in range(k):
        g.hvac(-x + 1.4 + (w - 2.6) * i / max(1, k - 1), z * .2, H, 1.7)
    g.vent(0, -z * .3, H, .8, .2)
    g.skylight(x * .3, -z * .2, H)
    for q in (m.e, m.w):
        if corner(w):
            q.zone(0, "plaster2")
            q.zone(h - .4, "plaster")
            side_shop(q, 2.8)
            q.band(H + .1, .4, .12, "door")
        if up:
            q.row(2, h + .75, 1.6, 1.5, .4, nx=2, fr="frame_dark", rev="frame_dark")
    if not corner(w):
        m.e.poster(0, 1.2, 2.2)
    if neon:         # pylon na dachu
        for s in (-1.6, 1.6):
            g.beam((s, H, -z + .6), (s, H + 1.4, -z + .6), .09, "metal_dark", "b")
        g.box(-2.6, 2.6, H + .9, H + 1.7, -z + .45, -z + .6, "metal_dark")
        n.quad(-2.5, 2.5, H + .99, H + .99 + .625, -.44, "sign", rnd=.55)
        for q in (H + .93, H + 1.65):
            n.box(-2.55, 2.55, q, q + .04, -.45, -.4, "neon", "d")
    g.foot = [-x, x, -z, z]
    return g


def biurowiec(name, w, d, floors=6, core="concrete", lobby=4.2, fh=3.3, fins=True, podium=0, crown="flat", step=0):
    """Szklany biurowiec: ściana kurtynowa z żebrami, przeszklony hol, technika na dachu.
    podium = ile pięter szerokiej podstawy, step = uskoki u góry (art déco)."""
    g = Geo(name)
    x, z = w / 2, d / 2

    def tower(x0, x1, z0, z1, y0, fl, first):
        y1 = y0 + fl * fh
        m = g.mass(x0, x1, z0, z1, y0, y1 + .6, core, solid=first)
        for f in m.all():
            f.off = True
            n = max(3, round(f.w / 1.5))
            f.quad(-f.w / 2, f.w / 2, y0, y1, 0, "glass_curtain", rnd=.5, uv=(0, n, 0, fl))
            f.box(-f.w / 2, f.w / 2, y1, y1 + .6, -.02, .06, "metal_light")
            for i in range(fl):
                f.box(-f.w / 2, f.w / 2, y0 + fh * i - .12, y0 + fh * i + .3, 0, .06, core)
            if fins:
                for i in range(n + 1):
                    u = -f.w / 2 + f.w * i / n
                    t = .09 if i % 2 else .16
                    f.box(u - t / 2, u + t / 2, y0, y1 + .6, 0, .22 if i % 2 == 0 else .12, "metal_light" if core == "concrete" else core, skip=("y0",))
        g.flat(x0, x1, z0, z1, y1, .6, core, "metal_light")
        return m, y1
    # hol
    m = g.mass(-x, x, -z, z, 0, lobby, core, core=1.0)
    n = m.n
    k = max(3, round(w / 2.6))
    n.hole(-w / 2 + .5, w / 2 - .5, 0, lobby - .7, .8, core)
    n.quad(-w / 2 + .5, w / 2 - .5, 0, lobby - .7, -.8, "glass_shop", rnd=.7, uv=(0, (w - 1) / 3, 0, 1))
    n.frame(-w / 2 + .5, w / 2 - .5, 0, lobby - .7, -.8, .1, .1, "frame_dark", k * 2, [.68], bottom=False)
    for i in range(1, k):
        u = -w / 2 + .5 + (w - 1) * i / k
        n.box(u - .22, u + .22, 0, lobby - .7, -.55, -.05, "stone", back=True)
    n.box(-1.5, 1.5, 2.6, 2.8, -.8, 1.3, "metal_dark")
    n.box(-1.2, 1.2, 2.56, 2.6, -.2, 1.1, "lamp", "d")
    n.frame(-1.0, 1.0, 0, 2.5, -.78, .12, .14, "metal_light", 2, 1, bottom=False)
    g.open.append([0, 1.8, False, -z, 2.5])
    n.sign(0, lobby - .62, .5, "sign", rnd=.2)
    for f in (m.e, m.w, m.s):
        c = max(1, round(f.w / 3.5))
        f.row(c, .9, f.w / c - 1.0, lobby - 2.0, .3, fr="frame_dark", nx=3, sill="stone", rev="frame_dark")
        f.plinth(.5, .06)
    y = lobby
    x0, x1, z0, z1 = -x, x, -z, z
    first = False
    if podium:
        _, y = tower(x0, x1, z0, z1, y, podium, False)
        x0, x1, z0, z1 = x0 + w * .12, x1 - w * .12, z0 + d * .1, z1 - d * .16
        for i in range(4):      # drzewka na tarasie
            u = x0 + (x1 - x0) * (i + .5) / 4
            g.box(u - .4, u + .4, y, y + .45, -z + .45, -z + 1.0, "concrete", "d")
            g.cyl(u, -z + .72, y + .45, y + 1.5, .38, "plant", 7, "d", r1=.1)
        floors -= podium
    if step:
        for i in range(step):
            fl = [floors // 2, floors // 3, floors - floors // 2 - floors // 3][i] if step == 3 else floors // step
            _, y = tower(x0, x1, z0, z1, y, max(1, fl), False)
            if i < step - 1:
                q = min(x1 - x0, z1 - z0) * .11
                x0, x1, z0, z1 = x0 + q, x1 - q, z0 + q, z1 - q
    else:
        _, y = tower(x0, x1, z0, z1, y, floors, False)
    cx, cz, W, D = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    if crown == "spire":
        g.box(cx - W * .25, cx + W * .25, y, y + 3, cz - D * .25, cz + D * .25, core)
        g.box(cx - W * .15, cx + W * .15, y + 3, y + 5, cz - D * .15, cz + D * .15, core)
        g.cyl(cx, cz, y + 5, y + 13, .35, "metal_light", 8, r1=.05)
        g.box(cx - .1, cx + .1, y + 13, y + 13.2, cz - .1, cz + .1, "neon")
    else:
        g.box(cx - W * .3, cx + W * .1, y, y + 2.6, cz - D * .1, cz + D * .35, "corr_grey")
        for i in range(2 if W > 9 else 1):
            g.hvac(cx + W * .28, cz - D * .25 + i * D * .4, y, 2.4, 1.6, 1.5)
        g.hvac(cx - W * .3, cz - D * .28, y, 1.6)
        g.cyl(cx - W * .1, cz + D * .1, y + 2.6, y + 7, .06, "metal_light", 6)
        for q in (3.5, 4.6):
            g.beam((cx - W * .1 - .5, y + q, cz + D * .1), (cx - W * .1 + .5, y + q, cz + D * .1), .05, "metal_light")
        if floors > 7:
            g.cyl(cx + W * .1, cz + D * .2, y, y + .12, min(W, D) * .2, "yellow", 24, "d")
    g.foot = [-x, x, -z, z]
    return g


def blok(name, w, d, floors=5, shops=False, tall=False):
    """Blok z wielkiej płyty: styki płyt, loggie, klatki, pstrokate balkony."""
    g = Geo(name)
    x, z = w / 2, d / 2
    y0, fh = (3.8 if shops else .9), 2.8
    H = y0 + fh * floors
    m = g.mass(-x, x, -z, z, 0, H + .5, "panel")
    n = m.n
    n.zone(0, "plaster2")
    n.zone(y0 - .1, "panel")
    st = max(1, round(w / 8.5))      # klatki
    W = w / st
    for s in range(st):
        c = -w / 2 + W * (s + .5)
        if shops:
            n.shop(c - W / 2 + .25, c - .95, 2.8, .5, sh=.45)
            n.shop(c + .95, c + W / 2 - .25, 2.8, .5, sh=.45, awning=True)
        n.door(c, 1.5, 2.15, .02, "metal_light", fr="frame_dark", glazed=True, canopy="concrete", lamp=True, reg=not shops)
        n.box(c + 1.0, c + 1.35, 1.1, 1.6, 0, .08, "metal_light", "d")
        for f in range(floors):
            y = y0 + fh * f
            if not (f == 0 and not shops):
                n.win(c, y - .5, 1.1, 1.2, sill="concrete")
            for q in (-1, 1):
                a = c + q * W * .32
                if f == 0 and not shops:
                    n.win(a, y + .8, 2.0, 1.4, nx=3)
                    continue
                n.balcony(a, y + .05, W * .3, 1.0, "solid", panel=g.rng.choice(["plaster2", "plaster2", "door", "white", "corr"]), junk=g.rng.random() < .75, door=False)
                n.win(a - .55, y + .1, .85, 2.1, nx=1, sill=None)
                n.win(a + .5, y + .85, 1.1, 1.35, extra=None)
    for f in range(floors):
        y = y0 + fh * f
        m.s.row(max(3, round(w / 2.7)), y + .85, 1.5, 1.4, .3)
        for q in (m.e, m.w):
            if d < 9 and corner(w):
                q.row(2, y + .85, 1.5, 1.35, .5)
            else:
                q.win(0, y + .85, .9, 1.35)
            if d > 9:
                q.win(-d * .3, y + .85, 1.3, 1.35)
                q.win(d * .3, y + .85, 1.3, 1.35)
        for q in (m.e, m.w, m.s):
            q.band(y - .03, .05, .015, "concrete", ext=False)
    for s in range(st):
        g.stairhead(-w / 2 + W * (s + .5), z * .3, H, 2.6, 2.6, 2.3, "plaster2")
        g.vent(-w / 2 + W * (s + .2), 0, H, .7, .16)
        g.vent(-w / 2 + W * (s + .8), 0, H, .7, .16)
        g.antenna(-w / 2 + W * (s + .75), z * .5, H, 2.8)
    if tall:
        g.hvac(0, -z * .4, H, 2.4, 1.4, 1.4)
    if shops:
        for q in (m.e, m.w):
            q.zone(0, "stone")
            q.zone(y0 - .2, "panel")
            q.win(-q.w * .28, .8, 2.0, 1.7, "frame_dark", 3)
            q.poster(q.w * .24, .7, 2.1)
    else:
        m.e.poster(0 if d < 9 else -d * .15, 1.0, 2.4)
    g.flat(-x, x, -z, z, H, .5, "panel")
    g.foot = [-x, x, -z, z]
    return g


def hotel(name, w, d, floors=6):
    """Hotel z pionowym neonem, markizą nad wejściem i rzędami okien z klimatyzatorami."""
    g = Geo(name)
    x, z = w / 2, d / 2
    g0, fh = 4.4, 3.0
    H = g0 + fh * floors
    m = g.mass(-x, x, -z, z, 0, H + .9, "brick")
    n = m.n
    n.zone(0, "stone")
    n.zone(g0, "brick")
    n.zone(H - fh + .1, "plaster")
    n.door(0, 2.2, 2.5, .02, "door_wood", light=.8, fr="frame_brown", glazed=True, sur="trim")
    n.box(-2.3, 2.3, 3.0, 3.45, 0, 1.5, "door")
    n.box(-2.2, 2.2, 2.95, 3.0, .1, 1.4, "lamp", "d")
    for v in (3.02, 3.4):
        n.box(-2.34, 2.34, v, v + .05, 0, 1.54, "neon", "d")
    n.quad(-1.4, 1.4, 3.06, 3.41, 1.505, "sign", rnd=.95)
    c = max(4, round(w / 2.7) // 2 * 2)
    us = [-w / 2 + w * (i + .5) / c for i in range(c)]
    for u in us:
        if abs(u) > 2.4:
            n.win(u, .8, 1.7, 2.5, "frame_brown", 2, [.7], arch=.5, sur="trim")
    n.band(g0 - .1, .3, .2)
    for f in range(floors):
        y = g0 + fh * f + .8
        for i, u in enumerate(us):
            n.win(u, y, 1.25, 1.65, ny=2, lint="stone" if f < floors - 1 else None, sur="trim" if f == floors - 1 else None, extra="ac" if g.rng.random() < .4 else None)
        m.s.row(c, y, 1.1, 1.5, ny=2)
        for q in (m.e, m.w):
            q.row(2, y, 1.1, 1.5, .6, ny=2, lint="stone")
    for q in (m.e, m.w):
        q.zone(0, "stone")
        q.zone(g0, "brick")
        q.row(2, .8, 1.6, 2.5, .6, fr="frame_brown", ny=[.7], arch=.5, sur="trim")
        q.band(g0 - .1, .3, .14)
        q.band(H + .3, .25, .2)
    n.band(H - fh + .05, .15, .12)
    n.band(H + .3, .25, .45)
    n.dentils(H + .12, d=.3)
    g.flat(-x, x, -z, z, H, .9, "brick", "stone")
    # pionowy szyld
    u = -(x - .9)
    g.box(u - .12, u + .12, g0 + 1.2, H - 1.5, -z - 1.35, -z - .25, "door")
    for s in (-1, 1):
        for q in range(int((H - g0 - 3.4) / .55)):
            g.box(u + s * .12 - .02, u + s * .12 + .02, g0 + 1.5 + q * .55, g0 + 1.8 + q * .55, -z - 1.0, -z - .6, "neon", "d")
    for v in (g0 + 1.5, H - 1.9):
        g.box(u - .05, u + .05, v, v + .1, -z - .3, -z, "metal_dark")
    for i in range(3):
        g.hvac(-x * .6 + i * x * .6, z * .2, H, 1.8)
    g.tank(x * .75, z * .1, H, 1.0, 1.8)
    g.stairhead(-x * .15, z * .45, H, 2.6, 2.0, 2.4, "brick")
    m.s.door(0, 1.2, 2.2, .02, "metal_dark", reg=False)
    g.foot = [-x, x, -z, z]
    return g


def bank(name, w, d):
    """Klasycystyczny bank / urząd: kolumnada, fronton, kopułka zegarowa."""
    g = Geo(name)
    x, z = w / 2, d / 2
    H = 10.0
    m = g.mass(-x, x, -z + 1.5, z, 0, H + .8, "stone")
    n = m.n
    pw = w * .29      # pół szerokości portyku
    g.box(-pw, pw, 0, .34, -z, -z + 1.5, "stone", skip=("y0",))
    g.box(-pw + .3, pw - .3, 0, .17, -z - .3, -z, "stone", skip=("y0",))
    for i in range(6):
        u = -pw + .45 + (2 * pw - .9) * i / 5
        g.cyl(u, -z + .5, .34, 7.6, .36, "trim", 16, r1=.29, cap=False)
        g.box(u - .45, u + .45, .34, .6, -z + .05, -z + .95, "trim")
        g.box(u - .42, u + .42, 7.6, 7.95, -z + .08, -z + .92, "trim")
        g.solid(u - .35, u + .35, -z + .15, -z + .85, 7.6)
    g.box(-pw - .15, pw + .15, 7.95, 8.9, -z - .05, -z + 1.6, "trim")
    g.poly([V(-pw - .3, 8.9, -z - .1), V(pw + .3, 8.9, -z - .1), V(0, 10.9, -z - .1)], "stone", V(0, 0, -1))
    g.gable(-pw - .3, pw + .3, -z, z * .2, 8.9, 2.0, "z", .12, .2, "copper", gutter=False)
    n.quad(-2.8, 2.8, 8.07, 8.77, 1.56, "sign", rnd=.88)
    g.cyl(0, 9.7, -z - .1, -z - .2, .5, "white", 20, axis="z")
    g.beam((0, 9.7, -z - .22), (0, 10.05, -z - .22), .05, "black")
    g.beam((0, 9.7, -z - .22), (.25, 9.6, -z - .22), .05, "black")
    n.door(0, 1.8, 2.9, .34, "door_wood", light=.8, sur="trim", reg=False)
    g.open.append([0, 1.8, False, -z, 2.9])
    for u in (-pw * .6, pw * .6):
        n.win(u, 1.2, 1.3, 2.6, "frame_brown", 2, [.7], sur="trim", lint="tri")
        n.win(u, 5.2, 1.3, 1.9, "frame_brown", 2, 2, sur="trim")
    n.win(0, 5.2, 1.3, 1.9, "frame_brown", 2, 2, sur="trim")
    k = 2 if w > 15 else 1
    for s in (-1, 1):
        a, b = sorted((s * (pw + .5), s * w / 2))
        n.row(k, 1.2, 1.2, 2.6, .0, a, b, fr="frame_brown", ny=[.7], sur="trim", lint="corn")
        n.row(k, 5.2, 1.2, 1.9, .0, a, b, fr="frame_brown", ny=2, sur="trim")
    for f, c in ((m.s, 5), (m.e, 2), (m.w, 2)):
        f.row(c, 1.2, 1.2, 2.4, .4, fr="frame_brown", ny=[.7], sur="trim")
        f.row(c, 5.2, 1.2, 1.9, .4, fr="frame_brown", ny=2, sur="trim")
    for f in m.all():
        f.plinth(.8, .12, gaps=[(-1.1, 1.1)] if f is n else ())
        f.band(4.3, .25, .12)
        f.band(9.2, .3, .3)
    g.flat(-x, x, -z + 1.5, z, H, .8, "stone", "stone")
    for s in (-1, 1):
        g.cyl(s * x * .8, -z + 2.4, H, H + 5, .05, "metal_light", 6)
        g.box(s * x * .8 + .05, s * x * .8 + 1.5, H + 4, H + 4.9, -z + 2.39, -z + 2.41, "red", "d")
    g.hvac(x * .5, z * .5, H, 2)
    g.foot = [-x, x, -z, z]
    return g


def kino(name, w, d):
    """Kino / teatr: zaokrąglona markiza z żarówkami, plakaty, pionowy neon."""
    g = Geo(name)
    x, z = w / 2, d / 2
    H = 9.5
    m = g.mass(-x, x, -z, z, 0, H + .5, "plaster", core=1.4)
    n = m.n
    n.zone(0, "stone")
    n.zone(3.6, "plaster")
    c = g.mass(-w * .2, w * .2, -z - .01, 0, 3.6, H + 3.2, "plaster2", solid=False)
    g.lids[-1][5] = -z + .3        # nad dachem to sama ściana frontowa, z tyłu pusta
    n.hole(-w * .22, w * .22, 0, 3.3, 1.2, "stone")
    n.quad(-w * .22, w * .22, 0, 3.3, -1.2, "glass_shop", rnd=.9, uv=(0, w * .44 / 3, 0, 1))
    n.frame(-w * .22, w * .22, 0, 3.3, -1.2, .1, .1, "copper", 8, [.7], bottom=False)
    n.box(-.7, .7, 0, 1.1, -.9, -.2, "door", back=True)
    n.box(-.65, .65, 1.1, 2.3, -.85, -.25, "glass", back=True, rnd=.95)
    n.box(-.75, .75, 2.3, 2.45, -.95, -.15, "copper", back=True)
    g.open.append([w * .12, 1.6, False, -z, 2.4])
    n.box(-w * .26, w * .26, 3.45, 4.5, 0, 1.55, "white")
    n.box(-w * .26, w * .26, 3.42, 3.45, 0, 1.55, "lamp", "d")
    for v in (3.42, 4.46):
        n.box(-w * .265, w * .265, v, v + .08, 0, 1.6, "neon")
    n.quad(-3.4, 3.4, 3.55, 4.4, 1.555, "sign", rnd=.65)
    for s in (-1, 1):
        n.poster(s * w * .34, .9, 2.2)
        n.poster(s * w * .43, .9, 2.2) if w > 15 else None
        for i in range(4):
            u = s * (w * .24 + i * w * .065)
            n.box(u - .12, u + .12, 4.6, H - .4, 0, .16, "trim", skip=("y0",))
    for i in range(5):
        u = -w * .16 + w * .32 * i / 4
        c.n.box(u - .1, u + .1, 4.7, H + 2.9, 0, .18, "trim")
        c.n.box(u - .03, u + .03, 4.9, H + 2.7, .18, .22, "neon", "d")
    c.n.band(H + 3.2, .2, .15)
    n.band(H + .35, .2, .15)
    g.flat(-x, x, -z, z, H, .5, "plaster")
    g.box(-x * .8, x * .8, H, H + 1.8, 0, z - .4, "corr_grey")
    g.hvac(-x * .7, -z * .4, H, 2.2)
    g.hvac(x * .7, -z * .4, H, 2.2)
    for f in (m.e, m.w):
        f.plinth(.6)
        f.pilasters([-d * .3, 0, d * .3], 0, H, .4, .12, "plaster2", False)
    m.e.door(d * .15, 1.6, 2.2, .02, "metal_dark", reg=False)
    m.s.door(0, 1.8, 2.3, .02, "metal_dark", reg=False)
    m.s.row(4, 6.5, 1.0, .8, .5)
    g.foot = [-x, x, -z, z]
    return g


def auto(g, x, z, y, way, floor, rnd=.99):
    """Zaparkowane auto (modele: tools/buildings/cars.py), przodem w stronę way = (dx, dz), z miękkim cieniem na posadzce `floor`.
    Same auta idą do katalogu, bo siatki są wspólne dla wszystkich miejsc. Zwraca (pół szerokości, pół długości)."""
    models = cars.load()
    if not g.bag:                              # po kolei z potasowanej talii: obok siebie nie stoją dwa takie same
        g.bag = sorted(models)
        g.rng.shuffle(g.bag)
    name = g.bag.pop()
    v = models[name][0]
    x += g.rng.uniform(-.12, .12)
    z += g.rng.uniform(-.12, .12)
    t = math.atan2(way[0], way[1]) + g.rng.uniform(-.03, .03)
    g.cars.append([name, g.rng.randrange(100), round(x, 2), round(y, 3), round(z, 2), round(t, 3), rnd > .9])
    M = np.array([[math.cos(t), 0, math.sin(t)], [0, 1, 0], [-math.sin(t), 0, math.cos(t)]])
    # cień: posadzka przyciemniona pod autem, jaśniejąca ku brzegom (UV2 = 50, jasność)
    hx, hz = np.abs(v[:, :, 0]).max(), np.abs(v[:, :, 2]).max()
    at = lambda a, b: (M @ V(a, 0, b)) + V(x, y + .006, z)
    I = [(-hx + .3, -hz + .35), (hx - .3, -hz + .35), (hx - .3, hz - .35), (-hx + .3, hz - .35)]
    O = [(-hx - .28, -hz - .28), (hx + .28, -hz - .28), (hx + .28, hz + .28), (-hx - .28, hz + .28)]
    g.poly([at(*c) for c in I], floor, V(0, 1, 0), "d", rnd, [(50, .30)] * 4)
    for i in range(4):
        j = (i + 1) % 4
        g.poly([at(*I[i]), at(*I[j]), at(*O[j]), at(*O[i])], floor, V(0, 1, 0), "d", rnd, [(50, .30)] * 2 + [(50, 1.0)] * 2)
    return hx, hz


def parking(name, w, d, floors=4):
    """Parking wielopoziomowy: stropy na słupach, w środku lampy, linie i auta wokół trzonu z rampą, wieża schodów.
    Zamknięty: we wjeździe za szlabanem stoją opuszczone kraty rolowane, nad murkami parteru jest siatka."""
    g = Geo(name)
    x, z = w / 2, d / 2
    fh = 2.9
    H = fh * floors + .4
    sx = x - 3.0
    ey, ez = sx - .4, -z + 4.5            # prawy słup wjazdu, tył wieży schodów
    cx, cz = x - 5.75, z - 5.75           # trzon: rampa zamknięta ścianami
    g.bag = []
    IN = .99                              # środek świeci odbitym światłem lamp (shader)
    u0, u1 = -x + w * .3 + .3, ey         # wjazd
    gz = -z + 1.4                         # kraty we wjeździe
    # kolizje: cała bryła prócz wnęki wjazdu
    g.solid(-x, x, -z, z, fh * floors, fh - .3)
    g.lid(sx, x, 1.0, H + 2.4, -z, ez)
    g.solid(-x, x, gz - .05, z, fh - .3)
    g.solid(-x, u0, -z, gz, fh - .3)
    g.solid(u1, x, -z, gz, fh - .3)
    m = g.mass(sx, x, -z, ez, 0, H + 2.8, "plaster", solid=False)
    m.n.door(0, 1.2, 2.15, .02, "metal_dark", fr="frame_dark", canopy="metal_dark", light=.4)
    m.n.win(0, 3.2, 1.6, H - 1.6, "frame_dark", 2, floors * 2, glass="glass_block", sill=None, rev="frame_dark")
    m.e.win(0, 3.2, 1.4, H - 1.6, "frame_dark", 2, floors * 2, glass="glass_block", sill=None, rev="frame_dark")
    g.flat(sx, x, -z, ez, H + 2.4, .4, "plaster")
    # trzon: jasny beton, na nim pas w kolorze firmy; od frontu brama na rampę i winda
    g.box(-cx, cx, 0, fh * floors - .3, -cz, cz, "plaster", skip=("y0", "y1"), rnd=IN)
    for i in range(floors):
        y, zz = fh * i, -cz - .015
        for a, b in ((-cx - .015, -cx + .25), (-.35, .75), (2.65, cx + .015)):
            g.box(a, b, y + 1.0, y + 1.35, zz, zz + .1, "door", "d", skip=("y0", "y1", "z1"), rnd=IN)
        for a, b, c, e in ((-cx - .015, -cx, zz, -zz), (cx, cx + .015, zz, -zz), (-cx - .015, cx + .015, cz, -zz)):
            g.box(a, b, y + 1.0, y + 1.35, c, e, "door", "d", skip=("y0", "y1"), rnd=IN)
        a, b = -cx + .4, -.5                          # brama
        g.box(a, b, y, y + 2.15, zz - .03, zz, "garage", "d", skip=("y0", "z1"), rnd=IN)
        for q0, q1 in ((a - .14, a), (b, b + .14)):
            for k in range(5):
                g.box(q0, q1, y + k * .43, y + k * .43 + .43, zz - .09, zz, "black" if k % 2 else "yellow", "d", skip=("y0", "y1", "z1"), rnd=IN)
        g.box(a - .14, b + .14, y + 2.15, y + 2.27, zz - .09, zz, "metal_dark", "d", skip=("z1",))
        g.cyl((a + b) / 2, zz - .06, y + 2.31, y + 2.42, .06, "neon", 8, "d")
        a, b = .95, 2.35                              # winda
        g.box(a - .1, b + .1, y, y + 2.2, zz - .05, zz, "metal_dark", "d", skip=("y0", "z1"))
        for q0, q1 in ((a, (a + b) / 2 - .01), ((a + b) / 2 + .01, b)):
            g.box(q0, q1, y + .02, y + 2.1, zz - .07, zz - .05, "metal_light", "d", skip=("y0", "z1"), rnd=IN)
        g.box(b + .2, b + .3, y + 1.05, y + 1.25, zz - .03, zz, "metal_light", "d", skip=("z1",))
        g.box(.42, .72, y + .15, y + .7, zz - .16, zz, "red", "d", skip=("z1",), rnd=IN)      # gaśnica w skrzynce
    g.box(-x + .1, x - .1, -.3, .03, -z + .1, z - .1, "bitumen", skip=("y0",), rnd=IN)       # posadzka parteru

    def bay(i, y, px, pz, way):
        """Miejsce: linie, czasem auto."""
        dx, dz = way
        if i < floors:
            for s in (-1.25, 1.25):
                a, b = V(px - dz * s, 0, pz + dx * s), V(dx, 0, dz)
                p0, p1, t = a - b * 2.1, a + b * 2.3, V(-dz, 0, dx) * .05
                g.poly([p0 - t + V(0, y + .012, 0), p1 - t + V(0, y + .012, 0), p1 + t + V(0, y + .012, 0), p0 + t + V(0, y + .012, 0)], "white", V(0, 1, 0), "d", IN)
        if g.rng.random() < (.62 if i else .72):
            f = 1 if g.rng.random() < .6 else -1
            hx, hz = auto(g, px, pz, y, (dx * f, dz * f), "concrete" if i else "bitumen", .99 if i < floors else .5)
            if i == floors:                           # na dach da się wejść, więc auta tam muszą być twarde
                hx, hz = (hz, hx) if dx else (hx, hz)
                g.lid(px - hx, px + hx, y, y + 1.35, pz - hz, pz + hz)
    for i in range(floors + 1):
        y = fh * i if i else .03
        if i:
            for a, b, c, e, skip in ((-x, sx, -z, ez, ("x1", "z1")), (-x, x, ez, z, ())):      # bez wieży schodów
                g.box(a, b, y - .3, y, c, e, "concrete", skip=skip + ("y0", "y1"))
                g.poly([V(a, y - .3, c), V(b, y - .3, c), V(b, y - .3, e), V(a, y - .3, e)], "concrete", V(0, -1, 0), rnd=IN)
                g.poly([V(a, y, c), V(b, y, c), V(b, y, e), V(a, y, e)], "concrete", V(0, 1, 0), rnd=IN if i < floors else 0)
            for a, b, c, e in ((-x, sx, -z, -z + .16), (-x, x, z - .16, z), (-x, -x + .16, -z, z), (x - .16, x, ez, z)):
                g.box(a, b, y, y + .95, c, e, "concrete")
                if i == floors:
                    g.lid(a, b, y, y + .95, c, e)
                g.box(a - .02, b + .02, y + .55, y + .75, c - .02, e + .02, "door", "d")
        for k in range(5):                            # od frontu; na parterze tu jest wjazd
            u = -x + 2.0 + k * 2.6
            if (i and u + 1.2 < sx) or u < -x + 3:
                bay(i, y, u, -z + 2.75, (0, -1))
        for k in range(6):
            bay(i, y, -x + 2.3 + k * 2.65, z - 2.75, (0, 1))
        for k in range(2):
            bay(i, y, -x + 2.75, -1.35 + k * 2.65, (-1, 0))
            bay(i, y, x - 2.75, -1.35 + k * 2.65, (1, 0))
        if i < floors:                                # świetlówki pod stropem
            t = fh * (i + 1) - .3
            for c in (-z + 2.3, z - 2.4):             # tryskacze i przewód wentylacji
                g.box(-x + .3, (sx if c < 0 else x) - .3, t - .17, t - .10, c, c + .07, "red", "d", skip=("x0", "x1"), rnd=IN)
            g.box(-x + .3, x - .3, t - .34, t - .04, z - 3.4, z - 2.9, "metal_light", "d", skip=("x0", "x1"), rnd=IN)
            for a, b, c, e in ((-x + 1.5, sx - 1.2, -z + 1.3, 0), (-x + 1.5, x - 1.5, z - 1.3, 0), (-x + 1.3, 0, -z + 3.6, z - 3.2), (x - 1.3, 0, ez + 1.0, z - 3.2)):
                if e == 0:
                    n = max(2, round((b - a) / 4.2))
                    for k in range(n):
                        q = a + (b - a) * (k + .5) / n
                        g.box(q - .75, q + .75, t - .07, t, c - .07, c + .07, "lamp", "b", skip=("y1",))
                else:
                    for k in range(2):
                        q = c + (e - c) * (k + .5) / 2
                        g.box(a - .07, a + .07, t - .07, t, q - .75, q + .75, "lamp", "b", skip=("y1",))
    # słupy
    nx = max(4, round(w / 4.2))
    for i in range(nx + 1):
        u = -x + .25 + (w - .5) * i / nx
        for zz in (-z + .3, z - .3):
            if zz < 0 and (u > sx or -x + w * .3 < u < ey):
                continue                              # wjazd bez słupa pośrodku
            g.box(u - .22, u + .22, 0, H, zz - .22, zz + .22, "concrete", skip=("y0", "y1"))
    for i in range(1, 4):
        zz = -z + d * i / 4
        for u in (-x + .25, x - .25):
            if u > 0 and zz < ez:
                continue
            g.box(u - .22, u + .22, 0, H, zz - .22, zz + .22, "concrete", skip=("y0", "y1"))
    for a, b, c, e in ((-x, x, z - .16, z), (-x, -x + .16, -z, z), (x - .16, x, ez, z), (-x, u0 - .3, -z, -z + .16)):
        g.box(a, b, 0, 1.05, c, e, "concrete", skip=("y0",))
    # wjazd: belka z ograniczeniem wysokości, budka na wysepce, dwa szlabany
    for u in (u0 - .1, u1 + .12):
        g.box(u - .2, u + .2, 0, fh - .3, -z, gz + .1, "concrete", skip=("y0", "y1"))
        for k in range(4):                            # narożnik w pasy, żeby nikt o niego nie obtarł
            g.box(u - .215, u + .215, .12 + k * .24, .36 + k * .24, -z - .015, -z + .22, "black" if k % 2 else "yellow", "d", skip=("y0",))
    g.box(u0, u1, 2.2, 2.55, -z - .06, -z + .1, "yellow")
    g.solid(u0, u1, -z - .06, -z + .1, 2.6, 2.2)
    for i in range(int((u1 - u0) / .5)):
        g.box(u0 + i * .5, u0 + i * .5 + .25, 2.2, 2.55, -z - .07, -z - .05, "black", "d")
    um = (u0 + u1) / 2
    iz0, iz1 = -z + .5, -z + 3.3
    g.box(um - .62, um + .62, 0, .16, iz0, iz1, "concrete", skip=("y0",))
    g.box(um - .64, um + .64, .10, .165, iz0 - .02, iz1 + .02, "yellow", "d", skip=("y0", "y1"))
    bz0, bz1 = iz0 + 1.15, iz1 - .15                  # budka
    g.box(um - .5, um + .5, .16, 1.05, bz0, bz1, "door", skip=("y0",))
    g.box(um - .47, um + .47, 1.05, 1.95, bz0 + .03, bz1 - .03, "glass", rnd=.1, skip=("y0", "y1"))
    for a in (-1, 1):
        for c in (bz0 + .04, bz1 - .04):
            g.box(um + a * .47 - .04, um + a * .47 + .04, 1.05, 1.95, c - .04, c + .04, "frame_dark", "d")
    g.box(um - .6, um + .6, 1.95, 2.07, bz0 - .1, bz1 + .1, "metal_dark")
    g.solid(um - .62, um + .62, iz0, iz1, 2.07)
    for a, b in ((um - .42, u0 + .95), (um + .42, u1 - .95)):       # ramię od słupka przy budce; obok zostaje przejście dla pieszych
        zz = iz0 + .5
        s = 1 if b > a else -1
        g.box(a - .16, a + .16, .16, 1.15, zz - .18, zz + .18, "yellow", skip=("y0",))
        n = 8
        for k in range(n):
            q0, q1 = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
            g.box(min(q0, q1), max(q0, q1), .95, 1.06, zz - .27, zz - .21, "red" if k % 2 else "white")
        g.box(min(a, a - s * .5), max(a, a - s * .5), .9, 1.1, zz - .28, zz - .2, "metal_dark", "d")
        g.cyl((a + b) / 2, zz - .24, .93, 1.08, .09, "red", 8, "d")
        g.box(b - .05, b + .05, 0, .95, zz - .29, zz - .19, "metal_light", "d", skip=("y0",))      # podpórka
        g.solid(min(a, b), max(a, b), zz - .3, zz - .18, 1.1, .2)
        # strzałka na jezdni
        c = (a + b) / 2 + s * .1
        f = -s
        P = lambda u, v: V(c + u, .045, zz + 2.6 + v * f)
        g.poly([P(-.09, -.9), P(.09, -.9), P(.09, .2), P(-.09, .2)], "white", V(0, 1, 0), "d")
        g.poly([P(-.3, .2), P(.3, .2), P(0, .85)], "white", V(0, 1, 0), "d")
    # kraty rolowane w obu pasach: kaseta u góry, prowadnice, gęste pręty z łącznikami
    def lattice(p, q, y0, y1, dv, dh, t):
        """Ażurowa ścianka od p do q (x, z): pręty pionowe co dv, poziome co dh, grubości t."""
        L = math.hypot(q[0] - p[0], q[1] - p[1])
        e = ((q[0] - p[0]) / L, (q[1] - p[1]) / L)
        ax = "x" if abs(e[0]) > .5 else "z"

        def bar(a, b, v0, v1, k, skip):
            c0, c1 = sorted((p[0] + e[0] * a, p[0] + e[0] * b)), sorted((p[1] + e[1] * a, p[1] + e[1] * b))
            if ax == "x":
                g.box(c0[0], c0[1], v0, v1, p[1] - k, p[1] + k, "metal_light", "d", skip=skip)
            else:
                g.box(p[0] - k, p[0] + k, v0, v1, c1[0], c1[1], "metal_light", "d", skip=skip)
        n = max(1, round((y1 - y0) / dh))
        for i in range(n + 1):
            v = y0 + (y1 - y0) * i / n
            bar(0, L, v - t / 2, v + t / 2, t / 2, ("x0", "x1") if ax == "x" else ("z0", "z1"))
        n = max(1, round(L / dv))
        for i in range(n + 1):
            bar(L * i / n - t * .4, L * i / n + t * .4, y0, y1, t * .4, ("y0", "y1"))
    g.box(um - .12, um + .12, .16, fh - .3, gz - .08, gz + .08, "metal_dark", skip=("y0", "y1"))
    for a, b in ((u0 + .1, um - .12), (um + .12, u1 - .08)):
        for q0, q1 in ((a, a + .07), (b - .07, b)):
            g.box(q0, q1, 0, 2.2, gz - .06, gz + .06, "metal_dark", "d", skip=("y0",))
        g.box(a, b, 2.2, fh - .3, gz - .2, gz + .18, "metal_dark", skip=("y1",))
        inner = um - .62 if a < um else um + .62      # nad wysepką krata kończy się wyżej
        lo, hi = (a + .07, inner) if a < um else (inner, b - .07)
        g.box(lo, hi, .03, .13, gz - .035, gz + .035, "yellow", "d")
        lattice((lo, gz), (hi, gz), .13, 2.2, .15, .09, .02)
        lo, hi = (inner, b - .07) if a < um else (a + .07, inner)
        g.box(lo, hi, .17, .25, gz - .035, gz + .035, "yellow", "d")
        lattice((lo, gz), (hi, gz), .25, 2.2, .15, .09, .02)
    # siatka nad murkami parteru, między słupami
    cu = [-x + .25 + (w - .5) * i / nx for i in range(nx + 1)]
    cv = [-z + .3] + [-z + d * i / 4 for i in range(1, 4)] + [z - .3]
    runs = [((a + .22, z - .08), (b - .22, z - .08)) for a, b in zip(cu, cu[1:])]
    front = [q for q in cu if q < u0 - .3] + [u0 - .1]
    runs += [((a + .22, -z + .08), (b - .22, -z + .08)) for a, b in zip(front, front[1:])]
    runs += [((-x + .08, a + .22), (-x + .08, b - .22)) for a, b in zip(cv, cv[1:])]
    side = [ez - .22] + [q for q in cv if q > ez]
    runs += [((x - .08, a + .22), (x - .08, b - .22)) for a, b in zip(side, side[1:])]
    for p, q in runs:
        if abs(p[0] - q[0]) + abs(p[1] - q[1]) > .4:
            lattice(p, q, 1.07, fh - .32, .13, .38, .018)
    f = g.mass(-x, sx, -z, -z + 1, H - .1, H - .05, "concrete", solid=False)
    f.n.sign(0, fh * floors + 1.0, .75, "sign", rnd=.4)
    g.open.append([round(um, 2), round(min(5.0, u1 - u0), 2), True, -z, 2.3])
    for i in range(3):
        g.cyl(-x + w * (i + .5) / 4, 0, H, H + 4, .07, "metal_dark", 6, "d")
        g.box(-x + w * (i + .5) / 4 - .5, -x + w * (i + .5) / 4 + .5, H + 3.9, H + 4, -.15, .15, "lamp", "d")
    g.foot = [-x, x, -z, z]
    return g


def market(name, w, d):
    """Osiedlowy supermarket: wysoki portal, witryny, wózki, rampa z tyłu."""
    g = Geo(name)
    x, z = w / 2, d / 2
    H = 5.4
    m = g.mass(-x, x, -z + 1.2, z, 0, H + .5, "panel")
    n = m.n
    n.zone(0, "brick")
    n.zone(1.0, "panel")
    a = w * .16
    n.shop(-w / 2 + .6, a - .5, 3.0, 1.0, "frame_dark", sign=False)
    p = g.mass(-w / 2 + .4, -a + .8, -z, -z + 1.3, 0, H + 1.5, "door", core=.7)
    p.n.hole(-p.n.w / 2 + .5, p.n.w / 2 - .5, 0, 3.2, .5, "white", floor=False)
    p.n.quad(-p.n.w / 2 + .5, p.n.w / 2 - .5, 0, 3.2, -.5, "glass_shop", rnd=.8, uv=(0, 1.4, 0, 1))
    p.n.frame(-p.n.w / 2 + .5, p.n.w / 2 - .5, 0, 3.2, -.5, .1, .08, "frame_white", 4, [.7], bottom=False)
    p.n.sign(0, 4.5, .62, "sign", maxw=p.n.w - .3)
    p.n.reg(0, 1.8, False, 2.3)
    g.box(-w / 2 + .6 + p.n.w, x, 3.3, 3.5, -z, -z + 1.3, "metal_dark")
    for u in (x - .3, x * .5, 0):
        g.box(u - .08, u + .08, 0, 3.3, -z + .1, -z + .26, "metal_light", skip=("y0",))
    for i in range(6):       # wózki
        q = x - 1.2 - i * .28
        g.box(q - .02, q + .02, .3, .95, -z + .45, -z + 1.0, "metal_light", "d")
        g.box(q, q + .28, .9, .95, -z + .45, -z + .5, "red", "d")
    n.quad(-w / 2 + 1, -w / 2 + 1 + 5.6, 4.0, 4.7, .03, "sign", rnd=.3)
    n.band(H + .2, .3, .1, "door")
    for f in (m.e, m.w):
        f.zone(0, "brick")
        f.zone(1.0, "panel")
        f.band(H + .2, .3, .1, "door")
        f.row(4, 4.0, 1.6, .7, 1, fr="frame_dark", rev="frame_dark")
        f.pilasters([-f.w / 2 + f.w * i / 4 for i in range(1, 4)], 0, H, .3, .08, "concrete", False)
    m.w.poster(0, 1.1, 2.4)
    m.s.garage(-w * .25, 3.0, 3.0, reg=False)
    m.s.garage(w * .05, 3.0, 3.0, reg=False)
    m.s.door(w * .3, 1.0, 2.1, .02, "metal_dark", reg=False)
    g.flat(-x, x, -z + 1.2, z, H, .5, "panel")
    for i in range(3):
        for j in range(2):
            g.skylight(-x * .6 + i * x * .6, -z * .2 + j * z * .6, H, 2.0, 1.4)
        g.hvac(-x * .3 + i * x * .55, z * .72, H, 2.2, 1.4, 1.3)
    g.foot = [-x, x, -z, z]
    return g


C = dict(kind="com", walls=ALL, roofs=[0, 1, 4, 5])
O = dict(kind="com", walls=GREY, roofs=[4])
MODELS = [
    # jeden moduł
    ("kamienica_stiuk", lambda n: kamienica(n, 8.9, 7.3, 4, roof="mansard", bay=True), C),
    ("kamienica_balkony", lambda n: kamienica(n, 8.9, 7.3, 4, balc="side", gate=True, shops=1, clock=True), C),
    ("kamienica_ceglana", lambda n: kamienica(n, 8.9, 7.3, 3, "brick", 3, 2, "tile", win="arch", awning=True), C),
    ("kamienica_nowojorska", lambda n: kamienica(n, 8.9, 7.3, 5, "brick", 3, 1, "flat", win="corn", gate=True, escape=True, tank=True), C),
    ("kamienica_niska", lambda n: kamienica(n, 8.9, 7.3, 2, "plaster", 3, 2, "tile", win="plain", awning=True), C),
    ("kamienica_waska", lambda n: kamienica(n, 7.3, 7.3, 4, "plaster", 3, 1, "mansard", balc="mid", win="corn"), C),
    ("kamienica_waska_cegla", lambda n: kamienica(n, 7.3, 7.3, 3, "brick", 2, 1, "flat", win="brick", awning=True, clock=True), C),
    ("kamienica_waska_wykusz", lambda n: kamienica(n, 7.3, 7.3, 5, "plaster", 3, 1, "tile", bay=True, win="arch"), C),
    ("kamienica_plytka", lambda n: kamienica(n, 7.3, 5.7, 3, "plaster", 3, 1, "tile", balc="mid", win="corn"), C),
    ("kamienica_plytka_cegla", lambda n: kamienica(n, 7.3, 5.7, 4, "brick", 3, 1, "flat", win="arch", awning=True), C),
    ("kamienica_czynszowa", lambda n: kamienica(n, 8.9, 5.7, 4, "plaster", 4, 2, "flat", balc="all", win="plain"), C),
    ("loft_waski", lambda n: loft(n, 8.9, 7.3, 4), C),
    ("sklep", lambda n: pawilon(n, 8.9, 7.0), C),
    ("sklep_pietrowy", lambda n: pawilon(n, 7.3, 5.7, True, False), C),
    ("biurowiec_waski", lambda n: biurowiec(n, 8.9, 7.3, 7), O),
    ("biurowiec_plytki", lambda n: biurowiec(n, 7.3, 5.7, 5, "plaster"), O),
    # dwa moduły
    ("blok", lambda n: blok(n, 17.9, 7.3, 5), C),
    ("blok_sklepy", lambda n: blok(n, 16.2, 7.3, 4, True), C),
    ("loft", lambda n: loft(n, 16.2, 7.3, 4), C),
    ("hotel", lambda n: hotel(n, 16.2, 7.3, 6), C),
    ("bank", lambda n: bank(n, 16.2, 7.3), dict(C, walls=[0])),
    ("kino", lambda n: kino(n, 17.9, 7.3), C),
    ("biurowiec", lambda n: biurowiec(n, 17.9, 7.3, 6), O),
    ("pawilony", lambda n: pawilon(n, 16.2, 5.7, False), C),
    ("pawilony_pietrowe", lambda n: pawilon(n, 16.2, 5.7, True, False), C),
    ("kamienica_naroznik", lambda n: kamienica(n, 16.2, 5.7, 3, "plaster", 6, 3, "tile", balc="all", win="corn"), C),
    ("kamienica_dluga", lambda n: kamienica(n, 17.9, 7.3, 4, "brick", 7, 4, "mansard", bay=True, win="corn"), C),
    # dwa moduły wzdłuż ulicy i dwa w głąb
    ("wiezowiec_szklany", lambda n: biurowiec(n, 16.2, 14.6, 13, podium=2, lobby=5.0), O),
    ("wiezowiec_deco", lambda n: biurowiec(n, 16.2, 14.6, 14, "stone", 5.2, step=3, crown="spire"), O),
    ("wiezowiec_mieszkalny", lambda n: blok(n, 16.2, 14.0, 11, True, True), C),
    ("biurowiec_duzy", lambda n: biurowiec(n, 17.9, 14.6, 7, "plaster", 4.6), O),
    ("parking", lambda n: parking(n, 17.9, 15.6), dict(C, walls=GREY)),
    ("supermarket", lambda n: market(n, 17.9, 15.0), C),
]
