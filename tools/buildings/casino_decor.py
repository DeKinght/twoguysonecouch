"""Wystrój kasyna: co gdzie stoi (rzeczy nieruchome). Wołane z casino.py; modele rek_kas_* robi tools/furniture/kasyno_meble.py.

Rzeczy ruchome, światełka, goście i dźwięki: scripts/casino/casino_decor.gd (te same współrzędne).
Obrót w stopniach: 0 = przodem do tyłu budynku (+Z), 180 = przodem do ulicy, 90 = przodem w +X, -90 = w -X. Strona: patrzący od wejścia ma +X po lewej.
"""
import math
import os
import sys

import fittings as F
import missions_city as MC
from geo import V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures"))
import kasyno_wystroj as ART

R = "res://assets/models/meble/"


def apply(g, m, C):
    """C = moduł casino.py (wymiary)."""
    n_ = {}

    def put(model, x, y, z, yaw=0.0, k=1.0, box=None):
        """Model bez poprawki wysokości (wiszące i ścienne mają zero tam, gdzie się je mocuje). box = (szer., głęb., wys.) prostej kolizji."""
        n_[model] = n_.get(model, 0) + 1; name = "".join(p.capitalize() for p in model.split("_")) + str(n_[model])
        path = R + ("rek_kas_" + model if os.path.exists(f"assets/models/meble/rek_kas_{model}.glb") else model) + ".glb"; g.props.append((name, path, x, y, z, yaw, k, False))
        if model.startswith(("zyrandol", "kinkiet", "wentylator", "lampa_", "lampion", "neon", "portret", "obraz", "tablica_j", "tabliczka", "wycieraczka", "szyld", "gablota", "tablica_k", "klatka", "regal_bar", "drzewko", "markiza", "automat", "monety")):
            g.plain.add(name)            # wiszące i ścienne nie rzucają cienia: lampa jest w ich środku
        if box:
            w, d, h = box; w, d = (d, w) if round(yaw / 90) % 2 else (w, d); g.solid(x - w / 2, x + w / 2, z - d / 2, z + d / 2, y + h, y, "Mebel")

    def paper(ax, c, side, a, y, w, h, name, tilt=0.0, d=.006, slot="@kasyno_wystroj"):
        """Kartka z arkusza na ścianie, (a, y) = środek dołu."""
        e = V(side, 0, 0) if ax == "x" else V(0, 0, side); u = V(0, 0, -side) if ax == "x" else V(side, 0, 0); o = (V(c, y, a) if ax == "x" else V(a, y, c)) + e * d; s, k = math.sin(tilt), math.cos(tilt)
        q = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]; g.poly([o + u * (p * k - r * s) + V(0, h / 2 + p * s + r * k, 0) for p, r in q], slot, e, uv2=ART.uv(name))
    X0, X1, Z0, Z1, ZB, Y0, C0, Y1, C1, YB, CB, OZ0, SX = C.X0, C.X1, C.Z0, C.Z1, C.ZB, C.Y0, C.C0, C.Y1, C.C1, C.YB, C.CB, C.OZ0, C.SX
    pil = Z1 - .07

    # --- elewacja ---
    put("markiza", 0, 3.12, OZ0, 180); put("szyld_nazwa", 0, 7.76, OZ0 - .30, 180); put("neon_dach", 0, 8.86, OZ0 + .30, 180); put("szyld_pion", -8.22, 5.75, OZ0 - .02, 90)
    for x in (-1.3, 0, 1.3):
        g.beam((x, C.ROOF, OZ0 + .40), (x, 8.9, OZ0 + .40), .05, "metal_dark"); g.beam((x, C.ROOF, OZ0 + 1.05), (x, 8.9, OZ0 + 1.05), .04, "metal_dark")
    put("gablota_kolo", 3.95, .86, OZ0, 180); put("gablota_winda", -3.95, .86, OZ0, 180)
    for s in (-1, 1):
        put("drzewko", s * 2.36, 0, OZ0 - .36, 0, .95, (.42, .42, 1.5))

    # --- parter ---
    put("wycieraczka", 0, Y0 + .003, Z0 + .40, 180)
    put("klatka", 4.35, Y0, Z0); g.solid(3.12, 5.58, Z0, Z0 + .75, Y0 + 2.8, Y0, "Kasa"); g.solid(3.40, 5.30, Z0 + .75, Z0 + 1.05, Y0 + 2.8, Y0, "Kasa"); g.solid(3.85, 4.85, Z0 + 1.05, Z0 + 1.26, Y0 + 2.8, Y0, "Kasa")
    put("podest", -3.65, Y0, .50)
    for a in range(0, 90, 15):                                   # podest: kilka obróconych skrzynek wystarczy
        t = math.radians(a + 7.5); g.solid(-3.65 - 1.44 * math.cos(t), -3.65 + 1.44 * math.cos(t), .50 - 1.44 * math.sin(t), .50 + 1.44 * math.sin(t), Y0 + .15, Y0, "Podest")
    for a in (22, 45, 68):
        t = math.radians(a); g.solid(-3.65 - 1.2 * math.cos(t), -3.65 + 1.2 * math.cos(t), .50 - 1.2 * math.sin(t), .50 + 1.2 * math.sin(t), Y0 + 1.1, Y0, "Podest")
    for s in (-1,):                                              # sznur od drzwi tylko po prawej: z lewej wnosi się meble na wagę (casino_scale.gd)
        put("sznur", s * 1.42, Y0, Z0 + .55, -90); put("slupek", s * 1.42, Y0, Z0 + 1.85); g.solid(s * 1.42 - .05, s * 1.42 + .05, Z0 + .50, Z0 + 1.92, Y0 + .92, Y0, "Sznur")
    put("tablica_wieczoru", -2.02, Y0, Z0 + 2.02, 155, 1.0, (.6, .5, 1.6)); put("tablica_jackpot", 4.15, Y0 + 2.12, Z1, 180)
    put("neon_karty", -1.62, Y0 + 2.42, Z1, 180, .82); put("neon_siodemki", 1.62, Y0 + 2.42, Z1, 180, .80); put("neon_kanapa", X0, Y0 + 2.35, -1.30, 90, .95); put("neon_strzalka", 6.62, Y0 + 2.25, Z1, 180, 1.0)
    for x, n in ((-4.96, "portret_kaczka"), (-2.86, "portret_krol")):
        put(n, x, Y0 + 1.92, Z1, 180, .80)
    for z, y, n in ((-1.70, 2.45, "portret_zalozyciel"), (-.35, 3.40, "portret_ochrona")):
        put(n, X1, y, z, -90, .95)
    for x in (-5.45, -2.32, 2.32, 5.85):
        put("kinkiet", x, Y0 + 2.02, pil, 180)
    put("kinkiet", 1.30, Y0 + 2.62, Z0, 0, .85); put("kinkiet", -1.72, Y0 + 2.0, Z0, 0); put("kinkiet", X0, Y0 + 2.0, -.15, 90); put("kinkiet", X1, Y0 + 2.0, -3.05, -90)
    put("palma", -1.66, Y0, 3.72, 40, .92, (.4, .4, .6)); put("palma", 5.90, Y0, Z0 + .30, 0, .82, (.34, .34, .6)); put("palma", X0 + .42, Y0, Z0 + .42, 75, 1.0, (.4, .4, .6))
    put("monety", -2.84, Y0, 3.86, 170, 1.0, (.5, .4, .6)); put("monety", -1.90, Y0, Z0 + .36, 30, .8, (.4, .4, .5)); put("popiersie", X0 + .36, Y0, .22, 90, 1.0, (.4, .4, 1.6)); put("fliper", X0 + .72, Y0, -1.30, 90, 1.0, (.62, 1.3, 1.2))
    put("gablota_ruletka", -2.98, Y0 + .62, Z0, 0, .88)
    paper("z", Z0, 1, -2.14, Y0 + 1.28, .40, .60, "zasady", .02); paper("z", Z0, 1, -1.58, Y0 + 1.32, .24, .32, "list", -.06); paper("z", Z0, 1, 6.05, Y0 + 1.75, .50, .25, "bez_zwrotow")
    put("tabliczka_gora", 6.55, C0 - .15, -2.55, 90); put("tabliczka_dol", 6.55, C0 - .15, 3.45, 90)
    put("zyrandol_hol", 0, C1, -2.25)
    for x in (-3.89, 0, 4.08):
        put("zyrandol", x, C0, .48, 15)
    for x, z in ((4.08, 2.9), (-3.89, 2.9), (-7.05, -2.1)):
        put("wentylator", x, C0, z)

    # --- salon kart ---
    put("regal_bar", 4.72, Y1, Z0, 0, 1.0); g.solid(3.05, 6.40, Z0, Z0 + .45, Y1 + 2.3, Y1, "Regal"); put("bar", 4.72, Y1, Z0 + 1.48, 0); g.solid(2.82, 6.62, Z0 + 1.16, Z0 + 1.80, Y1 + 1.10, Y1, "Bar")
    for x in (3.35, 4.15, 5.05, 6.05):
        put("hoker", x, Y1, Z0 + 2.12, 20 * x, 1.0, (.34, .34, .75))
    put("obraz_kanapa", 0, Y1 + 1.92, Z1, 180, .90)
    for x in (-7.20, -4.60, 7.20):
        put("zaslona", x, Y1 + 1.24, Z0, 0)
    for x in (-6.30, -2.10, 2.10, 5.60):
        put("zaslona", x, Y1 + 1.24, Z1, 180, .95)
    put("zaslona_hol", 0, Y1 + .55, Z0, 0)
    for x in (-4.17, 0, 3.85):
        put("zyrandol", x, C1, .35, 15, 1.12)
    for x in (-.6, 3.6):
        put("lampa_stol", x, C1 - .02, 2.55, 0, .72)
    put("fortepian", -7.35, Y1, 3.12, 128, 1.0, (1.35, 1.35, 1.0))
    for x, z, a in ((-3.55, .75, 20), (.55, .30, -15), (5.95, .55, 40)):
        put("stolik", x, Y1, z, a, 1.0, (.5, .5, .74))
        for e in (0, 1):
            t = math.radians(a + 180 * e + 70); put("krzeslo", x + .72 * math.sin(t), Y1, z + .72 * math.cos(t), math.degrees(t) + 180, 1.0, (.36, .36, .5))
    put("palma", -2.72, Y1, Z0 + .42, 10, .95, (.4, .4, .6)); put("palma", 6.72, Y1, -.62, 60, .85, (.36, .36, .6)); put("palma", X0 + .42, Y1, -2.55, 100, 1.0, (.4, .4, .6))
    put("wieszak", X1 - .36, Y1, Z1 - .36, 200, 1.0, (.36, .36, 1.7)); put("popiersie", -5.55, Y1, Z1 - .34, 180, 1.0, (.4, .4, 1.6))
    for x in (-4.20, 3.85):
        put("kinkiet", x, Y1 + 2.05, pil, 180)
    put("kinkiet", -5.90, Y1 + 2.05, Z0, 0); put("kinkiet", X0, Y1 + 2.05, -2.05, 90); put("kinkiet", X0, Y1 + 2.05, 2.35, 90)
    for z, n in ((-1.35, "portret_legenda"), (.10, "portret_krol")):
        put(n, X1, Y1 + 1.95, z, -90, 1.0)
    put("kinkiet", X1, Y1 + 2.0, 1.45, -90)

    # --- piwnica ---
    paper("z", ZB, 1, 5.55, YB + .62, 3.30, 1.65, "graffiti", 0, .042)
    put("neon_kosci", .72, YB + 2.35, Z1, 180, .95); put("neon_podkowa", 4.02, YB + 2.25, Z1, 180, 1.0); put("neon_plomien", .92, YB + 2.22, ZB, 0, 1.0)
    put("tablica_kredowa", -.92, YB + 1.62, ZB + .04, 0); put("szafa_grajaca", .16, YB, ZB + .36, 0, 1.0, (.8, .6, 1.4)); paper("z", ZB, 1, -3.55, YB + 1.75, .30, .45, "szczesciarz", .05, .045)
    put("piec", 7.98, YB, 3.62, 200, 1.0, (.7, .7, 2.0)); put("skrzynki", 7.95, YB, ZB + .30, 185, 1.0, (.9, .4, .5)); put("skrzynki", -3.30, YB, ZB + .34, 10, .95, (.9, .4, .5)); put("materac", 3.95, YB, ZB + .55, 15, .95, (.9, .7, .5))
    put("klatka_fantow", -3.32, YB, Z1 - .60, 180, .96); g.solid(-4.47, -2.17, Z1 - 1.18, Z1, YB + 2.0, YB, "Klatka")
    put("automat", 6.66, YB, Z1 - .42, 180, 1.0, (.85, .75, 1.9)); put("beczka_piwa", 6.75, YB, -3.88, 30, 1.0, (.42, .42, .8))
    for x, z, a, slot in ((.55, -.55, 12, "@dywan_kasyno"), (4.35, .15, -9, "@dywan_salon")):       # wytarte dywany z góry
        t = math.radians(a); u, v = V(math.cos(t), 0, math.sin(t)) * 1.25, V(-math.sin(t), 0, math.cos(t)) * .95; o = V(x, YB + .012, z)
        g.poly([o - u - v, o + u - v, o + u + v, o - u + v], slot, V(0, 1, 0)); rim = [o - u - v, o + u - v, o + u + v, o - u + v, o - u - v]
        for a_, b_ in zip(rim, rim[1:]):
            F.sweep(g, [a_, b_], .012, "@sznur", 8)
        for s in (-1, 1):                                        # frędzle na krótszych bokach
            for i in range(24):
                q = o + u * s + v * (-.96 + i * .0835); F.sweep(g, [q, q + u * s * .055 + V(0, -.006, 0)], .006, "@sznur", 5)
    for x, z, a in ((.55, -.55, 0), (4.35, .15, 50)):
        put("beczka", x, YB, z, a, 1.0, (.56, .56, .85))
        for e in (0, 1, 2):
            t = math.radians(a + 120 * e + 35); put("krzeslo_skladane", x + .74 * math.sin(t), YB, z + .74 * math.cos(t), math.degrees(t) + 180, 1.0, (.36, .36, .5))
    for x, z, k in ((-1.35, .25, 1.0), (-.55, .95, .8), (3.05, .75, .9), (5.75, -.65, 1.0), (6.35, .35, .8)):
        put("lampion", x, CB - (.12 if k == 1 else .02), z, 0, k)
    put("lampa_blacha", 2.40, CB, -2.45); put("lampa_blacha", 5.40, CB, 2.15); put("lampa_blacha", -2.20, CB, -2.75)
    pipes(g, C)
    for x, z, w, d, s in ((-1.6, .9, 1.5, .95, 3), (6.0, -1.9, 1.3, .8, 5), (2.2, 1.6, .9, .6, 8), (-3.6, -1.6, 1.0, .7, 11)):
        MC.puddle(g, x, z, w, d, YB, s, "@kaluza", False)

    # światło dają żyrandole i lampy, które widać
    warm, gold, bulb = (1, .87, .70), (1, .84, .62), (1, .83, .62)
    L = lambda n, x, y, z, e, r, c=warm: g.lamps.append((n, x, y, z, e, r, c))
    L("LampaHol", 0, C1 - 1.75, -2.25, 2.7, 9.0)
    for i, x in enumerate((-3.89, 0, 4.08)):
        L(f"LampaParter{i + 1}", x, C0 - .62, .48, 2.2, 6.5 if x else 5.2)
    L("LampaParter4", -7.05, C0 - .75, -2.1, 1.6, 5.5); L("LampaParter5", 4.35, Y0 + 2.2, Z0 + .75, 1.1, 3.4, gold); L("LampaParter6", 6.6, C0 - .7, 3.0, 1.1, 4.5)
    for i, x in enumerate((-4.17, 0, 3.85)):
        L(f"LampaSalon{i + 1}", x, C1 - .72, .35, 2.1, 6.5 if x else 5.2)
    L("LampaSalon4", -7.3, C1 - .8, 1.6, 1.3, 5.5); L("LampaBar", 4.72, Y1 + 2.45, Z0 + 1.0, 1.3, 4.0, gold); L("LampaSchody", 7.9, C1 - .6, .4, 1.6, 6.5)
    for i, (x, z) in enumerate(((2.40, -2.45), (5.40, 2.15), (-2.20, -2.75))):
        L(f"LampaPiwnica{i + 1}", x, CB - .72, z, 1.7, 5.5, bulb)
    L("LampaPiwnica4", -.95, CB - .60, .55, 1.6, 5.5, (1, .74, .56)); L("LampaPiwnica5", 6.0, CB - .60, -.35, 1.6, 5.5, (1, .76, .58)); L("LampaPiwnica6", -6.6, CB - .5, .6, 2.0, 6.5, bulb); L("LampaPiwnica7", 7.95, CB - .5, -3.2, 1.2, 4.5, bulb)
    return [], None


