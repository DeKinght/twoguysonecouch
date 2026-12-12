"""Krok 1 przebudowy Siedziby: dach dwuspadowy hali ze świetlikiem (siedziba_v6 -> siedziba_v7).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v6.blend \
      -P tools/blender/hq_v7_roof.py -- assets/models/hq/source/siedziba_v7.blend

Współrzędne Blendera (metry, Z w górę): hala x -4,9..4,9 (brama na x = 4,9), y 0..10,2,
ściany do 9 m. Kalenica biegnie wzdłuż X (od bramy do tyłu), spadki w stronę y = 0 i y = 10,2.
Skrypt:
  1. usuwa płaski dach hali z attyką, świetliki, wyłaz, wywiewki i agregat z dachu,
  2. buduje dwie połacie z blachy (spadek ROOF_PITCH, okap OVERHANG) z otworem na świetlik,
  3. stawia świetlik (podłużna nadbudowa z oknami po obu stronach i własnym daszkiem),
  4. podnosi górne krawędzie ścian hali (szczyty z przodu i z tyłu) i ścianek antresoli
     pod nowy dach, dosuwa lampy pod skosy, dodaje rynny i wieszaki kanału wentylacyjnego,
  5. ustawia UV w skali świata (blacha dachu: żeberka w dół spadku).
Wnętrze hali tylko rośnie (sufit z 9 m do ~10,4 m w kalenicy, nad świetlikiem ~11,4 m).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = sys.argv[sys.argv.index("--") + 1]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "assets", "textures", "hq_ext")

X0, X1 = -4.9, 4.9            # hala (zewnętrzne lica ścian)
Y0, Y1 = 0.0, 10.2
YM = (Y0 + Y1) * 0.5           # kalenica
EAVE = 9.0                     # góra ścian bocznych
ROOF_PITCH = math.radians(15.0)
SLOPE = math.tan(ROOF_PITCH)
ROOF_T = 0.2                   # grubość połaci
OVERHANG = 0.35                # okap (boki) i wysunięcie (przód, tył)
# Świetlik: otwór w połaciach i nadbudowa.
MON_Y0, MON_Y1 = 3.9, 6.3
MON_X0, MON_X1 = -3.9, 3.9
MON_WALL_TOP = 11.25
MON_PITCH_RISE = (MON_Y1 - MON_Y0) * 0.5 * SLOPE
ROOF_UV = 6.0                  # tekstura blachy dachu co 6 m (arkusze po 3 m)

DELETE = ["Dach_hala", "Attyka_hala", "Obrobka_attyki_hala", "Swietlik_1_rama", "Swietlik_1_szyba",
          "Swietlik_2_rama", "Swietlik_2_szyba", "Wylaz_dachowy", "Wylaz_dachowy_klapa", "Wywiewki_hala",
          "Klimatyzator_hala", "Klimatyzator_hala_stopki", "Klimatyzator_hala_wentylator"]
RAISE = ["Hala_sciana_wschodnia", "Hala_sciana_zachodnia", "Hala_sciana_polnocna", "Hala_sciana_poludniowa",
         "Antresola_sciana_od_hali", "Antresola_sciana_dzialowa"]


def underside(y: float) -> float:
    """Spód połaci nad punktem y (wewnątrz hali)."""
    return EAVE + (min(y - Y0, Y1 - y)) * SLOPE


def coll(name: str):
    c = bpy.data.collections.get(name)
    if c is None:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def material(name: str, image: str = "", color=(0.5, 0.5, 0.5, 1.0)):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.85
    if image:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(os.path.join(TEX, image), check_existing=True)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = color
    return m


def world_uv(obj, scale: float, roof_downslope: bool = False):
    """UV w skali świata: rzut z dominującej osi normalnej (żeberka blachy pionowo)."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    mw = obj.matrix_world
    for f in bm.faces:
        n = (mw.to_3x3() @ f.normal).normalized()
        for loop in f.loops:
            p = mw @ loop.vert.co
            if abs(n.z) > max(abs(n.x), abs(n.y)):
                loop[uv].uv = (p.x / scale, p.y / scale) if roof_downslope else (p.x / scale, p.y / scale)
            elif abs(n.x) >= abs(n.y):
                loop[uv].uv = (p.y / scale, p.z / scale)
            else:
                loop[uv].uv = (p.x / scale, p.z / scale)
    bm.to_mesh(me)
    bm.free()


def mesh_obj(name: str, verts, faces, mat, collection):
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(v) for v in verts], [], faces)
    me.update()
    obj = bpy.data.objects.new(name, me)
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    return obj


