"""Krok 14 przebudowy Siedziby: tekstury wnętrza i kolorowe metale (siedziba_v18 -> siedziba_v19).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v18.blend \
      -P tools/blender/hq_v19_interior.py -- assets/models/hq/source/siedziba_v19.blend

Skrypt:
  1. rozpoznaje, które lica ścian przybudówki i biura są w środku (pod nimi jest podłoga) i daje im
     tynk wewnętrzny zamiast elewacji; sufity dostają farbę zamiast żwiru z dachu,
  2. teksturuje ściany i podłogi: hala i magazyn beton, biuro i pokój płytki,
  3. maluje w hali lamperię (dół ścian w kolorze, nad nią ciemny pasek) i daje listwy oraz progi,
  4. barwi jedną blachę na kolorowe drzwi, rury, szafkę hydrantową i szyldy.
"""
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, color_material, set_texture, tint_texture  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
LAMPERIA_Z = 1.4
STRIPE = 0.06
METAL_LIN = 0.55   # średnia jasność (liniowa) metal_light.jpg - kolor farby dzielimy przez nią

## Materiał -> (tekstura, ile metrów ma jedno powtórzenie)
SURFACES = {
    "Sciana_hala": ("hall_wall.jpg", 4.0), "Sciana_wewnetrzna": ("office_wall.jpg", 3.0),
    "Posadzka_beton": ("hall_floor.jpg", 5.0), "Posadzka_plytki": ("floor_tiles.jpg", 2.0),
    "Kanal_wentylacyjny": ("metal_zinc.jpg", 1.6), "Metal_ciemny_rury": ("metal_dark.jpg", 1.6),
}
## Materiały metalowe barwione na swój dotychczasowy kolor
TINTED = ("Drzwi_turkus", "Drzwi_pomarancz", "Drzwi_musztarda", "Rura_czerwona", "Rura_niebieska", "Rura_zielona",
          "Rura_szara", "Rura_zolta", "Zawor_czerwony", "Szafka_hydrantowa", "Szyld", "Szyld_tlo_napisu")


def slot(obj, mat):
    for i, m in enumerate(obj.data.materials):
        if m == mat:
            return i
    obj.data.materials.append(mat)
    return len(obj.data.materials) - 1


def edit(obj, fn):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    fn(bm)
    bm.to_mesh(obj.data)
    bm.free()


def cut_z(obj, *heights):
    """Dodaje poziome krawędzie na podanych wysokościach (świat), kształt się nie zmienia."""
    inv = obj.matrix_world.inverted()
    no = (inv.to_3x3().transposed() @ Vector((0, 0, 1))).normalized()

    def fn(bm):
        for z in heights:
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4,
                                   plane_co=inv @ Vector((0, 0, z)), plane_no=no)
    edit(obj, fn)


def interior(mats):
    """Lico jest w środku, gdy promień w dół tuż przed nim trafia w podłogę pomieszczenia."""
    scene, dg = bpy.context.scene, bpy.context.evaluated_depsgraph_get()
    zewn = bpy.data.materials["Sciana_przybudowka"]
    count = 0
    todo = []
    for o in bpy.data.objects:
        if o.type != "MESH" or o.name.startswith("Attyka_") or zewn.name not in [m.name for m in o.data.materials if m]:
            continue
        rot = o.matrix_world.to_3x3()
        for p in o.data.polygons:
            if o.data.materials[p.material_index] != zewn:
                continue
            n = (rot @ p.normal).normalized()
            if abs(n.z) > 0.5:
                continue
            c = o.matrix_world @ p.center
            # Kilka punktów lica: środek może wypaść w drzwiach albo nad progiem.
            pts = [c] + [c.lerp(o.matrix_world @ o.data.vertices[v].co, 0.8) for v in p.vertices]
            hits = 0
            for q in pts:
                ok, _, _, _, hit, _ = scene.ray_cast(dg, q + n * 0.12, Vector((0, 0, -1)))
                hits += bool(ok and hit.name.startswith("Podloga_"))
            if hits * 2 > len(pts):
                room = mats["Sciana_hala"] if c.x < -4.8 and c.y < 8.0 else mats["Sciana_wewnetrzna"]
                todo.append((o, p.index, room))
    for o, index, room in todo:
        o.data.polygons[index].material_index = slot(o, room)
        count += 1
    print("lica wewnętrzne:", count, sorted({o.name for o, _, _ in todo}))


def skirting(names):
    """Listwy przypodłogowe wzdłuż dolnych krawędzi ścian od środka. Zakrywają szparę między ścianą
    a podłogą, przez którą prześwitywała trawa. Otwory drzwi mają własne krawędzie, więc zostają wolne."""
    m = Mesh()
    for o in list(bpy.data.objects):
        if o.type != "MESH" or not any(mat and mat.name in names for mat in o.data.materials):
            continue
        mw, rot = o.matrix_world, o.matrix_world.to_3x3()
        for p in o.data.polygons:
            mat = o.data.materials[p.material_index]
            n = (rot @ p.normal).normalized()
            if mat is None or mat.name not in names or abs(n.z) > 0.1:
                continue
            low = [w for w in (mw @ o.data.vertices[v].co for v in p.vertices) if abs(w.z) < 0.03]
            if len(low) < 2:
                continue
            d = Vector((-n.y, n.x, 0))
            low.sort(key=lambda w: w.dot(d))
            a, b = low[0], low[-1]
            if (b - a).length < 0.05:
                continue
            a, b = Vector((a.x, a.y, 0)), Vector((b.x, b.y, 0))
            up, out = Vector((0, 0, 0.09)), n * 0.018
            lo = [a - n * 0.01, b - n * 0.01, b + out, a + out]
            m.hexa([v - Vector((0, 0, 0.02)) for v in lo] + [v + up for v in lo])
    m.save("Listwy_przypodlogowe", bpy.data.materials["Rama_ciemna"], bpy.data.objects["Podloga_hala"].users_collection[0], uv_scale=1.6)