def pipes(g, C):
    """Rury i kanał wentylacyjny pod stropem piwnicy."""
    X0, X1, Z1, ZB, YB, CB = C.X0, C.X1, C.Z1, C.ZB, C.YB, C.CB; rust, zinc = "@kas_rura", "@kas_cynk"

    def run(q, r, slot, every=1.9):
        F.sweep(g, [V(*p) for p in q], r, slot, 16, r * 2.2)
        for a, b in zip(q, q[1:]):
            a, b = V(*a), V(*b); L = float(abs(b - a).max()); d = (b - a) / L; n = int(L / every)
            for i in range(n + 1):
                t = L * (i + .5) / (n + 1); F.lathe(g, a + d * (t - .035), d, [(r, 0), (r * 1.32, .004), (r * 1.32, .030), (r * 1.12, .034), (r * 1.12, .038), (r * 1.32, .042), (r * 1.32, .068), (r, .072)], slot, 18)
    y = CB - .26
    run([(X0 + .02, y, ZB + .24), (X1 - .30, y, ZB + .24), (X1 - .30, YB, ZB + .24)], .085, rust); run([(X0 + .02, y + .10, ZB + .50), (6.6, y + .10, ZB + .50), (6.6, y + .10, -1.4), (6.6, CB, -1.4)], .045, zinc, 2.4)
    run([(-4.45, y + .06, Z1 - .02), (-4.45, y + .06, ZB + .60)], .060, rust, 1.6)
    q = V(X1 - .30, YB + 1.15, ZB + .24); F.lathe(g, q, (0, 0, 1), [(.020, 0), (.020, .16), (0, .16)], zinc, 12)       # zawór
    for i in range(24):
        a, b = (math.tau * k / 24 for k in (i, i + 1)); F.sweep(g, [q + V(.095 * math.cos(a), .095 * math.sin(a), .15), q + V(.095 * math.cos(b), .095 * math.sin(b), .15)], .014, "@bl_czerwona", 8)
    for a in (0, math.pi / 2):
        F.sweep(g, [q + V(.09 * math.cos(a), .09 * math.sin(a), .15), q - V(.09 * math.cos(a), .09 * math.sin(a), -.15)], .010, "@bl_czerwona", 8)
    z0, z1, y1, y0 = -1.02, -.52, CB - .13, CB - .43             # kanał z kołnierzami i kratkami
    x0, x1 = -4.25, 6.35; g.soft_hexa([[[V(a, b, c) for c in (z0, z1)] for b in (y0, y1)] for a in (x0, x1)], zinc, b=.02)
    for i in range(7):
        x = x0 + (x1 - x0) * i / 6; g.soft_hexa([[[V(a, b, c) for c in (z0 - .035, z1 + .035)] for b in (y0 - .035, y1 + .02)] for a in (x - .03, x + .03)], zinc, b=.012)
    for x in (-2.6, .9, 4.4):
        for i in range(7):
            g.box(x - .26, x + .26, y0 + .05 + i * .030, y0 + .062 + i * .030, z1, z1 + .008, "@czarny")
        g.box(x - .30, x + .30, y0 + .02, y0 + .04, z1, z1 + .016, zinc); g.box(x - .30, x + .30, y0 + .255, y0 + .275, z1, z1 + .016, zinc)
