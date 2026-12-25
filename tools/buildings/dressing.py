"""Wystrój domów ze zleceń: każdy dom opowiada swoje zlecenie (obrazy, zasłony, neony, girlandy, dywany, rzeczy do zabawy na E).

Woła to Walk.write() tuż przed zapisem modelu, więc wystarczy: python tools/buildings/missions.py <dom>, potem import w Godocie.
Numery pokoi = kolejność g.room() w generatorze domu; ściany: n = od ulicy, s = tylna, w = -X, e = +X. Klocki: dresskit.py,
zabawki: scripts/houses/house_toy.gd. Zasady: nic nowego nie stoi na drodze i nie udaje rzeczy klienta (to, co się wynosi, ma
być oczywiste), a każdy dom ma co najmniej trzy rzeczy, którymi da się pobawić.
"""
import math
import random
import sys

import dresskit as K
import fittings as F
from geo import Facade
from geo import V

WALLS = {("z", 1): "n", ("z", -1): "s", ("x", 1): "w", ("x", -1): "e"}


# --- skróty ---
def pics(W, imgs, y=1.35, fr="@drewno_mahon", mat=None, atlas="obrazy", gap=.10, k=1.0, a=None, must=False):
    """Kilka obrazów obok siebie: (pole, szerokość, wysokość)."""
    n = len(imgs); L = W.a1 - W.a0
    for i, (c, w, h) in enumerate(imgs):
        at = (W.a0 + L * (i + .5) / n) if a is None else a + (i - (n - 1) / 2) * .75
        W.put(K.picture, w * k, h * k, y + (.06 if i % 2 else 0), at, .06, gap, must=must, img=c, atlas=atlas, fr=fr, mat=mat)


def toy_on(W, kind, fn, w, h, y, a=None, dep=.1, size=None, model=None, front=.08, say=None, must=True, at=None, **kw):
    """Element na ścianie razem z polem do użycia; model = ruchoma część (środek w (u, v) = at, domyślnie środek)."""
    d = W.d
    if d.plan is not None:                      # najpierw miejsca na zabawki, dopiero potem obrazy i półki
        for U in [W] + [u for u in d.walls(W.room) if u is not W and W.room == u.room]:      # nie na tej ścianie, to na innej w tym pokoju
            q = U.put(fn, w, h, y, a if U is W else None, dep, must=False, plan=True, **kw)
            if q:
                break
        d.plan.append((U.key, q, U.last))
        if q is None and must:
            print(f"  brak miejsca na zabawkę: {W.g.name} {kind}")
        return q
    key, q, (w, h) = d.reserved[d.turn]; d.turn += 1
    if q is None:
        return None
    W = next(u for u in d.walls(W.room) if u.key == key)
    fn(W.g, W.f(q[0], q[1] - W.y0), w, h, **kw); d.placed += 1
    if fn in (organ, slot_machine):              # stoi albo mocno wystaje: gracz nie może w to wejść
        p0, p1 = sorted((W.c, W.c + W.side * .32)); v = (q[0] - w / 2, q[0] + w / 2); W.g.boxes.append(("Zabawka", *((p0, p1) if W.ax == "x" else v), q[1], q[1] + h, *(v if W.ax == "x" else (p0, p1))))
    f = W.f(q[0], q[1] - W.y0); p = f.P(*(at or (0, h / 2)), front)
    W.g.toy(kind, *p, W.yaw, size or (w, h, .2), model, (), say)
    return q


def nothing(g, f, w, h):
    pass


def boards_text(W, cells, atlas, w=.5, y=1.4, fn=K.poster, must=False, **kw):
    n = len(cells); L = W.a1 - W.a0; r = random.Random(n)
    for i, c in enumerate(cells):
        W.put(fn, w, w, y, W.a0 + L * (i + .5) / n, .03, must=must, img=c, atlas=atlas, tilt=r.uniform(-.03, .03), **kw)


def vinyls(g, f, w, h, n=5):
    r = random.Random(n)
    for i in range(n):
        u = -w / 2 + w * (i + .5) / n; k = min(w / n, h) * .46; o = f.P(u, h / 2 + (.12 * h if i % 2 else -.12 * h), 0)
        F.lathe(g, o, f.n, [(k, .004), (k, .010), (k * .36, .012)], "@polysk" if False else "@bl_czarna", 26); F.lathe(g, o, f.n, [(k * .36, .012), (k * .05, .013)], K.BOOKS[(i * 3) % 9], 18)
        for q in (.55, .75, .9):
            F.lathe(g, o, f.n, [(k * q, .0125), (k * q - .004, .0128)], "@tk_szary", 26)


def medals(g, f, w, h):
    F.rb(f, -w / 2, w / 2, h - .06, h, 0, .025, "@drewno_mahon", .005); n = int(w / .13)
    for i in range(n):
        u = -w / 2 + w * (i + .5) / n; l = h * (.45 + .3 * ((i * 7) % 5) / 5); s = ("@bl_czerwona", "@tk_granat", "@tk_zielen")[i % 3]
        for q in (-1, 1):
            g.poly([f.P(u + q * .035 - .014, h - .05, .028), f.P(u + q * .035 + .014, h - .05, .028), f.P(u + .010, h - l, .03), f.P(u - .010, h - l, .03)], s, f.n)
        F.lathe(g, f.P(u, h - l - .035, .022), f.n, [(.042, 0), (.042, .010), (.03, .014), (0, .012)], ("@zloto", "@chrom", "@sk_braz")[i % 3], 18)


def mirror_big(g, f, w, h, fr="@bl_czarna"):
    F.rb(f, -w / 2, w / 2, 0, h, 0, .025, fr, .008); f.quad(-w / 2 + .03, w / 2 - .03, .03, h - .03, .027, "@lustro")
    import gymkit; gymkit.glare(g, f, -w / 2 + .03, w / 2 - .03, .03, h - .03, .029)


def slot_machine(g, f, w, h):
    """Jednoręki bandyta przykręcony do ściany."""
    F.rb(f, -w / 2, w / 2, 0, h, 0, .30, "@bl_czerwona", .04); F.rb(f, -w / 2 + .05, w / 2 - .05, h * .42, h * .70, .295, .315, "@bl_biala", .006); F.rb(f, -w / 2 + .04, w / 2 - .04, h * .76, h * .95, .295, .32, "@neon_zolty", .01)
    for i, s in enumerate(("bl_czerwona", "zolty", "tk_zielen")):
        u = (i - 1) * w * .27; F.rb(f, u - w * .11, u + w * .11, h * .45, h * .67, .315, .32, "@papier", .003); g.ball(*f.P(u, h * .56, .32), .035, .035, .012, s, 14, 9)
    F.rb(f, -w * .3, w * .3, h * .08, h * .2, .295, .38, "@chrom", .02); F.rb(f, -w * .25, w * .25, h * .28, h * .36, .295, .312, "@zloto", .01)
    F.sweep(g, [f.P(w / 2, h * .45, .15), f.P(w / 2 + .08, h * .47, .15), f.P(w / 2 + .10, h * .78, .15)], .012, "@chrom", 8); g.ball(*f.P(w / 2 + .10, h * .80, .15), .035, .035, .035, "bl_czerwona", 14, 9)


def phone_wall(g, f, w, h, slot="@bl_czerwona"):
    F.rb(f, -w / 2, w / 2, 0, h, 0, .07, slot, .02); F.lathe(g, f.P(0, h * .38, .07), f.n, [(.07, 0), (.07, .012), (.03, .016), (0, .014)], "@bl_biala", 20)
    for i in range(10):
        t = math.tau * i / 12; F.lathe(g, f.P(.05 * math.cos(t), h * .38 + .05 * math.sin(t), .080), f.n, [(.010, .003), (0, .003)], "@czarny", 8)
    F.sweep(g, [f.P(-w * .42, h * .86, .12), f.P(0, h * .93, .13), f.P(w * .42, h * .86, .12)], .022, slot, 8); [F.lathe(g, f.P(s * w * .42, h * .88, .125), (0, -1, 0), [(.02, 0), (.036, .03), (.034, .045), (0, .045)], slot, 12) for s in (-1, 1)]
    F.sweep(g, [f.P(-w * .42, h * .8, .12), f.P(-w * .55, h * .2, .08), f.P(-w * .3, -.12, .06), f.P(-w * .1, 0, .04)], .005, "@czarny", 5)


def alarm_box(g, f, w, h):
    F.rb(f, -w / 2, w / 2, 0, h, 0, .05, "@zolty", .012); cell = min(w, h); F.lathe(g, f.P(0, h * .45, .05), f.n, [(cell * .36, 0), (cell * .36, .02), (cell * .30, .025)], "@bl_czarna", 22)


def lever_box(g, f, w, h):
    F.rb(f, -w / 2, w / 2, 0, h, 0, .07, "@bl_niebieska", .012); f.box(-.018, .018, h * .15, h * .85, .07, .073, "@czarny"); [F.lathe(g, f.P(s * w * .36, v * h, .07), f.n, [(.012, 0), (.010, .006), (0, .007)], "@chrom", 8) for s in (-1, 1) for v in (.08, .92)]


def rope_pull(g, f, w, h):
    """Sznur do pociągania z góry (dzwon / syrena)."""
    F.sweep(g, [f.P(0, h, .10), f.P(0, .05, .10)], .012, "@sznur", 6); F.sweep(g, [f.P(0, h, .10), f.P(0, h, 0)], .012, "@stal", 6); g.ball(*f.P(0, .02, .10), .030, .045, .030, "bl_czerwona", 12, 8)


def clockin(g, f, w, h):
    F.rb(f, -w / 2, w / 2, 0, h, 0, .14, "@bl_mieta", .02); F.lathe(g, f.P(0, h * .68, .14), f.n, [(w * .34, 0), (w * .34, .015), (w * .30, .015), (0, .010)], "@bl_biala", 22); F.sweep(g, [f.P(0, h * .68 + .06, .16), f.P(0, h * .68, .16), f.P(.05, h * .68 - .03, .16)], .005, "@czarny", 5); F.rb(f, -w * .3, w * .3, h * .25, h * .32, .14, .15, "@czarny", .003); f.quad(-w * .2, w * .2, h * .30, h * .30 + .10, .147, "@papier")


def wheel_stand(g, f, w, h):
    F.lathe(g, f.P(0, h / 2, 0), f.n, [(.06, 0), (.03, .02), (.03, .05)], "@stal", 14); g.poly([f.P(-.035, h, .085), f.P(.035, h, .085), f.P(0, h - .09, .085)], "@bl_czerwona", f.n); F.rb(f, -.04, .04, h - .01, h + .05, 0, .085, "@bl_czerwona", .01)


def dartboard(g, f, w, h):
    F.lathe(g, f.P(0, h / 2, 0), f.n, [(w / 2, 0), (w / 2, .035), (w / 2 - .02, .04)], "@bl_czarna", 30); K.cell(g, f, w * .94, h * .94, "naklejki", 11, .042, 0, h * .03)


def book_table(g, f, w, h):
    """Pulpit z księgą na wsporniku."""
    F.rb(f, -w / 2, w / 2, 0, .03, 0, .32, "@drewno_mahon", .008); [F.sweep(g, [f.P(s * w * .36, -.18, .01), f.P(s * w * .36, 0, .26)], .012, "@drewno_mahon", 6) for s in (-1, 1)]
    for s in (-1, 1):
        g.poly([f.P(0, .045, .04), f.P(s * w * .42, .06, .04), f.P(s * w * .42, .06, .30), f.P(0, .045, .30)], "@papier", V(0, 1, 0)); g.poly([f.P(0, .033, .03), f.P(s * w * .44, .035, .03), f.P(s * w * .44, .035, .31), f.P(0, .033, .31)], "@bl_czarna", V(0, 1, 0))
        for i in range(6):
            q = sorted((s * w * .07, s * w * (.36 - .06 * (i % 3)))); v = .062 if False else .0605; g.poly([f.P(q[0], v, .07 + i * .035), f.P(q[1], v, .07 + i * .035), f.P(q[1], v, .078 + i * .035), f.P(q[0], v, .078 + i * .035)], "@tk_szary", V(0, 1, 0))


def organ(g, f, w, h):
    """Organy: szafa z klawiaturą i piszczałkami."""
    F.rb(f, -w / 2, w / 2, 0, h * .36, 0, .24, "@drewno_mahon", .012); F.rb(f, -w / 2 + .03, w / 2 - .03, h * .33, h * .37, .16, .36, "@drewno_ciemne", .01)
    n = int((w - .16) / .035)
    for i in range(n):
        u = -w / 2 + .08 + i * .035; F.rb(f, u + .001, u + .034, h * .37, h * .37 + .015, .20, .355, "@bl_biala", .003)
        if i % 7 not in (2, 6):
            F.rb(f, u + .024, u + .044, h * .37 + .015, h * .37 + .028, .20, .29, "@czarny", .003)
    m = 11
    for i in range(m):
        u = -w / 2 + .10 + (w - .20) * i / (m - 1); t = h * (.62 + .36 * abs(i - (m - 1) / 2) / ((m - 1) / 2)); k = (w - .2) / m * .40; F.lathe(g, f.P(u, h * .40, .11), (0, 1, 0), [(k * .4, 0), (k, .08), (k, t - h * .40), (k * .8, t - h * .40)], "@zloto", 14); F.rb(f, u - k * .5, u + k * .5, h * .40 + .10, h * .40 + .13, .11 + k * .8, .11 + k * 1.02, "@czarny", .002)
    F.rb(f, -w / 2, w / 2, h * .36, h * .405, 0, .20, "@drewno_mahon", .01)