def thresholds():
    """Niskie progi w ościeżnicach i w przejściu magazyn-pokój: podłogi pomieszczeń stykają się tam
    fazowanymi krawędziami i było widać trawę."""
    m = Mesh()
    top = 0.008
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith("Drzwi_") and o.name.endswith("_oscieznica"):
            w = [o.matrix_world @ v.co for v in o.data.vertices]
            lo = [min(v[i] for v in w) for i in range(2)]
            hi = [max(v[i] for v in w) for i in range(2)]
            if min(v.z for v in w) < 0.1:
                m.box((lo[0] + 0.02, lo[1] + 0.02, -0.02), (hi[0] - 0.02, hi[1] - 0.02, top))
                print("próg", o.name, [round(c, 2) for c in lo + hi])
    m.box((-8.75, 7.8, -0.02), (-4.9, 8.2, top))
    m.save("Progi", bpy.data.materials["Metal_ciemny"], bpy.data.objects["Podloga_hala"].users_collection[0], uv_scale=1.6)


def retexture(scales):
    """UV w skali świata, osobno dla każdego materiału (ściany mają elewację i wnętrze w jednej bryle)."""
    for o in bpy.data.objects:
        if o.type != "MESH" or not any(m and m.name in scales for m in o.data.materials):
            continue
        mw, rot = o.matrix_world, o.matrix_world.to_3x3()
        size = [scales.get(m.name) if m else None for m in o.data.materials]

        def fn(bm):
            uv = bm.loops.layers.uv.verify()
            for f in bm.faces:
                s = size[f.material_index]
                if s is None:
                    continue
                n = rot @ f.normal
                axis = max(range(3), key=lambda i: abs(n[i]) + (0.001 if i == 2 else 0))
                a, b = ((1, 2), (0, 2), (0, 1))[axis]
                for loop in f.loops:
                    p = mw @ loop.vert.co
                    loop[uv].uv = (p[a] / s, p[b] / s)
        edit(o, fn)


def main():
    bpy.context.view_layer.update()
    mats = {name: bpy.data.materials[name] for name in SURFACES}

    # 1. Ściany i sufity od środka.
    cut_z(bpy.data.objects["Zaplecze_sciana_zachodnia"], 5.0)  # wyżej to już elewacja nad dachem biura
    bpy.context.view_layer.update()
    interior(mats)
    for name in ("Dach_magazyn", "Dach_zaplecze"):
        o = bpy.data.objects[name]
        i = slot(o, mats["Sciana_wewnetrzna"])
        for p in o.data.polygons:
            if (o.matrix_world.to_3x3() @ p.normal).z < -0.9:
                p.material_index = i

    # 2. Podłogi: w magazynie beton jak w hali.
    for m in SURFACES:
        set_texture(mats[m], SURFACES[m][0])
    o = bpy.data.objects["Podloga_magazyn"]
    for i, m in enumerate(o.data.materials):
        if m == mats["Posadzka_plytki"]:
            o.data.materials[i] = mats["Posadzka_beton"]

    # 3. Lamperia w hali.
    paint = color_material("Lamperia", (1, 1, 1))
    tint_texture(paint, "hall_wall.jpg", (0.17, 0.29, 0.33))
    for o in [o for o in bpy.data.objects if o.name.startswith("Hala_sciana_")]:
        cut_z(o, LAMPERIA_Z, LAMPERIA_Z + STRIPE)
        low, line = slot(o, paint), slot(o, bpy.data.materials["Rama_ciemna"])
        wall = [m.name if m else "" for m in o.data.materials].index("Sciana_hala")
        for p in o.data.polygons:
            if p.material_index != wall or abs(p.normal.z) > 0.5:
                continue
            c = o.matrix_world @ p.center
            if not (-4.6 < c.x < 4.6 and 0.3 < c.y < 9.9):
                continue  # tylko od strony hali
            if c.z < LAMPERIA_Z:
                p.material_index = low
            elif c.z < LAMPERIA_Z + STRIPE:
                p.material_index = line

    skirting(("Sciana_hala", "Sciana_wewnetrzna", "Lamperia"))
    thresholds()

    # 4. Kolorowe metale z jednej tekstury.
    for name in TINTED:
        m = bpy.data.materials[name]
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        tint_texture(m, "metal_light.jpg", [min(1.0, c / METAL_LIN) for c in b.inputs["Base Color"].default_value[:3]])

    scales = {name: s for name, (_, s) in SURFACES.items()}
    scales.update({name: 1.6 for name in TINTED})
    scales.update({"Lamperia": 4.0, "Rama_ciemna": 1.6})
    retexture(scales)

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
