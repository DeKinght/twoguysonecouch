"""Krok 5 przebudowy Siedziby: biuro (siedziba_v11 -> siedziba_v12).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v11.blend \
      -P tools/blender/hq_v12_office.py -- assets/models/hq/source/siedziba_v12.blend

Biuro (zaplecze) w Blenderze: x -4,35..2,35, y 10,2..16,2, ściany do 5 m, attyka do 5,77 m.
Front biura (od ulicy) to ściana x 1,95..2,35; hala przylega od y = 10,2.
Skrypt:
  1. wycina otwór na drzwi we froncie biura (y 10,6..11,6, do 2,1 m) i w cokole, dokłada ościeża,
  2. stawia drzwi "Drzwi_biuro_front" (z klamkami - gra robi z nich otwierane skrzydło),
     ramę, daszek nad drzwiami i próg,
  3. daszki nad oknami biura, klimatyzator i skrzynkę elektryczną na froncie, rury,
  4. barierkę na attyce dachu biura (dach będzie dostępny po schodach) i antenę satelitarną,
  5. ściany biura i przybudówki dostają teksturę tynku (render_cream.jpg).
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

FRONT_X0, FRONT_X1 = 1.95, 2.35   # grubość ściany frontowej biura
DOOR_Y0, DOOR_Y1 = 10.6, 11.6
DOOR_H = 2.1
ROOF_Z = 5.25                     # wierzch dachu biura
PARAPET_Z = 5.77
BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
RENDER_OBJECTS = ["Magazyn_sciana_dzialowa", "Magazyn_sciana_polnocna", "Magazyn_sciana_poludniowa",
                  "Magazyn_sciana_zachodnia", "Zaplecze_sciana_polnocna", "Zaplecze_sciana_wschodnia",
                  "Zaplecze_sciana_zachodnia", "Zaplecze_nadproze_laczace", "Attyka_magazyn", "Attyka_zaplecze"]


def world_uv(bm, mw, scale):
    uv = bm.loops.layers.uv.verify()
    rot = mw.to_3x3()
    for f in bm.faces:
        n = (rot @ f.normal).normalized()
        for loop in f.loops:
            p = mw @ loop.vert.co
            if abs(n.z) > max(abs(n.x), abs(n.y)):
                loop[uv].uv = (p.x / scale, p.y / scale)
            elif abs(n.x) >= abs(n.y):
                loop[uv].uv = (p.y / scale, p.z / scale)
            else:
                loop[uv].uv = (p.x / scale, p.z / scale)


def finish(name, bm, mat, collection, uv_scale=1.5, parent=None):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    world_uv(bm, Matrix.Identity(4), uv_scale)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def box(name, mn, mx, mat, collection, uv_scale=1.5, parent=None):
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                                     (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]]
    for f in BOX_F:
        bm.faces.new([vs[i] for i in f])
    return finish(name, bm, mat, collection, uv_scale, parent)


def slanted(name, x0, x1, y0, y1, z_wall, z_out, t, mat, collection):
    """Daszek: płyta od ściany (x0, z_wall) do końca (x1, z_out); działa też dla x1 < x0."""
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in [(x0, y0, z_wall), (x1, y0, z_out), (x1, y1, z_out), (x0, y1, z_wall),
                                     (x0, y0, z_wall + t), (x1, y0, z_out + t), (x1, y1, z_out + t), (x0, y1, z_wall + t)]]
    for f in BOX_F:
        bm.faces.new([vs[i] for i in f])
    return finish(name, bm, mat, collection)


def slanted_y(name, x0, x1, y0, y1, z_wall, z_out, t, mat, collection):
    """Daszek wysunięty w +y (od ściany y0 do y1)."""
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in [(x0, y0, z_wall), (x1, y0, z_wall), (x1, y1, z_out), (x0, y1, z_out),
                                     (x0, y0, z_wall + t), (x1, y0, z_wall + t), (x1, y1, z_out + t), (x0, y1, z_out + t)]]
    for f in BOX_F:
        bm.faces.new([vs[i] for i in f])
    return finish(name, bm, mat, collection)


def beam(name, a, b, t, mat, collection):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    side = d.cross(Vector((0, 0, 1)))
    if side.length < 1e-4:
        side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(d).normalized()
    h = t * 0.5
    bm = bmesh.new()
    vs = []
    for p in (a, b):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append(bm.verts.new(p + side * sx * h + up * sy * h))
    for f in [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]:
        bm.faces.new([vs[i] for i in f])
    return finish(name, bm, mat, collection)


def color_material(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.75
    return m


def cut_door(wall):
    """Otwór w ścianie frontowej biura + ościeża (z materiałem ściany)."""
    me = wall.data
    mats = [m.name if m else "" for m in me.materials]
    wall_idx = mats.index("Sciana_przybudowka")
    bm = bmesh.new()
    bm.from_mesh(me)
    mw = wall.matrix_world
    inv = mw.inverted()
    for co, no in (((0, DOOR_Y0, 0), (0, 1, 0)), ((0, DOOR_Y1, 0), (0, 1, 0)), ((0, 0, DOOR_H), (0, 0, 1))):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=inv @ Vector(co),
                               plane_no=(inv.to_3x3().transposed() @ Vector(no)).normalized())
    doomed = []
    for f in bm.faces:
        c = mw @ f.calc_center_median()
        if DOOR_Y0 < c.y < DOOR_Y1 and c.z < DOOR_H:
            doomed.append(f)
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    x0, x1 = FRONT_X0, FRONT_X1
    for pts in ([(x0, DOOR_Y0, 0), (x1, DOOR_Y0, 0), (x1, DOOR_Y0, DOOR_H), (x0, DOOR_Y0, DOOR_H)],
                [(x1, DOOR_Y1, 0), (x0, DOOR_Y1, 0), (x0, DOOR_Y1, DOOR_H), (x1, DOOR_Y1, DOOR_H)],
                [(x0, DOOR_Y0, DOOR_H), (x1, DOOR_Y0, DOOR_H), (x1, DOOR_Y1, DOOR_H), (x0, DOOR_Y1, DOOR_H)]):
        f = bm.faces.new([bm.verts.new(inv @ Vector(p)) for p in pts])
        f.material_index = wall_idx
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.update()
    print("otwór na drzwi: usunięto %d ścianek" % len(doomed))


def cut_plinth(plinth):
    me = plinth.data
    bm = bmesh.new()
    bm.from_mesh(me)
    mw = plinth.matrix_world
    inv = mw.inverted()
    for y in (DOOR_Y0, DOOR_Y1):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=inv @ Vector((0, y, 0)),
                               plane_no=(inv.to_3x3().transposed() @ Vector((0, 1, 0))).normalized())
    doomed = [f for f in bm.faces if DOOR_Y0 < (mw @ f.calc_center_median()).y < DOOR_Y1
              and 2.2 < (mw @ f.calc_center_median()).x < 2.6]
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bm.to_mesh(me)
    bm.free()
    me.update()


def main():
    doors = bpy.data.collections["Drzwi_i_brama"]
    det = bpy.data.collections["Detale_zewnetrzne"]
    roofs = bpy.data.collections["Dachy"]
    frame = bpy.data.materials["Rama_ciemna"]
    dark = bpy.data.materials["Metal_ciemny"]
    light = bpy.data.materials["Metal_jasny"]
    handle_mat = bpy.data.materials["Klamka_metal"]
    concrete = bpy.data.materials["Beton_jasny"]
    door_mat = color_material("Drzwi_biuro", (0.30, 0.42, 0.46))
    awning_mat = color_material("Daszek_okno", (0.42, 0.45, 0.47))

    # 1. Otwór w ścianie i w cokole (modyfikatory nakładamy wcześniej - fazka psułaby otwór).
    wall = bpy.data.objects["Zaplecze_sciana_wschodnia"]
    for mod in list(wall.modifiers):
        wall.modifiers.remove(mod)
    cut_door(wall)
    plinth = bpy.data.objects["Cokol"]
    for mod in list(plinth.modifiers):
        plinth.modifiers.remove(mod)
    cut_plinth(plinth)

    # 2. Drzwi (skrzydło + klamki jako dziecko "..._klamki" - po nim gra wybiera stronę zawiasu).
    leaf = box("Drzwi_biuro_front", (2.24, DOOR_Y0 + 0.02, 0.01), (2.29, DOOR_Y1 - 0.02, DOOR_H - 0.02), door_mat, doors)
    box("Drzwi_biuro_front_panele", (2.285, DOOR_Y0 + 0.14, 1.15), (2.31, DOOR_Y1 - 0.14, 1.9), door_mat, doors, parent=leaf)
    box("Drzwi_biuro_front_okienko", (2.285, DOOR_Y0 + 0.22, 1.3), (2.305, DOOR_Y1 - 0.22, 1.8),
        bpy.data.materials["Szyba"], doors, parent=leaf)
    # Klamki z obu stron w jednym obiekcie "..._klamki" - po nim gra wybiera stronę zawiasu.
    hy = DOOR_Y1 - 0.14
    bm = bmesh.new()
    for x0, x1 in ((2.29, 2.36), (2.17, 2.24)):
        vs = [bm.verts.new(p) for p in [(x0, hy - 0.12, 0.98), (x1, hy - 0.12, 0.98), (x1, hy, 0.98), (x0, hy, 0.98),
                                         (x0, hy - 0.12, 1.04), (x1, hy - 0.12, 1.04), (x1, hy, 1.04), (x0, hy, 1.04)]]
        for f in BOX_F:
            bm.faces.new([vs[i] for i in f])
    finish("Drzwi_biuro_front_klamki", bm, handle_mat, doors, parent=leaf)
    # Rama, daszek nad drzwiami, próg.
    fx0, fx1 = FRONT_X1, FRONT_X1 + 0.07
    box("Drzwi_biuro_front_rama_l", (fx0, DOOR_Y0 - 0.1, 0.0), (fx1, DOOR_Y0, DOOR_H + 0.1), frame, doors)
    box("Drzwi_biuro_front_rama_p", (fx0, DOOR_Y1, 0.0), (fx1, DOOR_Y1 + 0.1, DOOR_H + 0.1), frame, doors)
    box("Drzwi_biuro_front_rama_g", (fx0, DOOR_Y0 - 0.1, DOOR_H), (fx1, DOOR_Y1 + 0.1, DOOR_H + 0.1), frame, doors)
    slanted("Drzwi_biuro_front_daszek", FRONT_X1, FRONT_X1 + 0.85, DOOR_Y0 - 0.3, DOOR_Y1 + 0.3, 2.62, 2.45, 0.06, awning_mat, det)
    for i, y in enumerate((DOOR_Y0 - 0.25, DOOR_Y1 + 0.25)):
        beam("Drzwi_biuro_front_wspornik_%d" % i, (FRONT_X1, y, 2.15), (FRONT_X1 + 0.75, y, 2.46), 0.04, dark, det)
    box("Drzwi_biuro_front_prog", (FRONT_X1, DOOR_Y0 - 0.25, -0.05), (FRONT_X1 + 0.9, DOOR_Y1 + 0.25, 0.02), concrete, det)

    # 3. Daszki nad oknami, klimatyzator, skrzynka elektryczna, rury.
    slanted("Okno_zaplecze_wschod_daszek", FRONT_X1, FRONT_X1 + 0.55, 12.25, 14.15, 2.7, 2.5, 0.05, awning_mat, det)
    slanted_y("Okno_zaplecze_polnoc_daszek", -2.3, 0.1, 16.2, 16.75, 2.7, 2.5, 0.05, awning_mat, det)
    box("Klimatyzator_biuro", (FRONT_X1, 14.45, 3.0), (FRONT_X1 + 0.3, 15.4, 3.6), light, det)
    box("Klimatyzator_biuro_kratka", (FRONT_X1 + 0.3, 14.55, 3.08), (FRONT_X1 + 0.32, 15.0, 3.52), dark, det)
    beam("Klimatyzator_biuro_rura", (FRONT_X1 + 0.05, 15.3, 3.0), (FRONT_X1 + 0.05, 15.3, 0.4), 0.05, dark, det)
    box("Skrzynka_elektryczna", (FRONT_X1, 11.85, 1.2), (FRONT_X1 + 0.16, 12.2, 1.8), dark, det)
    beam("Skrzynka_elektryczna_rura", (FRONT_X1 + 0.04, 12.02, 1.8), (FRONT_X1 + 0.04, 12.02, PARAPET_Z), 0.05, dark, det)

    # 4. Barierka na attyce (front, północ, tył od strony, gdzie nie ma przybudówki) i antena.
    rail_top = PARAPET_Z + 0.95
    edges = [((2.32, 10.3), (2.32, 10.9)), ((2.32, 11.9), (2.32, 16.15)),  # przerwa: wejście ze schodów pożarowych
              ((2.32, 16.17), (-4.3, 16.17)), ((-4.32, 16.15), (-4.32, 13.1))]
    for e, (a, b) in enumerate(edges):
        a3, b3 = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0))
        n = max(2, int((b3 - a3).length / 1.4) + 1)
        for i in range(n):
            p = a3.lerp(b3, i / (n - 1))
            box("Barierka_biuro_%d_slupek_%d" % (e, i), (p.x - 0.03, p.y - 0.03, PARAPET_Z), (p.x + 0.03, p.y + 0.03, rail_top), dark, roofs)
        for j, z in enumerate((rail_top - 0.03, PARAPET_Z + 0.5)):
            beam("Barierka_biuro_%d_porecz_%d" % (e, j), (a[0], a[1], z), (b[0], b[1], z), 0.05, dark, roofs)
    beam("Antena_maszt", (-3.4, 15.4, ROOF_Z), (-3.4, 15.4, ROOF_Z + 0.9), 0.06, dark, roofs)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=0.42, radius2=0.5, depth=0.08)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector(), matrix=Matrix.Rotation(math.radians(55), 3, "Y"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((-3.3, 15.4, ROOF_Z + 1.05)))
    finish("Antena_talerz", bm, light, roofs)
    beam("Antena_ramie", (-3.3, 15.4, ROOF_Z + 1.05), (-2.85, 15.4, ROOF_Z + 1.4), 0.03, dark, roofs)

    # 5. Tynk na ścianach biura i przybudówki.
    render = bpy.data.materials["Sciana_przybudowka"]
    render.use_nodes = True
    nt = render.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.join(TEX, "render_cream.jpg"), check_existing=True)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    for name in RENDER_OBJECTS:
        o = bpy.data.objects.get(name)
        if o is None:
            print("brak", name)
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        world_uv(bm, o.matrix_world, 3.0)
        bm.to_mesh(o.data)
        bm.free()

    # 6. Ściany hali od strony biura i przybudówki: tam jest wnętrze, więc zamiast blachy tynk.
    for name, cut, inside in (
            ("Hala_sciana_polnocna", [((2.35, 0, 0), (1, 0, 0)), ((0, 0, 5.0), (0, 0, 1))],
             lambda c: c.x < 2.35 and c.z < 5.0 and c.y > 10.0),
            ("Hala_sciana_zachodnia", [((0, 0, 6.0), (0, 0, 1))],
             lambda c: c.z < 6.0 and c.x < -4.7)):
        o = bpy.data.objects[name]
        mats = [m.name if m else "" for m in o.data.materials]
        if "Blacha_sciana" not in mats:
            continue
        if "Sciana_przybudowka" not in mats:
            o.data.materials.append(render)
            mats.append("Sciana_przybudowka")
        sheet_i, render_i = mats.index("Blacha_sciana"), mats.index("Sciana_przybudowka")
        bm = bmesh.new()
        bm.from_mesh(o.data)
        mw = o.matrix_world
        inv = mw.inverted()
        for co, no in cut:
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            bmesh.ops.bisect_plane(bm, geom=geom, plane_co=inv @ Vector(co),
                                   plane_no=(inv.to_3x3().transposed() @ Vector(no)).normalized())
        changed = 0
        for f in bm.faces:
            if f.material_index == sheet_i and inside(mw @ f.calc_center_median()):
                f.material_index = render_i
                changed += 1
        world_uv(bm, mw, 3.0)
        bm.to_mesh(o.data)
        bm.free()
        print(name, "tynk zamiast blachy:", changed)

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