def suit_label(W, cell, atlas, w=.4, y=1.5, a=None):
    W.put(K.sign, w, w, y, a, .03, must=False, img=cell, atlas=atlas)


# --- ruchome części zabawek -> assets/models/zlecenia/zab_*.glb ---
def models(Walk, out):
    from geo import Facade
    from missions_city import sculptor
    def new(n):
        g = sculptor(Walk("zab_" + n)); return g, Facade(g, V(0, 0, 0), V(0, 0, 1), 1, 0, 1, "@listwa_biala")
    def save(g):
        g.write(f"{out}/{g.name}.glb")
    g, f = new("worek")                                          # worek bokserski, zawieszony w (0, 0, 0)
    for t in range(4):
        a = math.tau * t / 4; F.sweep(g, [V(0, 0, 0), V(.13 * math.cos(a), -.42, .13 * math.sin(a))], .006, "@chrom", 5)
    F.lathe(g, (0, -1.55, 0), (0, 1, 0), [(0, 0), (.15, .012), (.18, .05), (.185, .55), (.175, 1.06), (.15, 1.13), (0, 1.14)], "@sk_bordo", 24)
    for y in (-1.38, -.60):
        F.lathe(g, (0, y, 0), (0, 1, 0), [(.187, 0), (.190, .01), (.190, .05), (.187, .06)], "@bl_czarna", 24)
    f.o = V(0, -1.12, 0); K.cell(g, f, .26, .26, "silownia", 4, .192); save(g)
    import cold
    from rek import _build
    import club, gymkit, nothing, villa
    for nm, fn in (("zab_oko", nothing.eyeball), ("zab_pralka", nothing.drum), ("zab_kowadlo", nothing.anvil), ("zab_rodeo", club.rodeo_couch), ("zab_sluchawki", club.headphones), ("zab_szef", gymkit.boss_base), ("zab_gruszka", gymkit.speedball), ("zab_szafka", gymkit.rattle_door), ("zab_krazek", gymkit.puck), ("zab_mlot", gymkit.mallet), ("zab_platki", villa.cereal), ("zab_deska", villa.board), ("zab_krzak", villa.fan_bush), ("zab_robot", villa.robot)):
        g = _build().M(nm); fn(g); g.scale_uv(); g.write(f"{out}/{nm}.glb")
    import stapl; g = _build().M("zab_zszywacz"); P = stapl.frame((0, 0, 0), -90, .74, 13); stapl.stapler_arm(g, P, "bl_czerwona", 24, False, 4); g.scale_uv(); g.write(f"{out}/zab_zszywacz.glb")          # jak tuńczyk: potem paint.py
    g = _build().M("zab_tunczyk"); cold.tuna(g, (0, 0, 0), 1.05); g.scale_uv(); g.write(f"{out}/zab_tunczyk.glb")          # potem: paint.py <plik>
    #                 # mrożony tuńczyk na haku, zawias w (0, 0, 0)
    g, f = new("kolo")                                           # koło fortuny, środek w (0, 0, 0), przód +Z
    P = ("@bl_czerwona", "@zolty", "@bl_niebieska", "@bl_biala", "@tk_fiolet", "@pomarancz", "@bl_mieta", "@bl_roz"); R = .42
    F.lathe(g, (0, 0, 0), (0, 0, 1), [(R, 0), (R + .025, .01), (R + .025, .03), (R, .035)], "@zloto", 32)
    for i in range(8):
        for j in range(4):
            a, b = (math.tau * (i + (j + q) / 4) / 8 for q in (0, 1)); g.poly([V(0, 0, .03), V(R * math.cos(a), R * math.sin(a), .03), V(R * math.cos(b), R * math.sin(b), .03)], P[i], V(0, 0, 1))
        a = math.tau * i / 8; F.lathe(g, (R * math.cos(a), R * math.sin(a), .035), (0, 0, 1), [(.014, 0), (.014, .025), (0, .03)], "@chrom", 8)
        a += math.tau / 16; f.o = V(R * .66 * math.cos(a), R * .66 * math.sin(a), 0)
        for q in range(1 + i % 3):
            F.lathe(g, f.o + V((q - (i % 3) / 2) * .05, 0, .031), (0, 0, 1), [(.018, .001), (0, .001)], "@czarny" if i in (1, 3, 5, 6, 7) else "@bl_biala", 10)
    F.lathe(g, (0, 0, .03), (0, 0, 1), [(.07, 0), (.06, .03), (0, .04)], "@zloto", 18); save(g)
    g, f = new("kukulka")                                        # ptak wysuwa się po +Z
    g.ball(0, 0, .02, .030, .032, .050, "bl_niebieska", 14, 9); g.ball(0, .035, .055, .024, .024, .024, "bl_niebieska", 14, 9); F.lathe(g, (0, .033, .072), (0, -.1, 1), [(.010, 0), (0, .035)], "@zolty", 8)
    for s in (-1, 1):
        g.ball(s * .013, .043, .072, .005, .006, .004, "czarny", 8, 6); g.ball(s * .030, 0, .015, .008, .020, .036, "bl_mieta", 10, 7)
    F.rb(f, -.010, .010, -.04, -.028, -.10, .05, "@drewno_mahon", .002, True); save(g)
    g, f = new("dzwonek")                                        # dzwonek hotelowy
    F.lathe(g, (0, 0, 0), (0, 1, 0), [(.075, 0), (.075, .010), (.03, .012)], "@bl_czarna", 22); F.lathe(g, (0, .012, 0), (0, 1, 0), [(.065, 0), (.060, .022), (.035, .045), (.01, .052)], "@zloto", 22); F.lathe(g, (0, .06, 0), (0, 1, 0), [(.006, 0), (.006, .012), (.014, .014), (.012, .024), (0, .026)], "@chrom", 12); save(g)
    g, f = new("guzik")                                          # wielki czerwony guzik na ścianę, wciska się po -Z
    F.lathe(g, (0, 0, 0), (0, 0, 1), [(.085, 0), (.085, .035), (.070, .055), (.03, .064), (0, .066)], "@bl_czerwona", 26); save(g)
    g, f = new("dzwon")                                          # dzwon na sznurze, zawias w (0, 0, 0)
    F.sweep(g, [V(-.10, 0, 0), V(.10, 0, 0)], .014, "@stal", 7); F.lathe(g, (0, -.24, 0), (0, 1, 0), [(.13, 0), (.125, .015), (.09, .06), (.075, .16), (.045, .215), (0, .225)], "@zloto", 24); F.sweep(g, [V(0, -.06, 0), V(0, -.25, 0)], .006, "@stal", 5); g.ball(0, -.255, 0, .026, .026, .026, "stal", 12, 8); F.sweep(g, [V(0, -.27, 0), V(.01, -.42, .01), V(0, -.55, 0)], .010, "@sznur", 6); g.ball(0, -.57, 0, .022, .032, .022, "sznur", 10, 7); save(g)
    g, f = new("mobil")                                          # wisząca rzeźba kinetyczna, oś = Y w (0, 0, 0)
    F.sweep(g, [V(0, 0, 0), V(0, -.35, 0)], .005, "@czarny", 5); C = ("bl_czerwona", "zolty", "bl_niebieska", "bl_czarna", "bl_biala")
    for i, (y, l, t) in enumerate(((-.35, .62, .2), (-.62, .44, 1.5), (-.86, .30, 2.7))):
        a = V(math.cos(t), 0, math.sin(t)); o = V(0, y, 0); F.sweep(g, [o - a * l, o + V(0, .05, 0), o + a * l], .007, "@czarny", 5)
        for s in (-1, 1):
            e = o + a * l * s; h = .14 + .05 * i; F.sweep(g, [e, e - V(0, h, 0)], .003, "@czarny", 4); k = .13 - .02 * i; g.ball(*(e - V(0, h + k * .7, 0)), k, k * .75, .014, C[(i * 2 + (s > 0)) % 5], 18, 8)
        F.sweep(g, [o, o - V(0, .27, 0)], .004, "@czarny", 4)
    save(g)
    g, f = new("chomik")                                         # kołowrotek z chomikiem, oś Z
    for z in (-.05, .05):
        F.sweep(g, [V(.15 * math.cos(t), .15 * math.sin(t), z) for t in (math.tau * i / 24 for i in range(25))], .007, "@bl_czerwona", 6, .01)
    for i in range(16):
        t = math.tau * i / 16; F.sweep(g, [V(.15 * math.cos(t), .15 * math.sin(t), -.05), V(.15 * math.cos(t), .15 * math.sin(t), .05)], .004, "@chrom", 4)
    for t in (0, 1.05, 2.09):
        F.sweep(g, [V(-.15 * math.cos(t), -.15 * math.sin(t), -.05), V(.15 * math.cos(t), .15 * math.sin(t), -.05)], .005, "@bl_czerwona", 5)
    g.ball(0, -.085, 0, .055, .042, .040, "pomarancz", 14, 9); g.ball(.045, -.070, 0, .032, .030, .030, "tk_krem", 12, 8); g.ball(.078, -.075, 0, .006, .006, .006, "czarny", 6, 5)      # chomik Mietek
    for s_ in (-1, 1):
        g.ball(.040, -.038, s_ * .020, .010, .012, .008, "bl_roz", 8, 6); g.ball(.066, -.060, s_ * .018, .005, .006, .004, "czarny", 6, 5)
    save(g)
    g, f = new("dzwignia")                                       # wajcha: zawias w (0, 0, 0), rączka w górę
    F.sweep(g, [V(0, 0, 0), V(0, .15, .05), V(0, .20, .05)], .011, "@chrom", 7); g.ball(0, .22, .05, .030, .030, .030, "bl_czerwona", 14, 9); save(g)
    g, f = new("lampa_alarm")                                    # obrotowa lampa ostrzegawcza
    F.lathe(g, (0, 0, 0), (0, 1, 0), [(.07, 0), (.07, .02)], "@bl_czarna", 18); F.lathe(g, (0, .02, 0), (0, 1, 0), [(.055, 0), (.055, .08), (.035, .11), (0, .115)], "@neon", 18); save(g)
    g, f = new("rekin")                                          # szczęki: gumowy rekin wyskakuje po +Z
    g.ball(0, 0, .02, .11, .08, .17, "bl_niebieska", 18, 11); g.poly([V(-.012, .06, .03), V(-.012, .17, -.03), V(-.012, .05, -.07)], "@bl_niebieska", V(-1, 0, 0)); g.poly([V(-.012, .06, .03), V(-.012, .17, -.03), V(-.012, .05, -.07)], "@bl_niebieska", V(1, 0, 0)); g.ball(0, -.03, .09, .08, .035, .09, "bl_czerwona", 14, 8)
    for s in (-1, 1):
        g.ball(s * .075, .035, .10, .016, .018, .012, "bl_biala", 10, 7); g.ball(s * .080, .035, .11, .008, .009, .008, "czarny", 8, 6)
        for i in range(4):
            F.lathe(g, (s * (.012 + i * .018), -.005, .165 - i * .014), (0, -1, .1), [(.009, 0), (0, .028)], "@bl_biala", 6)
    save(g)


# --- domy ---
HOME = (K.books(5), K.VASE, K.plant, K.photo(6), K.MUG, K.books(3), K.CANDLE, K.cat_fig())


