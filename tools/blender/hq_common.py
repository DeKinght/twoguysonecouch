"""Wspólne klocki skryptów przebudowy Siedziby (hq_v14_windows.py i nowsze).

Współrzędne Blendera (metry, Z w górę): hala x -4,9..4,9, y 0..10,2; brama w ścianie x = 4,9;
przybudówka (magazyn + pokój) x -9,1..-4,9; biuro (zaplecze) x -4,35..2,35, y 10,2..16,2.
W grze: x = 4,9 - x_blendera, z = y_blendera + 4,28, y = z_blendera.
"""
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "assets", "textures", "hq_ext")
BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def world_uv(bm, mw, scale, swap=False):
    """UV w skali świata z dominującej osi normalnej. scale: liczba albo {indeks materiału: skala}.
    swap: na powierzchniach poziomych żeberka blachy biegną wzdłuż X (a nie Y)."""
    uv = bm.loops.layers.uv.verify()
    rot = mw.to_3x3()
    for f in bm.faces:
        s = scale.get(f.material_index, 2.0) if isinstance(scale, dict) else scale
        n = (rot @ f.normal).normalized()
        for loop in f.loops:
            p = mw @ loop.vert.co
            if abs(n.z) > max(abs(n.x), abs(n.y)):
                loop[uv].uv = (p.y / s, p.x / s) if swap else (p.x / s, p.y / s)
            elif abs(n.x) >= abs(n.y):
                loop[uv].uv = (p.y / s, p.z / s)
            else:
                loop[uv].uv = (p.x / s, p.z / s)


class Mesh:
    """Zbiera wiele brył i zapisuje je jako jeden obiekt."""

    def __init__(self):
        self.bm = bmesh.new()

    def hexa(self, pts):
        vs = [self.bm.verts.new(p) for p in pts]
        for f in BOX_F:
            self.bm.faces.new([vs[i] for i in f])

    def box(self, mn, mx):
        x0, y0, z0 = (min(a, b) for a, b in zip(mn, mx))
        x1, y1, z1 = (max(a, b) for a, b in zip(mn, mx))
        self.hexa([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)])

    def beam(self, a, b, t):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        side = d.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(d).normalized()
        h = t * 0.5
        vs = []
        for p in (a, b):
            for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                vs.append(self.bm.verts.new(p + side * sx * h + up * sy * h))
        for f in [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]:
            self.bm.faces.new([vs[i] for i in f])

    def tube(self, a, b, r0, r1=None, segments=10):
        """Walec / stożek od a do b."""
        a, b = Vector(a), Vector(b)
        r1 = r0 if r1 is None else r1
        d = b - a
        m = Matrix.Translation((a + b) * 0.5) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=segments,
                              radius1=r0, radius2=r1, depth=d.length, matrix=m)

    def pipe(self, pts, r, collars=True):
        """Rura po łamanej: odcinki, kolanka (kostki) i obejmy co ~1,6 m."""
        pts = [Vector(p) for p in pts]
        for a, b in zip(pts, pts[1:]):
            self.tube(a, b, r, segments=8)
            if collars:
                n = int((b - a).length / 1.6)
                d = (b - a).normalized()
                for i in range(1, n + 1):
                    c = a.lerp(b, i / (n + 1))
                    self.tube(c - d * 0.03, c + d * 0.03, r * 1.5, segments=8)
        for p in pts[1:-1]:
            k = r * 1.35
            self.box(p - Vector((k, k, k)), p + Vector((k, k, k)))

    def save(self, name, mat, collection, uv_scale=1.5, parent=None, swap=False):
        me = bpy.data.meshes.new(name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        world_uv(self.bm, Matrix.Identity(4), uv_scale, swap)
        self.bm.to_mesh(me)
        self.bm.free()
        me.materials.append(mat)
        obj = bpy.data.objects.new(name, me)
        collection.objects.link(obj)
        if parent is not None:
            obj.parent = parent
            # Bryły są w układzie świata, a rodzic może mieć przesunięty środek (np. brama).
            obj.matrix_parent_inverse = parent.matrix_basis.inverted()
        return obj


def collection(name):
    c = bpy.data.collections.get(name)
    if c is None:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def bsdf_of(mat):
    mat.use_nodes = True
    return next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def color_material(name, rgb, roughness=0.75):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    b = bsdf_of(m)
    b.inputs["Base Color"].default_value = (*rgb, 1.0)
    b.inputs["Roughness"].default_value = roughness
    return m


def set_texture(mat, filename):
    """Podpina teksturę z assets/textures/hq_ext pod kolor materiału."""
    b = bsdf_of(mat)
    nt = mat.node_tree
    for n in [n for n in nt.nodes if n.type == "TEX_IMAGE"]:
        nt.nodes.remove(n)
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.join(TEX, filename), check_existing=True)
    nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85