def slab(name: str, x0, x1, y_lo, y_hi, z_lo, z_hi, mat, collection):
    """Pochyła płyta: dolna krawędź (y_lo, z_lo), górna (y_hi, z_hi), grubość ROOF_T w pionie."""
    t = ROOF_T / math.cos(ROOF_PITCH)
    v = [(x0, y_lo, z_lo), (x1, y_lo, z_lo), (x1, y_hi, z_hi), (x0, y_hi, z_hi),
         (x0, y_lo, z_lo + t), (x1, y_lo, z_lo + t), (x1, y_hi, z_hi + t), (x0, y_hi, z_hi + t)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return mesh_obj(name, v, f, mat, collection)


def box(name, mn, mx, mat, collection):
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return mesh_obj(name, v, f, mat, collection)


def raise_top(obj):
    """Górna krawędź ściany pod spód nowego dachu (z przecięciem w kalenicy)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    mw = obj.matrix_world
    inv = mw.inverted()
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    co = inv @ Vector((0, YM, 0))
    no = (inv.to_3x3().transposed() @ Vector((0, 1, 0))).normalized()
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no)
    for v in bm.verts:
        w = mw @ v.co
        if w.z > EAVE - 0.02:
            y = min(max(w.y, Y0), Y1)
            w.z = underside(y) + 0.03
            v.co = inv @ w
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def main():
    # Modyfikatory (fazki) nakładamy na ściany, które przesuwamy - inaczej fazka po zmianie kształtu.
    for name in DELETE:
        o = bpy.data.objects.get(name)
        if o is not None:
            for c in list(o.children):
                bpy.data.objects.remove(c, do_unlink=True)
            bpy.data.objects.remove(o, do_unlink=True)
    for name in RAISE:
        o = bpy.data.objects[name]
        for mod in list(o.modifiers):
            o.modifiers.remove(mod)
        raise_top(o)
        for poly in o.data.polygons:  # płaskie cieniowanie - po przycięciu gładkie dawało plamy
            poly.use_smooth = False

    roofs = coll("Dachy")
    roof_mat = material("Dach_blacha", "roof_corrugated.jpg")
    wall_mat = bpy.data.materials["Sciana_hala"]
    frame = bpy.data.materials["Rama_ciemna"]
    glass = bpy.data.materials["Szyba"]
    metal = bpy.data.materials["Metal_ciemny"]

    xa, xb = X0 - OVERHANG, X1 + OVERHANG
    ya = Y0 - OVERHANG
    za = EAVE - OVERHANG * SLOPE
    zr = underside(YM)
    zm0 = underside(MON_Y0)
    parts = []
    # Lewa połać (y rośnie do kalenicy): pas do otworu + dwa krótkie pasy przy końcach świetlika.
    parts.append(slab("Dach_hala_L", xa, xb, ya, MON_Y0, za, zm0, roof_mat, roofs))
    parts.append(slab("Dach_hala_L_przod", MON_X1, xb, MON_Y0, YM, zm0, zr, roof_mat, roofs))
    parts.append(slab("Dach_hala_L_tyl", xa, MON_X0, MON_Y0, YM, zm0, zr, roof_mat, roofs))
    # Prawa połać (lustrzanie).
    yb = Y1 + OVERHANG
    parts.append(slab("Dach_hala_P", xa, xb, yb, MON_Y1, za, zm0, roof_mat, roofs))
    parts.append(slab("Dach_hala_P_przod", MON_X1, xb, MON_Y1, YM, zm0, zr, roof_mat, roofs))
    parts.append(slab("Dach_hala_P_tyl", xa, MON_X0, MON_Y1, YM, zm0, zr, roof_mat, roofs))
    for p in parts:
        # Płyty z prawej strony mają odwrócone ściany (y maleje) - przeliczamy normalne na zewnątrz.
        bm = bmesh.new()
        bm.from_mesh(p.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(p.data)
        bm.free()
        world_uv(p, ROOF_UV, roof_downslope=True)

    # Świetlik: ściany od połaci do MON_WALL_TOP, okna w ścianach bocznych, daszek dwuspadowy.
    wt = 0.15
    zb = zm0 - 0.05
    mon = []
    mon.append(box("Swietlik_sciana_L_dol", (MON_X0, MON_Y0, zb), (MON_X1, MON_Y0 + wt, zb + 0.45), wall_mat, roofs))
    mon.append(box("Swietlik_sciana_P_dol", (MON_X0, MON_Y1 - wt, zb), (MON_X1, MON_Y1, zb + 0.45), wall_mat, roofs))
    zw0, zw1 = zb + 0.45, MON_WALL_TOP - 0.15
    mon.append(box("Swietlik_sciana_L_gora", (MON_X0, MON_Y0, zw1), (MON_X1, MON_Y0 + wt, MON_WALL_TOP), wall_mat, roofs))
    mon.append(box("Swietlik_sciana_P_gora", (MON_X0, MON_Y1 - wt, zw1), (MON_X1, MON_Y1, MON_WALL_TOP), wall_mat, roofs))
    for x in (MON_X0, MON_X1 - wt):  # ściany szczytowe świetlika (pełne, z trójkątem)
        rise = MON_PITCH_RISE
        v = [(x, MON_Y0, zb), (x, MON_Y1, zb), (x, MON_Y1, MON_WALL_TOP), (x, YM, MON_WALL_TOP + rise),
             (x, MON_Y0, MON_WALL_TOP)]
        v2 = [(px + wt, py, pz) for (px, py, pz) in v]
        faces = [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 5, 6, 1), (1, 6, 7, 2), (2, 7, 8, 3), (3, 8, 9, 4), (4, 9, 5, 0)]
        mon.append(mesh_obj("Swietlik_szczyt_%s" % ("tyl" if x < 0 else "przod"), v + v2, faces, wall_mat, roofs))
    # Okna: szyba + słupki co ~1,3 m.
    n_posts = 7
    for side, y in (("L", MON_Y0 + wt * 0.5), ("P", MON_Y1 - wt * 0.5)):
        mon.append(box("Swietlik_szyba_" + side, (MON_X0 + wt, y - 0.01, zw0), (MON_X1 - wt, y + 0.01, zw1), glass, roofs))
        for i in range(n_posts):
            px = MON_X0 + wt + (MON_X1 - MON_X0 - 2 * wt) * i / (n_posts - 1)
            mon.append(box("Swietlik_slupek_%s%d" % (side, i), (px - 0.05, y - 0.06, zw0), (px + 0.05, y + 0.06, zw1), frame, roofs))
    # Daszek świetlika.
    mo = 0.25
    mz = MON_WALL_TOP - mo * SLOPE
    mon.append(slab("Swietlik_dach_L", MON_X0 - mo, MON_X1 + mo, MON_Y0 - mo, YM, mz, MON_WALL_TOP + MON_PITCH_RISE, roof_mat, roofs))
    mon.append(slab("Swietlik_dach_P", MON_X0 - mo, MON_X1 + mo, MON_Y1 + mo, YM, mz, MON_WALL_TOP + MON_PITCH_RISE, roof_mat, roofs))
    for o in mon:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
        if o.data.materials[0] == roof_mat:
            world_uv(o, ROOF_UV, roof_downslope=True)

    # Rynny wzdłuż okapów.
    for y0, y1 in ((ya - 0.15, ya + 0.05), (yb - 0.05, yb + 0.15)):
        box("Rynna_%s" % ("L" if y0 < 0 else "P"), (xa, y0, za - 0.2), (xb, y1, za + 0.02), metal, roofs)

    # Lampy pod skosami.
    for name in ("Lampa_hala_1", "Lampa_hala_2"):
        o = bpy.data.objects[name]
        for mod in list(o.modifiers):
            o.modifiers.remove(mod)
        mw = o.matrix_world
        inv = mw.inverted()
        for v in o.data.vertices:
            w = mw @ v.co
            if w.z > EAVE - 0.05:
                w.z = underside(w.y)
                v.co = inv @ w
        o.data.update()
    for name in ("Lampa_antresola_1", "Lampa_antresola_2"):
        o = bpy.data.objects[name]
        c = sum((o.matrix_world @ Vector(b) for b in o.bound_box), Vector()) / 8.0
        tilt = ROOF_PITCH if c.y < YM else -ROOF_PITCH
        target = Vector((c.x, c.y, underside(c.y) - 0.04))
        o.matrix_world = Matrix.Translation(target) @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Translation(-c) @ o.matrix_world

    # Wieszaki kanału wentylacyjnego (wisiał pod płaskim sufitem na 9 m).
    duct = bpy.data.objects["Kanal_wentylacyjny_hala"]
    bb = [duct.matrix_world @ Vector(b) for b in duct.bound_box]
    dx = (min(v.x for v in bb) + max(v.x for v in bb)) * 0.5
    dtop = max(v.z for v in bb)
    y = min(v.y for v in bb) + 0.4
    i = 0
    while y < max(v.y for v in bb):
        box("Kanal_wieszak_%d" % i, (dx - 0.02, y - 0.02, dtop - 0.05), (dx + 0.02, y + 0.02, underside(y) + 0.02), metal, coll("Rury_instalacje"))
        y += 2.0
        i += 1

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