def silownia(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    d.g.toy("worek", 3.25, 2.62, -.9, 0, (.42, 1.2, .42), "zab_worek")
    F.sweep(d.g, [V(3.25, 5.70, -.9), V(3.25, 2.61, -.9)], .012, "@chrom", 6)
    e.put(K.neon, 1.3, 1.0, 3.6, -1.4, .10, shape="hantel", back="@bl_czarna"); n.put(K.poster, .95, .95, 2.6, 2.3, img=1); s.put(K.poster, .85, .85, 1.45, 5.0, img=0); e.put(medals, 1.2, .55, 2.35, -1.5)
    toy_on(n, "gong", nothing, .3, .3, 1.75, 3.6, .2, (.4, .6, .4), "zab_dzwon", .14, must=False)
    s.put(mirror_big, 2.0, 1.7, .95, 6.6, .04, must=False); K.bunting(d, (.9, 4.9, -2.4), (8.5, 4.9, 1.0), ("@bl_czerwona", "@zolty", "@bl_czarna")); K.bunting(d, (.9, 4.9, 3.0), (8.5, 4.8, 1.0), ("@zolty", "@bl_biala", "@bl_czerwona"))
    e.put(K.hooks, 1.0, .9, 1.0, .35, .12, hang=("tk_biel", "tk_roz", "tk_zielen"), wood="@bl_czarna"); s.put(K.screen, 1.1, .65, 2.5, 4.2, .10, must=False, img=5)
    for x, z, y in ((2.9, 1.55, 12), (3.4, -1.95, -6)):
        K.rug(d, 0, x, z, .95, 1.75, 7, y)
    lw = d.w(1, "w"); lw.put(K.hooks, 1.3, .95, .95, -1.6, .12, hang=("tk_biel", "tk_granat", None, "tk_oliwka")); d.w(1, "n").put(K.wall_clock, .4, .4, 1.9, -2.6, must=False, at=(5, 55)); d.w(1, "e").put(K.shelf, 1.0, .35, 1.55, 2.4, .22, things=(K.SPRAY, K.TIN, K.CUP, K.MUG))
    toy_on(d.w(1, "e"), "waga", K.sign, .4, .4, 1.4, 3.4, .03, (.5, 1.2, .5), must=False, img=6, atlas="silownia")
    for q in ("n", "s"):
        d.w(2, q).put(K.shelf, .8, .3, 1.35, None, .22, things=(K.SPRAY, K.BOTTLE), wood="@bl_biala", must=False)
    W = d.w(3, "w"); d.w(3, "n").put(K.neon, .8, .8, 1.75, -4.95, .10, shape="blyskawica", back="@bl_czarna", must=False); d.w(3, "s").put(K.dartless_trophies, 1.3, .35, 1.75, -5.9, .20, must=False); d.w(3, "s").put(K.poster, .7, .7, 1.3, -2.0, must=False, img=0); W.put(K.hooks, .9, .9, .95, 3.9, .12, hang=("tk_roz", "tk_biel"), must=False)
    K.rug(d, 3, -4.95, -.85, 1.0, 1.8, 7, 90); K.bulbs(d, (-8.5, 5.5, -2.3), (-1.4, 5.5, -2.3)); K.bulbs(d, (-8.5, 5.5, 3.95), (-1.4, 5.5, 3.95))


def klub(d):
    n, s, e, w = (d.w(2, q) for q in "nsew")
    s.put(K.neon, 1.1, 1.1, 2.3, 2.0, .10, shape="drink", must=False); n.put(K.neon, 1.0, 1.0, 2.25, 1.6, .10, shape="nuta", must=False); w.put(K.neon, .9, .9, 2.45, -1.6, .10, shape="usta", must=False); n.put(K.neon, 1.0, 1.0, 2.25, -3.4, .10, shape="serce", must=False)
    n.put(vinyls, 2.2, .55, 1.55, -1.2, must=False); s.put(vinyls, 1.6, .5, 1.6, -4.0, must=False)
    toy_on(n, "bandyta", slot_machine, .62, 1.05, .75, 3.4, .34, None, None, .30, must=False)
    toy_on(e, "konfetti", alarm_box, .26, .26, 1.30, 1.15, .12, None, "zab_guzik", .055, must=False)
    boards_text(n, (2, 3), "plansze", .75, 1.5); boards_text(s, (3, 2, 3), "plansze", .75, 1.4)
    for z in (-1.9, .8, 3.5):
        K.bulbs(d, (-5.05, 3.65, z), (4.75, 3.65, z + .3), .35, .36, ("@neon", "@neon_cyjan", "@neon_zolty", "@neon_fiolet"))
    K.rug(d, 2, -4.1, -1.75, 1.9, 1.7, 10, 90)
    b = d.w(3, "e"); b.put(K.picture, .7, .7, 1.55, None, must=False, img=2, atlas="plansze", fr="@zloto"); toy_on(d.w(3, "n"), "dzwon", nothing, .3, .6, 1.5, 5.6, .2, (.4, .7, .4), "zab_dzwon", .14, must=False, at=(0, .55)); K.bulbs(d, (5.05, 2.9, .95), (8.6, 2.9, .95), .22, .26)
    d.w(3, "n").put(K.shelf, 1.0, .35, 1.6, 7.6, .22, things=(K.BOTTLE, K.CUP, K.BOTTLE), must=False, wood="@drewno_mahon")
    f = d.w(0, "s"); f.put(K.neon, .8, .8, 2.2, None, .10, shape="strzalka", must=False); d.w(0, "w").put(K.hooks, 1.4, 1.0, .9, None, .12, hang=("tk_granat", "tk_bordo", "tk_szary", None, "tk_oliwka"), must=False); d.w(0, "n").put(K.poster, .7, .7, 1.4, None, must=False, img=2); K.rug(d, 0, -6.9, -1.0, 2.0, 1.6, 10)
    for q, c in (("w", 2), ("s", 3), ("n", 2)):
        d.w(1, q).put(K.poster, .55, .55, 1.6, None, must=False, img=c)
    toy_on(d.w(1, "e"), "suszarka", K.vent, .3, .24, 1.2, 1.4, .12, must=False, slot="@bl_biala")
    boards_text(d.w(4, "s"), (0, 1), "plansze", .5); d.w(4, "e").put(K.fusebox, .4, .5, 1.3, None, .1, must=False)


def galeria(d):
    n, s, e, w = (d.w(1, q) for q in "nsew")
    s.put(K.picture, 1.3, 1.3, 1.25, -2.4, must=False, img=11, fr="@bl_czarna", mat="@papier"); s.put(K.picture, 1.0, 1.0, 1.35, 2.3, must=False, img=10, fr="@zloto"); e.put(K.picture, 1.1, 1.1, 1.3, None, must=False, img=5, fr="@zloto", b=.09); w.put(K.picture, .9, .9, 1.35, 3.3, must=False, img=7, fr="@zloto", b=.08); n.put(K.picture, .8, .8, 1.4, 0, must=False, img=13, fr="@bl_czarna")
    d.g.toy("mobil", -1.75, 4.28, 1.9, 0, (1.3, 2.6, 1.3), "zab_mobil"); d.g.toy("mobil", 5.7, 4.28, 2.6, 0, (1.3, 2.6, 1.3), "zab_mobil")
    toy_on(s, "alarm", alarm_box, .26, .26, 1.25, -.2, .12, None, "zab_guzik", .055)
    q = toy_on(e, "banan", nothing, .34, .34, 1.35, 3.0, .06, must=False)
    if d.plan is None and q:
        e = next(u for u in d.walls(1) if u.key == d.reserved[d.turn - 1][0])
    if q:                                                       # banan przyklejony taśmą
        f = e.f(q[0], q[1] - e.y0); import nothing as N0; T_ = N0.K; sp = [(-.125, .205, .022, .006), (-.100, .150, .026, .019), (-.045, .112, .028, .025), (.030, .108, .028, .025), (.092, .142, .026, .019), (.125, .190, .022, .008)]
        T_.tube(d.g, [f.P(*q[:3]) for q in sp], [q[3] for q in sp], "zolty", 16, 6); T_.tube(d.g, [f.P(.125, .190, .022), f.P(.138, .222, .022)], [.008, .006], "tk_oliwka", 10, 3); T_.lathe(d.g, f.P(-.127, .210, .022), [(0, 0), (.007, .002), (.006, .010), (0, .012)], "drewno_ciemne", 9, 2)
        T_.tape_over(d.g, f.P, sp, (-.004, .118), 1.22, .150, .052, "tasma_srebrna", .0012)
        e.put(K.sign, .22, .22, 1.02, q[0] + .32, must=False, img=2, atlas="galeria")
    W = [d.w(2, q) for q in "nsew"]; W[0].put(K.neon, 1.0, 1.0, 2.1, 4.25 - .0, .10, shape="usta", must=False); W[2].put(K.neon, 1.3, 1.3, 2.0, 3.0, .10, shape="blyskawica", must=False); W[3].put(K.neon, 1.0, 1.0, 2.1, 1.6, .10, shape="serce", must=False); W[0].put(K.picture, 1.2, 1.2, 1.3, 6.3, must=False, img=12, fr="@neon"); K.rug(d, 2, 6.2, .7, 3.0, 2.4, 5, 8)
    r = [d.w(0, q) for q in "nsew"]; r[1].put(K.picture, 1.0, 1.0, 1.7, -7.0, must=False, img=4, fr="@bl_biala", mat="@papier"); r[0].put(K.shelves, 1.2, .9, 1.3, -7.8, .22, must=False, things=(K.BUDDHA, K.books(4), K.VASE2, K.cat_fig("@bl_czarna")), wood="@bl_biala"); r[3].put(K.hooks, 1.0, .95, .95, None, .12, must=False, hang=("tk_szary", "tk_bordo", None), wood="@bl_biala"); K.rug(d, 0, -6.2, -1.0, 2.2, 1.4, 14)
    d.g.toy("ksiega", -7.35, 1.30, .15, 0, (.5, .4, .4), None, (), None)
    m = d.w(3, "s"); m.put(K.pegboard, 1.2, .8, 1.2, None, must=False); d.w(3, "w").put(K.corkboard, .9, .7, 1.3, None, must=False, notes=(3, 8, 7, 15), atlas="galeria"); d.w(4, "w").put(K.picture, .5, .5, 1.6, None, must=False, img=9)


def startup(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    any(toy_on(W, "kolo", wheel_stand, q, q, 1.35, None, .12, None, "zab_kolo", .05, must=False) for q in (.92, .8) for W in (d.w(2, "w"), s, e, n))
    toy_on(n, "gong_sukcesu", nothing, .3, .6, 1.5, 1.0, .2, (.45, .7, .4), "zab_dzwon", .14, must=False, at=(0, .55))
    d.w(5, "w").put(K.neon, .8, 1.0, 1.75, 1.95, .10, shape="rakieta", back="@bl_czarna", must=False); n.put(K.poster, .8, .8, 1.5, 4.5, must=False, img=4); s.put(K.poster, .8, .8, 1.6, -1.0, must=False, img=5); w.put(K.corkboard, 1.2, .9, 1.25, None, must=False, notes=(2, 3, 8, 13, 15, 7))
    K.bunting(d, (-2.7, 3.2, -2.3), (3.0, 3.25, 1.1), ("@tk_fiolet", "@zolty", "@bl_roz")); K.bunting(d, (8.5, 3.2, -2.3), (3.0, 3.25, 1.1), ("@tk_fiolet", "@zolty", "@bl_roz"))
    for x, z, y, sl in ((-2.5, .95, 2.75, "@tk_fiolet"), (-2.35, 1.05, 2.45, "@zolty"), (8.35, 1.0, 2.8, "@bl_roz"), (8.2, .85, 2.5, "@tk_fiolet")):
        K.balloon(d, x, y, z, sl, .9)
    K.papers(d, 0, .8, -.6, 14, 1.6, 3, "startup", (2, 13, 15, 8)); K.papers(d, 0, 5.8, .2, 10, 1.4, 4); K.rug(d, 0, 6.4, -.5, 2.4, 2.4, 5)
    m = [d.w(1, q) for q in "nsew"]; m[2].put(K.screen, 1.3, .75, 1.35, None, .1, must=False, img=5); m[1].put(K.poster, .7, .7, 1.4, 6.6, must=False, img=4); K.papers(d, 1, 5.6, 2.6, 8, 1.2, 9, "startup", (2, 4))
    c = [d.w(2, q) for q in "nsew"]; c[1].put(K.neon, .9, .9, 1.9, 1.9, .10, shape="serce", back="@bl_czarna", must=False); c[1].put(K.shelf, 1.2, .35, 1.7, .5, .22, must=False, things=(K.plant, K.BUDDHA, K.books(4), K.CANDLE)); c[3].put(K.poster, .7, .7, 1.5, None, must=False, img=12); K.rug(d, 2, 1.7, 2.75, 1.6, 1.6, 2); [K.hanging_plant(d, x, 3.45, 3.9, 1.3, h) for x, h in ((-2.3, .4), (2.85, .55))]
    p = [d.w(3, q) for q in "nsew"]; toy_on(p[1], "niszczarka", nothing, .4, .3, .5, -7.6, .3, must=False) if False else None
    p[3].put(K.picture, 1.1, 1.1, 1.4, None, must=False, img=5, fr="@zloto", b=.09); p[1].put(K.shelf, 1.1, .35, 1.7, -4.2, .22, must=False, things=(K.CUP, K.photo(5), K.CUP, K.GLOBE), wood="@drewno_mahon"); toy_on(p[0], "tajny_guzik", alarm_box, .22, .22, 1.2, -5.9, .12, None, "zab_guzik", .05, must=False); K.papers(d, 3, -5.6, -.4, 12, 1.5, 12)
    k = [d.w(4, q) for q in "nsew"]; k[3].put(K.shelves, 1.0, .8, 1.35, None, .22, must=False, things=(K.MUG, K.TIN, K.MUG, K.JAR)); k[1].put(K.poster, .5, .5, 1.5, None, must=False, img=12); K.rug(d, 4, -5.62, 2.72, 1.15, .8, 3)
    d.w(5, "w").put(K.poster, .55, .55, 1.5, None, must=False, img=4)


def magazyn(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    s.put(K.poster, 1.1, 1.1, 1.5, 1.0, must=False, img=6); s.put(K.poster, .9, .9, 1.5, 3.0, must=False, img=7); s.put(K.neon, 1.2, 1.2, 3.2, -1.0, .12, shape="kotwica", must=False); s.put(K.pegboard, 1.7, 1.0, 1.25, -2.2, .08, must=False); e.put(K.fusebox, .6, .7, 1.3, None, .1, must=False); n.put(K.hooks, 1.4, 1.0, .95, 2.0, .12, must=False, hang=("zolty", "tk_granat", "zolty", None), wood="@stal")
    toy_on(n, "syrena", rope_pull, .16, 1.1, 1.25, 6.7, .14, (.3, 1.2, .35), None, .10, must=False)
    toy_on(s, "dzwon", nothing, .3, .6, 1.6, 4.4, .2, (.45, .8, .4), "zab_dzwon", .16, must=False, at=(0, .55))
    toy_on(e, "wajcha", lever_box, .2, .36, 1.2, None, .12, (.3, .6, .3), "zab_dzwignia", .075, must=False)
    d.g.toy("klakson_wozek", 4.05, 1.20, -1.90, 0, (.70, .42, .95)); d.g.toy("karty", -4.02, .86, .86, 0, (.95, .35, .95)); d.g.toy("nie_tygrys", -1.98, .80, -1.70, 0, (.95, .75, .22)); d.g.toy("niszczarka", -8.20, .52, -.02, 180, (.5, .5, .4)); d.g.toy("kaczka", 5.50, .14, .60, 0, (.36, .32, .36))
    K.pipe(d, s, 4.3, -2.6, 8.5, .07, "@bl_niebieska"); K.pipe(d, n, 4.45, -5.0, 8.5, .05, "@bl_czerwona", wheel=False); K.vent(d.g, e.f(3.2, 3.2), .9, .6)
    for x in (-1.6, 1.8, 5.2):
        K.bulbs(d, (x, 4.55, -2.5), (x, 4.55, 4.1), .35, .55)
    b = [d.w(1, q) for q in "nsew"]; b[2].put(K.corkboard, 1.2, .85, 1.3, None, must=False, notes=(("port", 1), ("port", 7), ("port", 14), ("plansze", 6), ("port", 5), ("port", 2)), string=True); b[3].put(K.shelf, 1.0, .35, 1.65, None, .22, must=False, things=(K.radio, K.MUG, K.BOTTLE)); b[1].put(K.poster, .6, .6, 1.45, -7.8, must=False, img=7); b[0].put(K.wall_clock, .36, .36, 1.9, -5.9, must=False, at=(3, 0)); K.rug(d, 1, -7.0, -1.1, 1.8, 1.4, 0, 4); K.windows(d, 1, "bl_biala", "zaluzja")
    toy_on(b[3], "telefon", phone_wall, .24, .34, 1.2, -.3, .16, must=False)


def fabryka(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    s.put(K.poster, 1.4, 1.4, 2.4, 6.8, must=False, img=8); e.put(K.poster, 1.2, 1.2, 2.2, 3.4, must=False, img=9); s.put(K.poster, 1.0, 1.0, 2.6, 2.4, must=False, img=8); s.put(K.wall_clock, .8, .8, 3.9, 4.5, must=False, rim="@bl_czarna", at=(2, 58))
    toy_on(n, "syrena_fab", rope_pull, .16, 1.2, 1.2, 3.1, .14, (.3, 1.3, .35), None, .10, must=False); toy_on(n, "odbij", clockin, .34, .52, 1.15, .4, .18, must=False)
    toy_on(e, "wajcha", lever_box, .2, .36, 1.2, -1.9, .12, (.3, .6, .3), "zab_dzwignia", .075, must=False)
    K.pipe(d, s, 5.15, -.6, 8.5, .09, "@tk_zielen"); K.pipe(d, s, 4.85, -.6, 8.5, .05, "@bl_czerwona", wheel=False); K.pipe(d, e, 4.9, r=.07, slot="@zolty"); s.put(K.pegboard, 1.6, .9, 1.25, 1.9, .08, must=False); K.bunting(d, (-.8, 4.9, -2.3), (8.5, 4.9, 3.6), ("@bl_czerwona", "@bl_biala"), .5, .26); e.put(K.fusebox, .7, .8, 1.2, .6, .1, must=False)
    c = [d.w(1, q) for q in "nsew"]; c[1].put(K.shelf, 1.3, .35, 1.6, None, .22, must=False, things=(K.TIN, K.MUG, K.PICKLES, K.MUG)); c[2].put(K.poster, .7, .7, 1.35, 2.8, must=False, img=8); c[3].put(K.wall_clock, .4, .4, 1.85, 2.9, must=False, at=(11, 59)); c[0].put(K.poster, .55, .55, 1.4, None, must=False, img=9); K.windows(d, 1, "tk_bordo", "firanka"); K.bunting(d, (-4.7, 2.45, 3.9), (-1.25, 2.45, 3.9), ("@bl_czerwona", "@bl_biala"), .16, .16); K.rug(d, 1, -3.0, 1.9, 2.0, 1.5, 3)
    x = [d.w(2, q) for q in "nsew"]; x[1].put(K.hooks, 1.4, 1.0, .9, None, .12, must=False, hang=("tk_granat", "tk_granat", None, "tk_szary"), wood="@stal"); x[3].put(K.poster, .6, .6, 1.5, -1.6, must=False, img=9); x[0].put(K.shelf, .8, .3, 1.35, None, .22, must=False, things=(K.SPRAY, K.TIN), wood="@bl_biala")
    k = [d.w(3, q) for q in "nsew"]; k[3].put(K.shelves, 1.3, .9, 1.3, 2.9, .22, must=False, things=(K.books(7), K.plant, K.books(5), K.photo(6))); k[1].put(K.picture, .7, .7, 1.5, None, must=False, img=0, fr="@zloto"); k[2].put(K.corkboard, 1.0, .75, 1.3, 3.0, must=False, notes=(1, 5, 9, 11), atlas="fabryka"); K.windows(d, 3, "tk_oliwka"); K.rug(d, 3, -2.9, -.6, 1.9, 1.5, 9); toy_on(k[2], "telefon", phone_wall, .24, .34, 1.2, .8, .16, must=False)
    p = [d.w(4, q) for q in "nsew"]; pics(p[1], ((5, .8, .8),), 1.35, "@zloto"); p[3].put(K.antlers, .8, .7, 1.7, 3.2, .16, must=False); p[2].put(K.picture, .8, .8, 1.5, 3.4, must=False, img=2, fr="@zloto"); p[3].put(K.dartless_trophies, 1.2, .35, 1.55, .4, .20, must=False); K.windows(d, 4, "tk_bordo", rod="@zloto"); K.rug(d, 4, -6.6, 1.0, 2.6, 2.1, 0); toy_on(p[1], "barek", K.shelf, .8, .35, 1.4, -8.0, .22, must=False, things=(K.BOTTLE, K.CUP, K.BOTTLE), wood="@drewno_mahon")


def chlodnia(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    s.put(K.poster, .95, .95, 1.6, -4.6, must=False, img=10); w.put(K.neon, 1.1, 1.3, 1.75, 2.6, .12, shape="lody", back="@bl_czarna", must=False); s.put(K.neon, .9, 1.1, 2.3, -1.2, .12, shape="lody", back="@bl_czarna", must=False); n.put(K.poster, .8, .8, 1.5, -3.6, must=False, img=9); s.put(K.pipe if False else K.fusebox, .5, .6, 1.4, -7.0, .1, must=False); K.pipe(d, s, 3.15, -8.5, 0, .07, "@bl_niebieska"); K.pipe(d, s, 2.95, -8.5, 0, .045, "@bl_czerwona", wheel=False)
    toy_on(s, "lody", clockin, .34, .52, 1.1, -3.0, .18, must=False); toy_on(e, "zamiec", lever_box, .2, .36, 1.2, 3.2, .12, (.3, .6, .3), "zab_dzwignia", .075, must=False)
    K.bunting(d, (-8.5, 3.3, .9), (-.1, 3.3, -.9), ("@bl_niebieska", "@bl_biala", "@bl_blekit")); K.bulbs(d, (-8.5, 3.45, 3.9), (0, 3.45, 3.9), .22, .36, ("@neon_cyjan", "@klosz"))
    c = [d.w(2, q) for q in "nsew"]; K.bulbs(d, (.4, 3.1, 2.0), (8.5, 3.1, 2.0), .30, .34, ("@neon_cyjan", "@neon", "@neon_zolty")); c[2].put(K.poster, .9, .9, 1.4, -1.5, must=False, img=10); toy_on(c[1], "pingwin", nothing, .5, .7, .9, 4.4, .2, must=False, img=None) if False else None
    b = [d.w(1, q) for q in "nsew"]; b[1].put(K.corkboard, .9, .7, 1.35, None, must=False, notes=(10, 5, 4, 14), atlas="chlodnia"); b[2].put(K.shelf, .9, .35, 1.6, None, .22, must=False, things=(K.TIN, K.MUG, K.radio)); b[3].put(K.hooks, .9, .9, .95, None, .12, must=False, hang=("tk_czerw", "tk_granat") if False else ("tk_bordo", "tk_granat", "tk_musztarda")); b[0].put(K.wall_clock, .34, .34, 1.9, None, must=False); K.windows(d, 1, "bl_biala", "zaluzja"); K.rug(d, 1, -7.0, -.9, 1.7, 1.3, 15); toy_on(b[3], "telefon", phone_wall, .24, .34, 1.2, -1.9, .16, must=False)


def zlomowisko(d):
    d.g.toy("pies", -4.25, .35, -1.22, 0, (.95, .6, .3)); d.g.toy("klakson", 5.0, .75, -1.10, 0, (1.2, .5, .3)); d.g.toy("klakson", -7.4, .75, -.95, 0, (1.2, .5, .3))
    b = [d.w(0, q) for q in "nsew"]
    b[1].put(K.poster, .7, .7, 1.4, None, must=False, img=15); b[3].put(K.shelf, 1.0, .35, 1.65, None, .22, must=False, things=(K.CUP, K.radio, K.MUG)); b[2].put(K.corkboard, .9, .65, 1.4, None, must=False, notes=(1, 3, 7, 12), atlas="zlom"); b[0].put(K.wall_clock, .34, .34, 1.9, None, must=False); K.windows(d, 0, "bl_biala", "zaluzja"); K.rug(d, 0, -6.95, 2.7, 1.7, 1.3, 10, 12)
    toy_on(b[2], "telefon", phone_wall, .24, .34, 1.25, None, .16, must=False); toy_on(b[3], "radio", K.shelf, .5, .3, 1.35, 1.7, .22, must=False, things=(K.radio,)); K.bunting(d, (-8.6, 2.48, 4.05), (-5.3, 2.48, 4.05), ("@bl_czerwona", "@zolty"), .15, .16)


def sklep_zoologiczny(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    n.put(K.neon, 1.0, 1.0, 2.45, -1.2, .10, shape="lapa", back="@bl_czarna", must=False); e.put(K.poster, .9, .9, 1.5, 2.9, must=False, img=12); w.put(K.poster, .9, .9, 1.5, 3.2, must=False, img=11); s.put(K.poster, .8, .8, 1.5, 3.4, must=False, img=11); w.put(K.shelf, 1.2, .35, 1.75, None, .22, must=False, things=(K.TIN, K.JAR, K.cat_fig("@pomarancz"), K.TIN, K.cat_fig("@bl_czarna")), wood="@zolty")
    toy_on(e, "chomik", K.sign, .42, .42, 1.25, -1.6, .14, (.5, .5, .3), "zab_chomik", .09, must=False, img=1, atlas="zoolog"); toy_on(n, "rekin", K.vent, .4, .34, 1.25, 3.4, .1, None, "zab_rekin", .04, must=False, slot="@bl_niebieska")
    K.bunting(d, (-8.5, 3.4, -.6), (-2.2, 3.4, -2.4), ("@bl_mieta", "@pomarancz", "@bl_biala")); K.rug(d, 0, -2.0, .4, 1.9, 1.9, 2); K.windows(d, 0, "tk_zielen", "roleta", rod="@drewno_jasne")
    z = [d.w(1, q) for q in "nsew"]; z[1].put(K.shelves, 1.5, .9, 1.35, None, .22, must=False, things=(K.TIN, K.JAR, K.SPRAY, K.TIN), wood="@bl_biala"); z[2].put(K.poster, .8, .8, 1.45, 2.6, must=False, img=12); z[3].put(K.pegboard, 1.1, .8, 1.2, 3.0, must=False); z[2].put(K.hooks, 1.0, .95, .95, .2, .12, must=False, hang=("tk_biel", "tk_zielen", "tk_roz")); K.rug(d, 1, 6.6, 1.2, 1.7, 1.7, 12); K.bulbs(d, (4.8, 3.4, 3.9), (8.5, 3.4, 3.9))
    toy_on(z[1], "kaczka", K.shelf, .5, .3, 1.15, 8.0, .22, must=False, things=(K.cat_fig("@zolty"),))


def dom_pogrzebowy(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    K.panels(d, 0, "@listwa_biala", 1.35, 3.1, 1.0, walls="nse"); toy_on(n, "organy", organ, 1.5, 2.3, .02, -1.0, .30, (1.4, .9, .5), None, .25, at=(0, .8), must=False) or toy_on(s, "organy", organ, 1.4, 2.2, .02, None, .30, (1.4, .9, .5), None, .25, at=(0, .8), must=False)
    s.put(K.picture, .8, .8, 1.5, -.4, must=False, img=13, atlas="plansze", fr="@zloto"); [s.put(K.sconce, .2, .42, 1.75, x, .22, must=False) for x in (-5.6, -2.4)]; [n.put(K.sconce, .2, .42, 1.75, x, .22, must=False) for x in (-5.6, -2.4)]
    toy_on(e, "ksiega", book_table, .55, .12, 1.0, None, .34, (.6, .3, .4), None, .2, must=False)
    v = [d.w(1, q) for q in "nsew"]; K.panels(d, 1, "@zloto", .25, 1.05, .8); v[2].put(K.picture, .9, .9, 1.45, None, must=False, img=13, atlas="plansze", fr="@zloto"); v[1].put(K.sconce, .2, .42, 1.8, 3.4, .22, must=False); v[1].put(K.sconce, .2, .42, 1.8, 7.4, .22, must=False); K.windows(d, 1, "tk_fiolet", rod="@zloto"); K.rug(d, 1, 5.4, -.7, 3.6, 2.0, 13); toy_on(v[1], "dzwonek_trumna", nothing, .3, .6, 1.5, 6.4, .2, (.45, .8, .4), "zab_dzwon", .14, must=False, at=(0, .55))
    b = [d.w(2, q) for q in "nsew"]; b[2].put(K.picture, .8, .8, 1.5, None, must=False, img=6, fr="@zloto"); b[1].put(K.shelves, 1.2, .9, 1.3, 3.6, .22, must=False, things=(K.books(6), K.CANDLE, K.books(5), K.VASE)); b[0].put(K.picture, .6, .6, 1.6, None, must=False, img=1, fr="@zloto"); K.windows(d, 2, "tk_fiolet", rod="@zloto"); K.rug(d, 2, 5.4, 2.7, 2.6, 1.7, 13); toy_on(b[3], "telefon", phone_wall, .24, .34, 1.2, None, .16, must=False)


def stary_dwor(d):
    G = "@zloto"
    a = [d.w(0, q) for q in "nsew"]; K.windows(d, 0, "tk_bordo", rod=G); a[2].put(K.antlers, .9, .8, 1.75, 2.6, .16, must=False); a[1].put(K.picture, .8, .8, 1.5, -3.6, must=False, img=14, fr=G, b=.08); toy_on(a[1], "organy", organ, 1.1, 1.9, .02, -4.6, .30, (1.4, .9, .5), None, .25, at=(0, .8), must=False); [a[1].put(K.sconce, .2, .42, 1.6, x, .22, must=False) for x in (-7.6, -3.2)]
    b = [d.w(1, q) for q in "nsew"]; b[3].put(K.picture, .7, .7, 1.5, None, must=False, img=5, fr=G, b=.08); b[2].put(K.antlers, .8, .7, 1.8, .2, .16, must=False); toy_on(b[1], "dzwon", nothing, .3, .6, 1.5, None, .2, (.45, .8, .4), "zab_dzwon", .14, must=False, at=(0, .55)); [b[2].put(K.sconce, .2, .42, 1.6, z, .22, must=False) for z in (-1.8, 1.6)]
    c = [d.w(2, q) for q in "nsew"]; K.windows(d, 2, "tk_granat", rod=G); c[0].put(K.picture, .8, .8, 1.4, 5.6, must=False, img=14, atlas="plansze", fr=G); toy_on(c[2], "czaszka", K.shelf, .8, .35, 1.4, 2.6, .22, must=False, things=(K.CANDLE, K.BUDDHA, K.GLOBE, K.CANDLE), wood="@drewno_mahon")
    e = [d.w(3, q) for q in "nsew"]; K.windows(d, 3, "tk_bordo", rod=G); e[1].put(K.picture, .9, .9, 1.35, -5.4, must=False, img=14, fr=G, b=.09); e[3].put(K.cuckoo, .42, .72, 1.3, -1.2, .2, must=False); e[2].put(K.antlers, .8, .7, 1.7, 3.0, .16, must=False)
    h = [d.w(4, q) for q in "nsew"]; K.windows(d, 4, "tk_fiolet", rod=G); K.rug(d, 4, .3, -.9, 1.9, 1.7, 13); h[1].put(K.picture, .8, .8, 1.4, None, must=False, img=9, fr=G, b=.09); h[3].put(K.picture, .7, .7, 1.4, None, must=False, img=7, fr=G, b=.08); toy_on(h[0], "telefon_zaswiaty", phone_wall, .24, .34, 1.2, None, .16, must=False, slot="@bl_czarna")
    s = [d.w(5, q) for q in "nsew"]; K.windows(d, 5, "tk_bordo", rod=G); K.rug(d, 5, 5.7, .9, 2.8, 2.2, 0, 90); s[1].put(K.picture, .8, .8, 1.35, None, must=False, img=2, fr=G, b=.08); s[2].put(K.picture, .8, .8, 1.35, None, must=False, img=14, fr=G, b=.08); [s[1].put(K.sconce, .2, .42, 1.6, x, .22, must=False) for x in (4.0, 7.4)]


def babcia(d):
    h = [d.w(0, q) for q in "nsew"]; [h[i].put(K.plates, 1.0, .5, 1.55, z, must=False) for i, z in ((2, 1.6), (3, -1.2))]; pics(h[2], ((6, .42, .42), (8, .42, .42)), 1.5, "@zloto"); pics(h[3], ((15, .4, .4), (0, .42, .42)), 1.5); K.rug(d, 0, 0, .9, 1.0, 3.0, 3); K.rug(d, 0, 0, -2.75, .95, .95, 8); toy_on(h[1], "domofon", phone_wall, .24, .34, 1.3, None, .16, must=False)
    s = [d.w(1, q) for q in "nsew"]; K.windows(d, 1, "tk_musztarda"); pics(s[1], ((0, .75, .6), (6, .5, .5), (1, .7, .55)), 1.4, "@zloto"); s[2].put(K.picture, .6, .6, 1.5, None, must=False, img=7); K.rug(d, 1, -4.1, -1.4, 2.6, 2.0, 0, 90); toy_on(s[1], "kukulka", K.cuckoo, .42, .74, 1.3, -2.0, .2, (.5, .7, .3), "zab_kukulka", .06, must=False, at=(0, .56)); s[0].put(K.shelf, .9, .35, 1.7, None, .22, must=False, things=(K.cat_fig(), K.VASE2, K.cat_fig("@bl_roz"), K.cat_fig("@bl_czarna"))); s[3].put(K.shelf, .9, .35, 1.75, None, .22, must=False, things=(K.cat_fig(), K.VASE, K.photo(6), K.cat_fig("@pomarancz")))
    k = [d.w(2, q) for q in "nsew"]; K.windows(d, 2, "tk_krem", "firanka"); k[0].put(K.plates, 1.6, .55, 1.6, -3.5, must=False, n=7); k[3].put(K.picture, .6, .6, 1.5, 2.4, must=False, img=8); toy_on(k[1], "spizarnia", K.shelves, 1.3, .9, 1.4, None, .22, must=False, things=(K.PICKLES, K.JAR, K.PLUMS, K.KRAUT, K.PEACH, K.BEETS, K.PICKLES, K.JAR)); k[2].put(K.wall_clock, .36, .36, 1.8, None, must=False, rim="@bl_mieta", at=(4, 20)); K.rug(d, 2, -3.6, 2.0, 2.0, 2.0, 2)
    b = [d.w(3, q) for q in "nsew"]; K.windows(d, 3, "tk_pudr"); b[1].put(K.picture, .7, .7, 1.5, 3.6, must=False, img=15, fr="@zloto"); b[2].put(K.picture, .55, .55, 1.5, None, must=False, img=4); b[3].put(K.shelf, .8, .35, 1.6, None, .22, must=False, things=(K.cat_fig("@bl_roz"), K.photo(6), K.VASE2)); K.rug(d, 3, 3.3, -1.5, 1.9, 1.9, 2)
    t = d.w(4, "w"); t.put(K.shelf, .9, .35, 1.6, None, .22, must=False, things=(K.SPRAY, K.TIN, K.SPRAY), wood="@bl_biala"); K.rug(d, 4, 1.95, 2.0, 1.1, .8, 12); d.w(4, "e").put(K.hooks, .8, .9, .95, None, .12, must=False, hang=("tk_roz", "tk_biel", "tk_blekit") if False else ("tk_roz", "tk_biel", "tk_lila"))
    m = [d.w(5, q) for q in "nsew"]; K.windows(d, 5, "tk_oliwka"); pics(m[1], ((4, .6, .6), (3, .7, .55)), 1.45, "@zloto"); toy_on(m[2], "radio", K.shelf, .9, .35, 1.45, None, .22, must=False, things=(K.radio, K.cat_fig(), K.VASE)); K.rug(d, 5, 4.5, 1.8, 2.0, 1.7, 9)
    for r, x0, x1, z in ((1, -6.0, -1.1, .20), (5, 3.1, 6.0, 3.7)):       # serwetki na sznurku i zioła pod sufitem
        K.bunting(d, (x0, 2.78, z), (x1, 2.78, z), ("@tk_biel", "@tk_krem", "@tk_roz"), .14, .20)


def tesciowa(d):
    s = [d.w(0, q) for q in "nsew"]; K.windows(d, 0, "tk_bordo", rod="@zloto"); s[1].put(K.picture, .95, .95, 1.4, -2.0, must=False, img=9, fr="@zloto", b=.08); s[2].put(K.picture, .8, .6, 1.5, None, must=False, img=1, fr="@zloto", b=.06); s[3].put(K.plates, .9, .5, 1.6, None, must=False); K.rug(d, 0, -3.8, -1.2, 2.6, 2.0, 0, 90); K.panels(d, 0, "@listwa_biala", .18, .85, .8, must=False)
    toy_on(s[1], "kukulka", K.cuckoo, .42, .74, 1.3, -4.9, .2, (.5, .7, .3), "zab_kukulka", .06, must=False, at=(0, .56)) or toy_on(s[3], "kukulka", K.cuckoo, .42, .74, 1.3, None, .2, (.5, .7, .3), "zab_kukulka", .06, must=False, at=(0, .56))
    k = [d.w(1, q) for q in "nsew"]; K.windows(d, 1, "tk_bordo", "firanka"); k[3].put(K.shelf, 1.0, .35, 1.6, None, .22, must=False, things=(K.JAR, K.TIN, K.PICKLES, K.JAR)); k[2].put(K.plates, 1.3, .5, 1.6, None, must=False, n=6); toy_on(k[0], "skarbonka", K.shelf, .5, .3, 1.35, -1.9, .22, must=False, things=(K.cat_fig("@bl_roz"),)); K.rug(d, 1, -3.6, 2.4, 1.9, 1.4, 3)
    h = [d.w(2, q) for q in "nsew"]; pics(h[3], ((9, .5, .5), (6, .45, .45)), 1.5, "@zloto"); h[2].put(K.picture, .6, .6, 1.45, 1.9, must=False, img=9, fr="@zloto"); h[1].put(K.hooks, .9, .95, .95, None, .12, must=False, hang=("tk_bordo", "tk_szary", None)); K.rug(d, 2, .05, -.4, 1.0, 2.8, 3); K.rug(d, 2, .05, -2.75, .95, .95, 8); toy_on(h[0], "domofon", phone_wall, .24, .34, 1.3, None, .16, must=False)
    d.w(3, "w").put(K.shelf, .7, .3, 1.5, None, .22, must=False, things=(K.SPRAY, K.TIN), wood="@bl_biala"); d.w(3, "s").put(K.picture, .4, .4, 1.6, None, must=False, img=9); K.rug(d, 3, .1, 3.1, .9, .7, 12)
    b = [d.w(4, q) for q in "nsew"]; K.windows(d, 4, "tk_pudr"); b[1].put(K.picture, .8, .8, 1.45, 3.6, must=False, img=15, fr="@zloto", b=.06); b[3].put(K.picture, .6, .6, 1.5, None, must=False, img=4, fr="@zloto"); b[0].put(K.picture, .5, .5, 1.5, None, must=False, img=8); K.rug(d, 4, 3.6, -1.2, 2.4, 1.9, 4)
    g = [d.w(5, q) for q in "nsew"]; K.windows(d, 5, "tk_musztarda"); g[1].put(K.picture, .8, .8, 1.4, None, must=False, img=0, fr="@drewno_mahon"); g[3].put(K.dartless_trophies, 1.2, .35, 1.65, None, .20, must=False); g[0].put(K.shelves, 1.2, .8, 1.35, 3.4, .22, must=False, things=HOME); K.rug(d, 5, 3.6, 2.2, 2.4, 1.8, 9)


def rozwod(d):
    a = [d.w(0, q) for q in "nsew"]; K.windows(d, 0, "tk_roz"); K.rug(d, 0, -4.2, -2.2, 2.2, 1.6, 4); a[2].put(K.neon, .7, .7, 1.7, None, .1, shape="serce", back="@bl_czarna", must=False)
    b = [d.w(1, q) for q in "nsew"]; K.rug(d, 1, -4.2, .05, 2.2, 1.5, 14); toy_on(b[2], "rzutki", dartboard, .5, .5, 1.45, None, .06, must=False); b[1].put(K.picture, .6, .6, 1.5, -4.6, must=False, img=3, atlas="plansze", fr="@bl_czarna")
    k = [d.w(2, q) for q in "nsew"]; K.windows(d, 2, "tk_biel", "firanka"); k[3].put(K.shelf, .9, .35, 1.6, None, .22, must=False, things=(K.MUG, K.JAR, K.TIN)); k[2].put(K.wall_clock, .36, .36, 1.8, None, must=False, at=(6, 30)); K.papers(d, 2, -3.6, 2.6, 7, 1.4, 5, "naklejki", (0, 1, 5, 14)); toy_on(k[0], "talerze", K.plates, 1.1, .5, 1.5, None, .05, must=False, n=5)
    h = [d.w(3, q) for q in "nsew"]; h[3].put(K.picture, .5, .5, 1.5, None, must=False, img=6, fr="@zloto", tilt=.1); K.rug(d, 3, .1, -1.4, 1.3, 2.4, 3, 6); K.papers(d, 3, 1.4, -.5, 9, 1.3, 7, "naklejki", (0, 1, 5)); toy_on(h[0], "domofon", phone_wall, .24, .34, 1.3, None, .16, must=False)
    g = [d.w(5, q) for q in "nsew"]; g[3].put(K.pegboard, 1.8, .95, 1.2, None, .08, must=False); g[2].put(K.poster, .7, .7, 1.4, None, must=False, img=15); g[1].put(K.shelf, 1.2, .35, 1.65, None, .22, must=False, things=(K.TIN, K.SPRAY, K.radio, K.TIN))
    s = [d.w(6, q) for q in "nsew"]; K.windows(d, 6, "tk_roz"); s[1].put(K.picture, .8, .8, 1.45, -4.4, must=False, img=11, fr="@zloto", mat="@papier"); K.bulbs(d, (-6.4, 5.3, .9), (-1.2, 5.3, .9), .2, .28); s[2].put(K.shelf, .9, .35, 1.6, None, .22, must=False, things=(K.CANDLE, K.BUDDHA, K.VASE2, K.CANDLE)); K.rug(d, 6, -3.7, -1.3, 2.4, 2.0, 4, 4)
    j = [d.w(7, q) for q in "nsew"]; K.windows(d, 7, "tk_granat"); j[1].put(K.poster, .8, .8, 1.35, None, must=False, img=3); j[2].put(K.neon, .8, .8, 1.7, None, .1, shape="blyskawica", back="@bl_czarna", must=False); j[0].put(vinyls, 1.5, .5, 1.55, None, must=False, n=4); K.rug(d, 7, -3.8, 2.6, 2.0, 1.6, 14); j[3].put(K.dartless_trophies, 1.0, .35, 1.6, None, .20, must=False)
    u = [d.w(8, q) for q in "nsew"]; K.windows(d, 8, "tk_krem"); pics(u[1], ((6, .5, .5),), 1.4, "@zloto"); u[2].put(K.picture, .6, .6, 1.45, None, must=False, img=1); K.rug(d, 8, .2, 1.0, 1.4, 2.4, 3); d.w(9, "n").put(K.hooks, .8, .9, .95, None, .12, must=False, hang=("tk_roz", "tk_granat")); d.w(9, "e").put(K.shelf, .7, .3, 1.5, None, .22, must=False, things=(K.SPRAY,), wood="@bl_biala"); K.rug(d, 9, 2.0, -2.4, 1.0, .8, 12)


def willa(d):
    s = [d.w(0, q) for q in "nsew"]; s[2].put(K.neon, 1.0, 1.0, 1.7, None, .1, shape="usta", back="@bl_czarna", must=False); s[1].put(K.picture, .9, .9, 1.4, None, must=False, img=12, fr="@zloto"); s[3].put(K.picture, .9, .9, 1.35, 2.2, must=False, img=10, fr="@zloto", mat="@papier"); K.rug(d, 0, -5.9, -.8, 2.6, 2.0, 15); K.windows(d, 0, "tk_pudr", rod="@zloto"); s[0].put(K.shelves, .9, .8, 1.3, None, .22, must=False, things=(K.BUDDHA, K.plant, K.CANDLE, K.VASE2), wood="@bl_biala")
    h = [d.w(1, q) for q in "nsew"]; h[1].put(K.picture, .8, .8, 1.45, None, must=False, img=12, fr="@zloto"); h[2].put(mirror_big, .7, 1.5, .5, None, .04, must=False, fr="@zloto"); K.rug(d, 1, -2.0, -1.5, 1.3, 2.0, 4); h[3].put(K.neon, .7, .7, 1.7, None, .1, shape="serce", back="@bl_czarna", must=False)
    t = [d.w(2, q) for q in "nsew"]; toy_on(t[2], "selfie", K.neon, .9, .9, 1.45, None, .1, (.9, 1.0, .3), None, .08, must=False, shape="serce"); t[1].put(K.picture, .8, .8, 1.4, None, must=False, img=12, fr="@bl_roz"); toy_on(t[3], "konfetti", alarm_box, .24, .24, 1.25, None, .12, None, "zab_guzik", .05, must=False); K.rug(d, 2, .8, -.8, 2.0, 1.8, 11); K.bunting(d, (-.45, 2.95, -2.6), (2.0, 2.95, 1.95), ("@bl_roz", "@zloto", "@bl_biala"), .2, .16)
    for i, (x, z, y) in enumerate(((1.85, 1.8, 2.45), (1.65, 1.92, 2.2), (1.9, 1.55, 2.15), (1.7, 1.65, 2.6))):
        K.balloon(d, x, y, z, ("@bl_roz", "@zloto", "@bl_biala", "@bl_roz")[i], .8)
    d.w(3, "w").put(K.picture, .5, .5, 1.55, None, must=False, img=12, fr="@zloto"); K.rug(d, 3, .8, 3.0, 1.1, .8, 4); d.w(3, "s").put(K.shelf, .8, .3, 1.4, None, .22, must=False, things=(K.SPRAY, K.CANDLE, K.SPRAY), wood="@bl_biala")
    b = [d.w(4, q) for q in "nsew"]; K.windows(d, 4, "tk_pudr", rod="@zloto"); b[2].put(K.picture, .9, .9, 1.45, None, must=False, img=11, fr="@zloto"); b[1].put(K.picture, .7, .7, 1.4, None, must=False, img=10, fr="@zloto"); K.rug(d, 4, -5.7, -1.4, 2.8, 2.0, 4); b[3].put(K.neon, .7, .7, 1.7, None, .1, shape="usta", back="@bl_czarna", must=False)
    c = [d.w(5, q) for q in "nsew"]; c[2].put(K.shelves, 1.3, 1.0, 1.1, None, .22, must=False, things=(K.SPRAY, K.VASE2, K.SPRAY, K.CANDLE), wood="@bl_biala"); c[1].put(K.hooks, 1.6, 1.0, .9, None, .12, must=False, hang=("tk_roz", "tk_pudr", "tk_lila", "tk_biel"), wood="@zloto"); K.rug(d, 5, -5.6, 2.2, 1.8, 1.8, 11); K.windows(d, 5, "tk_pudr", rod="@zloto"); c[0].put(mirror_big, .8, 1.6, .45, None, .04, must=False, fr="@zloto")
    d.w(6, "w").put(K.picture, .5, .5, 1.5, None, must=False, img=12, fr="@zloto"); K.rug(d, 6, -1.9, -2.5, 1.0, .8, 4); u = [d.w(7, q) for q in "nsew"]; u[1].put(K.picture, .7, .7, 1.45, None, must=False, img=12, fr="@zloto"); K.rug(d, 7, -2.4, 1.0, 1.0, 2.4, 15)


def mikro(d):
    h = [d.w(0, q) for q in "nsew"]; h[2].put(K.neon, .7, .7, 1.8, None, .1, shape="serce", must=False); h[1].put(K.poster, .7, .7, 1.5, None, must=False, img=4); K.rug(d, 0, 1.9, -1.4, 1.5, 1.1, 8); K.bulbs(d, (.4, 3.3, -.35), (3.5, 3.3, -.35), .2, .3)
    c = [d.w(1, q) for q in "nsew"]; pics(c[0], ((13, .45, .45), (1, .45, .45), (7, .45, .45), (13, .45, .45)), 1.5, "@bl_czarna"); [K.rug(d, 1, x, .5, 2.2, .7, 3, 0) for x in (-6.9, -3.2, .5)]; [c[0].put(K.sconce, .2, .42, 1.75, x, .2, must=False, metal="@bl_czarna") for x in (-7.8, -4.4, -1.2)]
    a = [d.w(2, q) for q in "nsew"]; K.windows(d, 2, "tk_musztarda", "roleta"); a[2].put(K.shelf, 1.0, .35, 1.85, None, .22, must=False, things=(K.plant, K.books(4), K.MUG)); a[1].put(K.neon, .5, .5, 1.85, None, .1, shape="serce", must=False); a[3].put(K.picture, .45, .45, 1.6, None, must=False, img=13, fr="@bl_czarna"); K.rug(d, 2, -7.1, 2.9, 1.0, 1.0, 2); toy_on(a[2], "sasiad", K.sign, .34, .34, 1.4, None, .03, must=False, img=12, atlas="mikro")
    K.bulbs(d, (-8.6, 3.2, 1.3), (-5.75, 3.2, 4.05), .25, .28)


def stairs_common(d):
    pass


def czwarte(d):
    h = [d.w(0, q) for q in "nsew"]; pics(h[3], ((6, .45, .45),), 1.5, "@zloto"); h[2].put(K.hooks, .9, .95, .95, None, .12, must=False, hang=("tk_szary", "tk_bordo", None)); K.rug(d, 0, .1, -1.2, 1.1, 1.9, 3); toy_on(h[0], "domofon", phone_wall, .24, .34, 1.3, None, .16, must=False)
    k = [d.w(1, q) for q in "nsew"]; K.windows(d, 1, "tk_zielen", "firanka"); k[3].put(K.shelf, 1.0, .35, 1.6, None, .22, must=False, things=(K.PICKLES, K.TIN, K.JAR)); k[2].put(K.plates, 1.1, .5, 1.6, None, must=False); K.rug(d, 1, .1, 2.4, 1.2, 1.7, 2)
    s = [d.w(2, q) for q in "nsew"]; K.windows(d, 2, "tk_bordo", rod="@zloto"); s[1].put(K.picture, .9, .7, 1.45, -3.2, must=False, img=2, fr="@zloto", b=.07); s[2].put(K.picture, .6, .6, 1.5, None, must=False, img=15, fr="@zloto"); toy_on(s[1], "kukulka", K.cuckoo, .42, .74, 1.4, -4.6, .2, (.5, .7, .3), "zab_kukulka", .06, must=False, at=(0, .56)); K.rug(d, 2, -3.2, -.6, 2.4, 1.9, 0); K.panels(d, 2, "@listwa_biala", .2, .9, .8)
    b = [d.w(3, q) for q in "nsew"]; K.windows(d, 3, "tk_pudr"); b[1].put(K.picture, .7, .7, 1.45, None, must=False, img=4, fr="@zloto"); b[2].put(K.picture, .55, .55, 1.5, None, must=False, img=8); K.rug(d, 3, -7.0, -.6, 1.9, 1.9, 2)
    m = [d.w(4, q) for q in "nsew"]; K.windows(d, 4, "tk_oliwka"); m[2].put(K.antlers, .7, .6, 1.8, None, .16, must=False); m[0].put(K.shelves, 1.3, .8, 1.35, None, .22, must=False, things=HOME); m[1].put(K.picture, .6, .5, 1.5, None, must=False, img=0, fr="@zloto"); K.rug(d, 4, -6.2, 2.9, 2.2, 1.6, 9)
    d.w(5, "s").put(K.shelf, .8, .3, 1.5, None, .22, must=False, things=(K.SPRAY, K.TIN), wood="@bl_biala"); d.w(5, "e").put(K.hooks, .8, .9, .95, None, .12, must=False, hang=("tk_biel", "tk_zielen")); K.rug(d, 5, -2.5, 2.8, 1.0, .8, 12)


def winda(d):
    """M-4 po cioci w bloku z 1976: każda rzecz ma swoje miejsce względem mebli i okien (numery: pokoje flat_m4)."""
    g = d.g
    # przedpokój: płaszcze nad parasolami, klucze przy drzwiach, telefon obok łuku, wycieraczka pod progiem
    n, s, e, w = (d.w(0, q) for q in "nsew")
    s.put(K.coats, .74, 1.10, .95, -.70, .085, .0, .2, dy=(0, .05, .1), cols=("tk_granat", "tk_bordo", "tk_oliwka")); n.put(K.key_rack, .30, .20, 1.50, 1.05, .05, .01, .2); toy_on(n, "domofon", phone_wall, .24, .34, 1.36, -.86, .16, must=False, slot="@bl_mieta"); K.rug(d, 0, .86, -1.32, .80, .54, 8, 90); K.rug(d, 0, -.15, -1.35, .95, 1.25, 3, 90)
    e.put(K.picture, .42, .42, 1.46, -2.24, .06, .02, .2, img=8, fr="@drewno_mahon")
    # kuchnia: lamperia olejna, półki ze szkłem nad stołem, makatka, ścierki przy zlewie, zegar nad drzwiami
    n, s, e, w = (d.w(1, q) for q in "nsew")
    for W in (n, e, w):
        K.mural(d, W, [(flat(.10), flat(1.12), "@front_kremowy"), (flat(1.12), flat(1.15), "@tk_zielen")], .5)
    K.windows(d, 1, "tk_musztarda", "firanka"); K.sills(d, 1, 4)
    e.put(K.tapestry, .74, .72, 1.28, 1.30, .04, .02, .1); toy_on(w, "radio", K.shelves, 1.25, .92, 1.22, 1.25, .22, None, None, .22, must=False, things=(K.radio, K.JAR, K.SUGAR, K.PICKLES, K.MUG, K.PLUMS, K.MUG2, K.PEACH, K.TIN, K.KRAUT)); w.put(K.towel_rail, .46, .62, .92, 2.75, .10, .02, .3, cols=("tk_krem", "tk_zielen")); n.put(K.wall_clock, .34, .34, 2.24, .50, .06, .0, .3, must=False, rim="@bl_mieta", at=(4, 5)); w.put(K.plates, .95, .46, 1.60, 2.95, .05, .03, .5, must=False, n=5); K.rug(d, 1, -.35, 2.75, 1.05, 1.05, 2)
    # duży pokój: jednorożec na rykowisku nad wersalką, kinkiety po bokach, rodzina nad fotelem, kukułka
    n, s, e, w = (d.w(2, q) for q in "nsew"); K.windows(d, 2, "tk_pomarancz")
    s.put(K.picture, 1.15, .82, 1.22, -3.72, .06, .02, .06, img=0, fr="@zloto", b=.085); [s.put(K.sconce, .20, .42, 1.42, x, .085, .02, .12, must=False) for x in (-4.60, -2.86)]
    e.put(K.picture, .48, .48, 1.42, .10, .06, .02, .12, img=6, fr="@drewno_mahon"); toy_on(e, "kukulka", K.cuckoo, .40, .72, 1.36, .86, .2, (.5, .7, .3), "zab_kukulka", .06, must=False, at=(0, .55)); K.rug(d, 2, -3.72, -.45, 2.7, 1.9, 1); K.sills(d, 2, 7)
    # pokój "dziecka", które ma 34 lata: plakaty w rzędzie, półka nad biurkiem, lampki przy oknie
    n, s, e, w = (d.w(3, q) for q in "nsew"); K.windows(d, 3, "tk_granat")
    w.put(K.shelf, .92, .36, 1.42, -1.72, .22, .02, .1, things=(K.CUP, K.GLOBE, K.books(6), K.CUP)); s.put(K.poster, .80, .92, 1.10, -8.18, .04, .02, .1, img=3); s.put(K.poster, .80, .92, 1.10, -7.36, .04, .02, .2, img=1); e.put(K.poster, .80, .92, 1.12, -.72, .04, .02, .2, img=4); e.put(K.poster, .80, .92, 1.12, -1.50, .04, .02, .2, img=2); w.put(vinyls, .95, .44, 1.72, .72, .03, .02, .2, must=False, n=3); K.rug(d, 3, -7.0, -.35, 1.7, 1.7, 14); K.bulbs(d, (-8.6, 14.72, -2.46), (-6.1, 14.72, -2.46), .12, .20)
    # sypialnia: obraz nad łóżkiem, dywanik przy łóżku, zdjęcie nad komodą
    n, s, e, w = (d.w(4, q) for q in "nsew"); K.windows(d, 4, "tk_braz")
    w.put(K.picture, .98, .70, 1.32, 2.95, .06, .02, .06, img=2, fr="@zloto", b=.075); n.put(K.picture, .44, .44, 1.45, -7.35, .06, .02, .3, img=15); n.put(K.picture, .44, .44, 1.45, -6.75, .06, .02, .3, img=8); K.rug(d, 4, -5.55, 2.85, 1.35, 1.9, 9); K.sills(d, 4, 9)
    # łazienka: kubek i mydło pod lustrem, ręczniki, papier przy sedesie, półka nad pralką
    n, s, e, w = (d.w(5, q) for q in "nsew"); w.put(K.towel_rail, .62, .78, .90, 2.35, .10, .02, .3, cols=("tk_krem", "tk_pomarancz")); s.put(K.paper_roll, .13, .15, .72, -2.05, .12, .02, .15); w.put(K.shelf, .62, .36, 1.62, 3.72, .22, .02, .2, things=(K.SHAMPOO, K.TIN, K.SPRAY), wood="@bl_biala", br="@chrom"); K.rug(d, 5, -2.0, 2.55, .80, .55, 3, 90)


# --- druga warstwa: murale i duże formy pod sufitem ---
def wave(m, k, l, ph=0.0):
    return lambda a: m + k * math.sin(a / l + ph)


def flat(v):
    return lambda a: v


def zig(m, k, l, ph=0.0):
    return lambda a: m + k * abs(((a + ph) / l) % 1 * 2 - 1)


def more_silownia(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    for W, b in ((e, .32), (s, .22), (n, -.22)):
        z = 2.9 if b > 0 else 4.6; up = lambda q, b=b, z=z: (lambda a: z + q + b * a)
        K.mural(d, W, [(up(0), up(.42), "@bl_czerwona"), (up(.50), up(.72), "@zolty"), (up(.80), up(.90), "@bl_czarna")])
    K.rings(d, 1.9, 2.55, .45, 5.70); d.g.toy("prysznic", -8.30, 1.75, -1.6, 90, (.6, 1.2, .7)); d.g.toy("prysznic", -8.30, 1.75, 0, 90, (.6, 1.2, .7)); d.g.toy("prysznic", -8.30, 1.75, 1.6, 90, (.6, 1.2, .7))
    for r in (3,):
        W = d.w(r, "s"); K.mural(d, W, [(flat(1.20), flat(1.32), "@zolty"), (flat(1.36), flat(1.42), "@bl_czarna")])
    b = d.w(2, "e"); b.put(K.hooks, 1.2, .95, .95, 3.0, .12, must=False, hang=("tk_biel", "tk_zielen", "tk_biel", "tk_roz"), wood="@bl_biala"); K.mural(d, d.w(2, "w"), [(wave(2.22, .06, .35), wave(2.34, .06, .35), "@tk_zielen")])


def more_klub(d):
    z = [d.w(4, q) for q in "nsew"]; z[0].put(K.corkboard, .9, .7, 1.35, None, must=False, notes=(6, 10, 12, 4), atlas="klub"); z[3].put(K.poster, .7, .7, 1.45, None, must=False, img=8); z[2].put(K.shelf, .9, .35, 1.75, None, .22, must=False, things=(K.TIN, K.MUG, K.JAR)); d.w(1, "s").put(K.sign, .5, .5, 1.75, -5.75, must=False, img=10, atlas="klub")
    for q, k in (("n", 5), ("s", 6), ("w", 5), ("e", 5)):
        K.splats(d, d.w(1, q), k, seed=k)
    K.splats(d, d.w(2, "n"), 5, seed=3, y=(.5, 2.6)); K.splats(d, d.w(2, "s"), 5, seed=9, y=(.5, 2.6)); K.splats(d, d.w(0, "e"), 3, seed=4)


def more_galeria(d):
    r = random.Random(4); C = ("@bl_czerwona", "@zolty", "@bl_niebieska", "@bl_roz", "@bl_mieta", "@pomarancz", "@bl_biala")
    for i in range(13):                                          # parasolki pod sufitem: instalacja "Prognoza"
        K.umbrella(d, -3.1 + (i % 7) * 1.05 + r.uniform(-.15, .15), r.uniform(3.35, 3.85), -1.7 + (i // 7) * 1.15 + r.uniform(-.2, .2), C[i % 7], r.uniform(.34, .48), r.uniform(.1, .7), r.uniform(0, 6))
    for q, k in (("n", 4), ("s", 7), ("w", 5), ("e", 5)):
        K.splats(d, d.w(2, q), k, seed=k + 2, y=(.3, 3.2), k=(.2, .6))
    K.dots(d, 1, ((-2.6, 2.6), (0, 3.2), (2.6, 2.4)), "@zolty", .55, ring=True); K.mural(d, d.w(0, "s"), [(wave(2.7, .35, .8), wave(3.0, .4, .8, .4), "@bl_czerwona"), (wave(3.06, .4, .8, .4), wave(3.3, .3, .9, .2), "@zolty")])


def more_startup(d):
    for q in ("w", "e"):
        K.mural(d, d.w(0, q), [(wave(.0, 0, 1), wave(.55, .16, .55), "@tk_fiolet"), (wave(.55, .16, .55), wave(.72, .16, .55, .2), "@zolty")])
    K.mural(d, d.w(1, "e"), [(flat(0), zig(.4, .8, 1.1), "@tk_fiolet")]); K.mural(d, d.w(4, "e"), [(flat(0), flat(1.0), "@bl_mieta"), (flat(1.04), flat(1.10), "@zolty")]); K.mural(d, d.w(4, "w"), [(flat(0), flat(1.0), "@bl_mieta"), (flat(1.04), flat(1.10), "@zolty")]); K.dots(d, 2, ((-1.6, 2.4), (-.7, 3.0), (.2, 2.4)), "@zolty", .22)


def crate_net(g, x, y, z):
    """Zbita z desek skrzynia w pasach na haku; z boku wystaje macka albo słoma."""
    r = random.Random(int(x * 50)); hx = lambda a, b, c, d_, e, f, sl, k=.008: g.soft_hexa([[[V(x + p, y - .78 + q, z + w) for w in (e, f)] for q in (c, d_)] for p in (a, b)], sl, b=k)
    hx(-.33, .33, .03, .49, -.25, .25, "@czarny", .004)
    for i in range(4):
        c, e = .02 + i * .122, .02 + (i + 1) * .122 - .010
        for q in (-1, 1):
            hx(-.35, .35, c, e, *sorted((q * .250, q * (.272 + r.uniform(0, .005)))), "@drewno_jasne"); hx(*sorted((q * .330, q * (.352 + r.uniform(0, .005)))), c, e, -.25, .25, "@drewno_jasne")
        for k in (0, 1):
            hx(-.35, .35, (-.005, .495)[k], (.018, .520)[k], -.268 + i * .135, -.268 + (i + 1) * .135 - .010, "@drewno_jasne")
    for p in (-1, 1):
        for q in (-1, 1):
            hx(*sorted((p * .27, p * .362)), .0, .51, *sorted((q * .270, q * .294)), "@drewno_ciemne")
            for v in (.08, .20, .32, .44):
                g.ball(x + p * .316, y - .78 + v, z + q * .295, .010, .010, .006, "stal", 8, 5)
    for a in (-.17, .17):
        F.sweep(g, [V(x, y, z), V(x + a, y - .235, z - .305), V(x + a, y - .795, z - .305), V(x + a, y - .795, z + .305), V(x + a, y - .235, z + .305), V(x, y, z)], .012, "@sznur", 6, .03)
    f = Facade(g, V(x, y - .78, z + .280), V(0, 0, 1), 1, 0, 1, "@papier"); g.decal_on(f, 0, .11, .30, .30, (14, 11, 10)[int(abs(x) * 3) % 3], .04, .006, "port2")


def big_fish(g, x, y, z):
    g.ball(x, y - .34, z, .13, .34, .09, "bl_blekit", 16, 10); g.poly([V(x, y - .05, z), V(x - .15, y + .10, z), V(x + .15, y + .10, z)], "@bl_blekit", V(0, 0, 1)); g.poly([V(x, y - .05, z), V(x - .15, y + .10, z), V(x + .15, y + .10, z)], "@bl_blekit", V(0, 0, -1))
    for e in (-1, 1):
        g.ball(x + .05, y - .54, z + e * .075, .026, .026, .014, "bl_biala", 10, 7); g.ball(x + .05, y - .545, z + e * .088, .011, .011, .008, "czarny", 8, 6)


def barrel_can(g, x, y, z):
    F.lathe(g, (x, y - .55, z), (0, 1, 0), [(0, 0), (.20, 0), (.21, .02), (.20, .04), (.20, .24), (.21, .26), (.20, .28), (.20, .50), (.21, .52), (.20, .54), (0, .54)], "@zolty", 20)


def big_gear(g, x, y, z):
    c = ("@bl_czerwona", "@zolty", "@tk_zielen")[int(abs(x) * 10) % 3]; o = V(x, y - .28, z - .04); F.lathe(g, o, (0, 0, 1), [(.07, 0), (.20, 0), (.20, .08), (.07, .08), (.07, 0)], c, 24)
    for i in range(10):
        t = math.tau * i / 10; p = o + V(.22 * math.cos(t), .22 * math.sin(t), .04); a, b = V(math.cos(t), math.sin(t), 0) * .05, V(-math.sin(t), math.cos(t), 0) * .03; g.hexa([[[p + a * i_ + b * j - V(0, 0, .035) * k for k in (-1, 1)] for j in (-1, 1)] for i_ in (-1, 1)], c, "b")


def kettle(g, x, y, z):
    F.lathe(g, (x, y - .42, z), (0, 1, 0), [(0, 0), (.15, 0), (.19, .06), (.17, .18), (.08, .26), (.03, .28), (0, .30)], ("@bl_czerwona", "@bl_mieta")[int(abs(x) * 7) % 2], 20); F.sweep(g, [V(x - .13, y - .20, z), V(x - .10, y - .02, z), V(x + .10, y - .02, z), V(x + .13, y - .20, z)], .014, "@czarny", 7, .06); F.sweep(g, [V(x + .16, y - .34, z), V(x + .26, y - .28, z), V(x + .30, y - .18, z)], .022, "@chrom", 8)


def more_magazyn(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    for q in "nsew":
        K.mural(d, d.w(0, q), [(flat(0), flat(1.10), "@tk_granat"), (flat(1.10), flat(1.24), "@bl_czerwona")])
    if d.plan is None:
        import copy
        from rek import rek
        with rek(d.g, "suwnica") as q:
            q.rooms = d.g.rooms; e_ = copy.copy(d); e_.g = q; K.overhead(e_, (-2.3, 1.5), (8.4, 1.5), 4.15, (crate_net, big_fish, barrel_can, big_fish), 2.1, .45)
    K.net(d, s, 6.3, 2.6, 1.3, 2.75); K.net(d, n, -3.2, 2.2, 1.0, 3.0); K.net(d, n, 6.9, 2.4, 1.1, 2.9)
    for W, xs in ((s, (.1, 4.2)), (n, (-3.0, 3.4, 5.3))):
        for x in xs:
            W.put(K.lifebuoy, .75, .75, 2.7, x, .2, .02, 1.2, must=False)
    K.bunting(d, (-4.6, 4.35, -2.4), (8.5, 4.35, -1.7), ("@bl_czerwona", "@zolty", "@bl_niebieska", "@bl_biala", "@bl_czarna"), .55, .34); K.bunting(d, (-2.5, 4.35, 4.0), (8.5, 4.35, 3.2), ("@bl_niebieska", "@bl_biala", "@bl_czerwona", "@zolty"), .55, .34)
    K.stencil(d, 0, 1.8, 1.0, 2.6, "port", 0, 0)
    d.g.lamps.append(("LampaPort", 1.5, 3.2, -.6, .9, 9.0, (.62, .82, 1.0)))


def more_fabryka(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    K.overhead(d, (-.7, .3), (8.4, .3), 4.45, (big_gear, kettle, big_gear, kettle, barrel_can), 1.0, .42, "@tk_zielen")
    K.stencil(d, 0, 4.4, 1.3, 1.9, "fabryka", 12, 0); K.stencil(d, 0, 7.0, 1.3, 1.5, "fabryka", 5, 0)
    for W in (n, s, e):                                          # mural: dymiące kominy
        K.mural(d, W, [(flat(1.14), zig(1.35, .55, 1.6), "@bl_czerwona"), (flat(1.14), lambda a: 2.5 if (a % 2.3) < .26 else 0, "@tk_bordo"), (lambda a: 2.52 + .05 * math.sin(a * 9) if .0 < (a % 2.3) < .85 else 9, lambda a: 2.62 + .22 * math.sin(((a % 2.3)) / .85 * math.pi) + .04 * math.sin(a * 13) if (a % 2.3) < .85 else 0, "@papier")], .06)
    K.mural(d, w, [(flat(3.4), wave(3.6, .0, 1), "@bl_czerwona"), (flat(3.68), flat(3.76), "@zolty")])
    K.mural(d, d.w(1, "e"), [(flat(1.20), flat(1.28), "@bl_czerwona")]); K.mural(d, d.w(2, "w"), [(flat(1.6), flat(1.72), "@tk_zielen")]); K.mural(d, d.w(2, "s"), [(flat(1.6), flat(1.72), "@tk_zielen")]); K.rug(d, 2, -6.8, .3, 1.2, 1.2, 12)


def more_chlodnia(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    for W in (n, s, e, w):
        K.mural(d, W, [(flat(1.14), zig(1.35, 1.0, 2.1), "@bl_blekit"), (zig(1.75, .60, 2.1), zig(1.35, 1.0, 2.1), "@bl_biala"), (flat(1.14), zig(1.25, .55, 1.3, .5), "@bl_niebieska"), (zig(1.52, .28, 1.3, .5), zig(1.25, .55, 1.3, .5), "@bl_biala")], .065)
    for i, x in enumerate((.95, 1.80, 2.65)):
        d.g.toy("tunczyk", x, 2.70, 3.45, (0, 180, 8)[i], (.5, 1.3, .4), "zab_tunczyk")
    d.g.toy("lodowy", 7.52, 1.25, -1.88, -90, (1.0, 1.5, .25)); d.g.toy("herbata", -.08, 1.15, 2.68, -90, (.5, .55, .4))
    for x in (2.2, 4.4, 6.6):                                    # lodowe girlandy w komorze
        K.icicle_row(d, (x, 3.30, -2.5), (x, 3.30, 4.1), x)


def more_zoo(d):
    n, s, e, w = (d.w(0, q) for q in "nsew")
    for W in (n, s, e, w):
        K.mural(d, W, [(flat(1.14), wave(1.75, .22, .7), "@bl_mieta"), (flat(1.14), wave(1.45, .16, .45, 1), "@tk_zielen")], .10)
    K.jungle_tree(d, 4.30, 3.93, .10, 3.70, (-1, -1), 12, 3); K.jungle_tree(d, -8.42, 3.93, .10, 3.70, (1, -1), 12, 5)
    for i, (a, b) in enumerate((((-8.5, 3.6, 4.0), (-2.4, 3.6, 4.0)), ((-2.4, 3.6, 4.0), (4.4, 3.6, 4.0)), ((-8.5, 3.6, -1.6), (-3, 3.55, 1.8)), ((-3, 3.55, 1.8), (4.4, 3.6, -1.6)))):
        K.vine(d, a, b, .38, .17, i)
    s.put(K.shelf, 1.3, .3, 2.45, -6.6, .22, must=False, things=(K.cat_fig("@pomarancz"), K.cat_fig("@bl_biala"), K.cat_fig("@bl_czarna"))); w.put(K.shelf, 1.3, .3, 2.3, -1.2, .22, must=False, things=(K.cat_fig("@bl_czarna"), K.cat_fig("@tk_szary")))
    K.rug(d, 0, 2.6, -1.0, 1.8, 1.8, 6); K.mural(d, d.w(1, "e"), [(flat(1.20), wave(1.45, .07, .3), "@bl_blekit")]); K.mural(d, d.w(1, "s"), [(flat(1.20), wave(1.45, .07, .3), "@bl_blekit")]); K.mural(d, d.w(1, "n"), [(flat(1.20), wave(1.45, .07, .3), "@bl_blekit")])


def more_pogrzebowy(d):
    for z in (-1.7, .9, 3.4):
        K.swag(d, (-8.5, 3.62, z), (-3.4, 3.62, z), "@tk_biel" if z != .9 else "@tk_fiolet", .42, .6); K.swag(d, (-3.4, 3.62, z), (1.85, 3.62, z), "@tk_biel" if z != .9 else "@tk_fiolet", .42, .6)
    g = d.g; r = random.Random(3)
    for q in ("n", "s"):                                         # wieńce między oknami
        W = d.w(0, q)
        for x in (-7.6, -4.0, .9):
            at = W.find(.62, .62, 1.9, x, .1, .02, 1.6, (0, .2, .4))
            if at:
                f = W.f(at[0], at[1]); W.fill(at[0] - .31, at[0] + .31, W.y0 + at[1], W.y0 + at[1] + .62, 0)
                for i in range(22):
                    t = math.tau * i / 22; p = f.P(.23 * math.cos(t), .31 + .23 * math.sin(t), .05); g.ball(*p, .055, .055, .040, ("tk_zielen", "bl_biala", "tk_zielen", "tk_lila")[i % 4], 9, 6)
                for e in (-1, 1):
                    g.poly([f.P(e * .02, .08, .07), f.P(e * .09, .08, .07), f.P(e * .13, -.16, .07), f.P(e * .05, -.16, .07)], "@tk_fiolet", f.n)
    K.rug(d, 0, -7.4, 3.0, 1.6, 1.4, 13); K.mural(d, d.w(2, "e"), [(flat(0), flat(1.0), "@tk_fiolet"), (flat(1.03), flat(1.08), "@zloto")]); K.mural(d, d.w(2, "s"), [(flat(0), flat(1.0), "@tk_fiolet"), (flat(1.03), flat(1.08), "@zloto")]); K.mural(d, d.w(2, "n"), [(flat(0), flat(1.0), "@tk_fiolet"), (flat(1.03), flat(1.08), "@zloto")])


def more_dwor(d):
    for r, sl in ((0, "@tk_bordo"), (2, "@tk_granat"), (3, "@tk_bordo"), (4, "@tk_fiolet"), (5, "@tk_oliwka")):
        pts, y0, y1 = d.g.rooms[r]; x0, x1 = min(p[0] for p in pts), max(p[0] for p in pts)
        K.swag(d, (x0 + .1, y1 - .06, 3.9), ((x0 + x1) / 2, y1 - .06, 3.9), sl, .30, .5); K.swag(d, ((x0 + x1) / 2, y1 - .06, 3.9), (x1 - .1, y1 - .06, 3.9), sl, .22, .5)
    K.panels(d, 4, "@zloto", .25, 1.0, .85); K.panels(d, 5, "@drewno_mahon", .25, 1.0, .85); K.papers(d, 2, 5.4, 1.4, 14, 1.8, 6); K.papers(d, 3, -5.6, 1.0, 10, 1.6, 8)


def more_willa(d):
    G = "@zloto"
    for r, q in ((0, "e"), (0, "n"), (1, "e"), (1, "w"), (2, "w")):
        W = d.w(r, q); K.mural(d, W, [(flat(0), wave(.75, .22, .75), "@tk_pudr"), (wave(.75, .22, .75), wave(.80, .22, .75), G), (wave(1.05, .18, .6, 1), wave(1.09, .18, .6, 1), G)])
    for r, q in ((3, "s"), (6, "e")):
        K.mural(d, d.w(r, q), [(wave(1.35, .05, .25), wave(1.42, .05, .25), G)])
    for r, q in ((7, "e"), (7, "w"), (5, "s")):
        K.mural(d, d.w(r, q), [(flat(0), wave(.9, .2, .8), "@tk_lila"), (wave(.9, .2, .8), wave(.95, .2, .8), G)])
    K.panels(d, 4, "@zloto", .25, .95, .8); K.splats(d, d.w(2, "s"), 3, ("@bl_roz", G, "@bl_mieta"), 5)
    for i, (x, z, y) in enumerate(((-7.8, 3.6, 2.35), (-7.65, 3.4, 2.1), (-7.5, 3.7, 2.5), (-3.05, 3.6, 2.3), (-2.9, 3.4, 2.1))):
        K.balloon(d, x, y, z, ("@bl_roz", G, "@bl_biala")[i % 3], .8)


def more_mikro(d):
    c = d.w(1, "n"); K.mural(d, c, [(flat(1.20), flat(1.26), "@bl_czarna"), (flat(1.32), wave(1.40, .04, .3), "@bl_mieta")]); K.bulbs(d, (-8.5, 3.38, .5), (-2.4, 3.38, .5), .12, .4); K.bulbs(d, (-2.4, 3.38, .5), (3.5, 3.38, .5), .12, .4)
    K.mural(d, d.w(0, "e"), [(flat(0), zig(.5, .9, 1.2), "@zolty")]); K.mural(d, d.w(2, "w"), [(flat(0), wave(.8, .15, .5), "@tk_musztarda"), (wave(.8, .15, .5), wave(.86, .15, .5), "@bl_biala")])


def more_stairs(d, ys, atlas):
    """Klatka schodowa: ktoś dba o kwiatki na parapetach, na parterze stoi wieszak na ogłoszenia. Na biegach schodów ściany są puste -
    tam i tak nosi się kanapę."""
    for i, c in enumerate(((4.17, -1), (-2.57, 1))):
        W = K.Wall(d, 0, "z", c[0], c[1], 1.50, 4.22, ys[0], ys[-1] + 2.7); K.sills(d, W, 3 + i)


MORE = {"silownia": more_silownia, "klub": more_klub, "galeria": more_galeria, "startup": more_startup, "magazyn": more_magazyn, "fabryka_postep": more_fabryka, "chlodnia": more_chlodnia, "sklep_zoologiczny": more_zoo,
        "dom_pogrzebowy": more_pogrzebowy, "stary_dwor": more_dwor, "willa": more_willa, "mikro": more_mikro, "winda": lambda d: more_stairs(d, [.15 + i * 3.0 for i in range(5)], "blok"), "czwarte": lambda d: more_stairs(d, [.15 + i * 3.075 for i in range(5)], "klatka")}


HOUSES = {f.__name__: f for f in (silownia, klub, galeria, startup, magazyn, chlodnia, zlomowisko, sklep_zoologiczny, dom_pogrzebowy, stary_dwor, babcia, tesciowa, rozwod, willa, mikro, czwarte, winda)}
HOUSES["fabryka_postep"] = fabryka


def inside(pts, x, z):
    """Czy punkt leży w narysie pokoju (także w kształcie L)."""
    c = False
    for (x0, z0), (x1, z1) in zip(pts, pts[1:] + pts[:1]):
        if (z0 > z) != (z1 > z) and x < x0 + (z - z0) * (x1 - x0) / (z1 - z0):
            c = not c
    return c


def switches(g):
    """Każdy włącznik na ścianie naprawdę gasi lampy swojego pokoju."""
    for ax, c, side, a, y in g.switches:
        x, z = (c + side * .1, a) if ax == "x" else (a, c + side * .1); hit = []
        for pts, y0, y1 in g.rooms:
            if inside(pts, x, z) and y0 - .1 < y + 1 < y1:
                hit = [q[0] for q in g.lamps if inside(pts, q[1], q[3]) and y0 < q[2] < y1 + .1]
                break
        if hit:
            yaw = (90 if side > 0 else -90) if ax == "x" else (0 if side > 0 else 180); p = (c + side * .03, a) if ax == "x" else (a, c + side * .03)
            g.toy("swiatlo", p[0], y + 1.10, p[1], yaw, (.22, .24, .10), None, hit)


def apply(g):
    fn = HOUSES.get(g.name)
    switches(g)
    if fn is None:
        return
    if not hasattr(g, "ball"):
        from missions_city import sculptor
        sculptor(g)
    K.nudge(g)
    d = K.Dress(g, {"magazyn": {0: .055}}.get(g.name))
    more = MORE.get(g.name, lambda _: None)
    keep = g.mat, g.tri, g.toys, g.lamps, g.boxes, g.faces      # przymiarka na sucho: gdzie zmieszczą się zabawki
    g.mat, g.tri, g.toys, g.lamps, g.boxes, g.faces = {}, {k: [] for k in g.tri}, [], [], list(g.boxes), []
    d.plan = []; fn(d); more(d); d.reserved, d.plan = d.plan, None
    g.mat, g.tri, g.toys, g.lamps, g.boxes, g.faces = keep
    d._w, d.placed, d.skipped, d.turn = {}, 0, 0, 0
    fn(d); more(d)
    print(f"  wystrój {g.name}: {d.placed} elementów, {len(g.toys)} zabawek, pominięte {d.skipped}")


if __name__ == "__main__":
    from walkin import Walk
    models(Walk, "assets/models/zlecenia"); sys.exit()