def tint_texture(mat, filename, rgb):
    """Tekstura mnożona przez kolor (jedna blacha na wiele kolorów farby). Eksport glTF zapisuje kolor
    jako baseColorFactor, więc nie powstaje dodatkowy obrazek. rgb: kolor liniowy."""
    set_texture(mat, filename)
    nt = mat.node_tree
    for n in [n for n in nt.nodes if n.type == "MIX"]:
        nt.nodes.remove(n)
    tex = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    nt.links.new(tex.outputs["Color"], mix.inputs[6])
    mix.inputs[7].default_value = (*rgb, 1.0)
    nt.links.new(mix.outputs[2], bsdf_of(mat).inputs["Base Color"])


def remove(*names):
    for name in names:
        o = bpy.data.objects.get(name)
        if o is not None:
            bpy.data.objects.remove(o, do_unlink=True)


def flat(obj):
    """Bez fazek i gładkiego cieniowania - po cięciu ściany dawały ciemne plamy."""
    for mod in list(obj.modifiers):
        obj.modifiers.remove(mod)
    for poly in obj.data.polygons:
        poly.use_smooth = False


def cut_opening(wall, axis, u0, u1, z0, z1, faces, reveal_material):
    """Prostokątny otwór w ścianie z ościeżami. axis: oś wzdłuż ściany ("x" albo "y"),
    faces: współrzędne obu lic ściany (na osi grubości)."""
    flat(wall)
    me = wall.data
    mats = [m.name if m else "" for m in me.materials]
    reveal = mats.index(reveal_material)
    bm = bmesh.new()
    bm.from_mesh(me)
    mw = wall.matrix_world
    inv = mw.inverted()
    nrm = inv.to_3x3().transposed()
    along = Vector((1, 0, 0)) if axis == "x" else Vector((0, 1, 0))
    for co, no in ((along * u0, along), (along * u1, along), (Vector((0, 0, z0)), Vector((0, 0, 1))),
                   (Vector((0, 0, z1)), Vector((0, 0, 1)))):
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                               plane_co=inv @ co, plane_no=(nrm @ no).normalized())
    doomed = []
    for f in bm.faces:
        c = mw @ f.calc_center_median()
        if u0 < (c.x if axis == "x" else c.y) < u1 and z0 < c.z < z1:
            doomed.append(f)
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    d0, d1 = faces

    def p(u, d, z):
        return inv @ (Vector((u, d, z)) if axis == "x" else Vector((d, u, z)))

    for quad in ([(u0, d0, z0), (u0, d1, z0), (u0, d1, z1), (u0, d0, z1)], [(u1, d0, z0), (u1, d1, z0), (u1, d1, z1), (u1, d0, z1)],
                 [(u0, d0, z0), (u1, d0, z0), (u1, d1, z0), (u0, d1, z0)], [(u0, d0, z1), (u1, d0, z1), (u1, d1, z1), (u0, d1, z1)]):
        f = bm.faces.new([bm.verts.new(p(*q)) for q in quad])
        f.material_index = reveal
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.update()
    print("otwór %s: usunięto %d ścianek" % (wall.name, len(doomed)))
    if len(doomed) < 2:
        raise RuntimeError("otwór w %s nie przeszedł na wylot" % wall.name)
