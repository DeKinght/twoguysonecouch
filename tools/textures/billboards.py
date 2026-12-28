"""Billboardy: sceny 3D z postaci i rzeczy z gry (Blender Cycles) + układ graficzny każdej marki. Atlas składa tools/decor/ads.py.

    python tools/textures/billboards.py sceny [nazwa ...]     (wymaga modułu bpy) -> tools/textures/billboardy/<nazwa>.webp, wycinanki z przezroczystym tłem
    python tools/textures/billboards.py podglad KATALOG [nazwa ...]     gotowe reklamy 2048 x 880

Sceny: metry, postać patrzy na widza (-Y), widz stoi po stronie -Y. Układy (LAYOUT) są w tools/textures/billboards_layout.py.
"""
import math
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
CUT = os.path.join(ROOT, "tools/textures/billboardy")

if len(sys.argv) > 1 and sys.argv[1] == "sceny":
    sys.path.insert(0, os.path.join(ROOT, "tools/ui"))
    import menu_render as M
    from menu_render import *  # noqa: F403  (mat, puff, lathe, rod, slab, light, glb, SLOTS...)


# --- Postacie --------------------------------------------------------------------------------------

class Actor:
    """Postać z gry w pozie z animacji; potem można jej ustawić ręce i nogi."""

    def __init__(self, name, action="Idle_3", t=0.3, at=(0, 0, 0), yaw=0.0, scale=1.0):
        before, acts = set(bpy.data.objects), set(bpy.data.actions)
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, f"assets/characters/{name}/{name}.glb"))
        new = [o for o in bpy.data.objects if o not in before]
        self.arm = arm = next(o for o in new if o.type == "ARMATURE")
        self.skin = [o for o in new if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
        for o in [o for o in new if o.type == "MESH" and o not in self.skin]:
            bpy.data.objects.remove(o)
        act = next(a for a in bpy.data.actions if a not in acts and a.name.split(".")[0] == action)
        arm.animation_data_create()
        for tr in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(tr)
        arm.animation_data.action = act
        if act.slots:
            arm.animation_data.action_slot = act.slots[0]
        a, b = act.frame_range
        f = a + (b - a) * t
        bpy.context.scene.frame_set(int(f), subframe=f - int(f))
        pose = {p.name: p.matrix_basis.copy() for p in arm.pose.bones}
        arm.animation_data_clear()
        for p in arm.pose.bones:
            p.matrix_basis = pose[p.name]
        self.root = bpy.data.objects.new("os_" + name, None)
        bpy.context.scene.collection.objects.link(self.root)
        for o in bpy.data.objects:
            if o not in before and o.parent is None and o is not self.root:
                o.parent = self.root
        self.root.rotation_euler = (0, 0, math.radians(yaw))
        self.root.location = at
        self.root.scale = (scale,) * 3
        bpy.context.view_layer.update()

    def bone(self, name):
        return next((b for b in self.arm.pose.bones if b.name.split(":")[-1] == name), None)

    def aim(self, name, to):
        """Kość w stronę `to` (układ postaci: +X jej lewa ręka, -Y przed nią, +Z góra)."""
        b = self.bone(name)
        if b is None:
            return
        want = (self.arm.matrix_world.inverted().to_3x3() @ (self.root.matrix_world.to_3x3() @ Vector(to))).normalized()
        m = b.matrix.copy()
        q = m.col[1].to_3d().normalized().rotation_difference(want)
        r = (q.to_matrix() @ m.to_3x3()).to_4x4()
        r.translation = m.translation
        b.matrix = r
        bpy.context.view_layer.update()

    def limb(self, side, upper, lower, hand=None, leg=False):
        a, b, c = ("UpLeg", "Leg", "Foot") if leg else ("Arm", "ForeArm", "Hand")
        self.aim(side + a, upper)
        self.aim(side + b, lower)
        if hand:
            self.aim(side + c, hand)

    def reach(self, side, target, pole=(0, 0.2, -1)):
        """Dłoń w punkt `target` (układ świata); pole = w którą stronę zgina się łokieć (układ postaci)."""
        inv = self.root.matrix_world.to_3x3().normalized().inverted()
        a, e, h = self.at(side + "Arm"), self.at(side + "ForeArm"), self.at(side + "Hand")
        l1, l2 = (e - a).length, (h - e).length
        to = Vector(target) - a
        d = min(to.length, (l1 + l2) * 0.995)
        n = to.normalized()
        c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
        side_ = inv.inverted() @ Vector(pole)
        side_ = (side_ - n * side_.dot(n)).normalized()
        elbow = a + n * l1 * c + side_ * l1 * math.sqrt(max(0.0, 1 - c * c))
        self.aim(side + "Arm", inv @ (elbow - a))
        self.aim(side + "ForeArm", inv @ (a + n * d - elbow))

    def turn(self, name, x=0.0, y=0.0, z=0.0):
        """Obrót kości w układzie postaci [stopnie] (np. głowa)."""
        b = self.bone(name)
        base = self.arm.matrix_world.inverted().to_3x3() @ self.root.matrix_world.to_3x3()
        r = Matrix.Rotation(math.radians(z), 3, "Z") @ Matrix.Rotation(math.radians(y), 3, "Y") @ Matrix.Rotation(math.radians(x), 3, "X")
        m = b.matrix.copy()
        n = ((base @ r @ base.inverted()).normalized() @ m.to_3x3()).to_4x4()
        n.translation = m.translation
        b.matrix = n
        bpy.context.view_layer.update()

    def fist(self, side, deg=62):
        """Zaciska palce (kości palców zginają się wokół swojej osi X)."""
        for b in self.arm.pose.bones:
            n = b.name.split(":")[-1]
            if n.startswith(side + "Hand") and n != side + "Hand" and n[-1] in "123" and "Thumb" not in n:
                b.matrix_basis = b.matrix_basis @ Matrix.Rotation(math.radians(deg), 4, "X")
        bpy.context.view_layer.update()

    def sit(self, seat, spread=0.18, knee=0.0, shin=(-0.16, -1.0)):
        """Siada: uda przed siebie, łydki w dół (shin = y, z), biodra na wysokości `seat`."""
        for s, x in (("Left", 1), ("Right", -1)):
            self.limb(s, (x * spread, -1, knee), (x * spread * 0.3, *shin), (x * 0.2, -1, -0.25 - shin[0] * 0.3), leg=True)
        hips = self.at("Hips").z - self.root.location.z
        self.root.location.z += seat - hips - self.root.location.z + 0.10 * self.root.scale.x
        bpy.context.view_layer.update()

    def at(self, name, tail=False):
        b = self.bone(name)
        return self.arm.matrix_world @ (b.tail if tail else b.head)

    def crest(self):
        """Czubek głowy (siatka po ustawieniu pozy)."""
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        p = [o.matrix_world @ v.co for o in self.skin for v in o.evaluated_get(dg).data.vertices]
        z = max(q.z for q in p)
        near = [q for q in p if q.z > z - 0.10]
        return Vector((sum(q.x for q in near) / len(near), sum(q.y for q in near) / len(near), z))

    def drop(self, keep):
        """Zostawia tylko te wierzchołki, dla których keep(nazwa najcięższej kości) (np. garnitur bez głowy)."""
        for o in self.skin:
            names = [g.name.split(":")[-1] for g in o.vertex_groups]
            bad = {v.index for v in o.data.vertices if v.groups and not keep(names[max(v.groups, key=lambda g: g.weight).group])}
            b = bmesh.new()
            b.from_mesh(o.data)
            b.verts.ensure_lookup_table()
            bmesh.ops.delete(b, geom=[b.verts[i] for i in bad], context="VERTS")
            b.to_mesh(o.data)
            b.free()


def thing(path, at=(0, 0, 0), turn=(0, 0, 0), size=None, scale=1.0):
    """Model z gry: środek spodu w `at`, obrót w stopniach, size = największy wymiar [m]."""
    full = f"nowe_assety/{path[4:]}.glb" if path.startswith("NEW/") else f"assets/models/{path}.glb"
    new = glb(full)
    bpy.context.view_layer.update()
    ms = [o for o in new if o.type == "MESH"]
    lo, hi = bounds(ms)
    k = size / max(hi - lo) if size else scale
    piv = ms[0]
    while piv.parent:
        piv = piv.parent
    r = Matrix.Rotation(math.radians(turn[2]), 4, "Z") @ Matrix.Rotation(math.radians(turn[1]), 4, "Y") @ Matrix.Rotation(math.radians(turn[0]), 4, "X")
    piv.matrix_world = Matrix.Translation(at) @ r @ Matrix.Scale(k, 4) @ Matrix.Translation((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z))
    bpy.context.view_layer.update()
    return ms


def bounds(ms):
    p = [o.matrix_world @ Vector(v) for o in ms for v in o.bound_box]
    return Vector([min(q[k] for q in p) for k in range(3)]), Vector([max(q[k] for q in p) for k in range(3)])


def car(path, paint, at=(0, 0, 0), yaw=0.0, scale=1.0):
    """Auto z gry (siatka z kolorami w UV) z lakierem `paint`."""
    ms = thing(path, at, (0, 0, yaw), scale=scale)
    mats = {}
    for i, (r_, g, b, rough) in enumerate(SLOTS):
        c = [int(paint[k:k + 2], 16) * (1 if i == 0 else 0.6) for k in (1, 3, 5)] if i in (0, 1) else [r_ * 255, g * 255, b * 255]
        mats[i] = mat("auto%d" % i, rough=max(rough, 0.16), metal=0.85 if i in (4, 20) else 0.0, coat=0.7 if i == 0 else 0.0)
        mats[i].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = lin(c)
    for o in ms:
        me = o.data
        if not me.uv_layers:
            continue
        uv = me.uv_layers[0].data
        slots = [min(max(int(uv[p.loop_start].uv.x * 36), 0), 35) for p in me.polygons]
        me.materials.clear()
        used = sorted(set(slots))
        for i in used:
            me.materials.append(mats[i])
        me.polygons.foreach_set("material_index", [used.index(i) for i in slots])
    return ms


def ball(at, r, material, squash=1.0):
    """Kula; wszystkie z tego samego materiału to kopie jednej siatki, więc setki robią się od razu."""
    me = bpy.data.meshes.get("kula_" + material.name)
    if me is None:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, segments=48, ring_count=24)
        o = bpy.context.object
        me = o.data
        bpy.data.objects.remove(o)
        me.name = "kula_" + material.name
        me.materials.append(material)
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    o = bpy.data.objects.new("kula", me)
    bpy.context.scene.collection.objects.link(o)
    o.location, o.scale = at, (r, r, r * squash)
    return o


def shine(name, color, power):
    """Świecący materiał."""
    m = mat(name, color, 0.5)
    e = m.node_tree.nodes["Principled BSDF"]
    e.inputs["Emission Color"].default_value = lin(color)
    e.inputs["Emission Strength"].default_value = power
    return m


def lamps(mid, key=1.0, warm="#ffe7c8", rim="#cfe0ff", rim_power=1.0, fill="#ffd2a0", r=2.4, side=-1):
    """Studio: duża lampa z przodu z boku, słabsza z drugiej strony i mocna z tyłu, żeby odciąć postać od tła."""
    mid = Vector(mid)
    light(mid + Vector((side * 1.0, -1.7, 1.3)) * r, 1.3 * r, 62 * r * r * key, warm, to=mid)
    light(mid + Vector((-side * 1.6, -1.0, 0.2)) * r, 1.5 * r, 16 * r * r * key, fill, to=mid)
    light(mid + Vector((-side * 1.0, 1.4, 1.1)) * r, 0.8 * r, 95 * r * r * rim_power, rim, to=mid)
    light(mid + Vector((side * 1.3, 1.3, 0.7)) * r, 0.7 * r, 50 * r * r * rim_power, rim, to=mid)


def photo(name, w, h, eye, to, fov=30, roll=0.0):
    """Zdjęcie w perspektywie na przezroczystym tle."""
    sc = bpy.context.scene
    for m in bpy.data.materials:
        for n in m.node_tree.nodes if m.node_tree else []:
            if n.type == "BSDF_PRINCIPLED" and any(l.from_node.type == "TEX_IMAGE" for l in n.inputs["Base Color"].links) and not n.inputs["Emission Strength"].default_value:
                for k in ("Roughness", "Normal", "Metallic"):
                    for l in list(n.inputs[k].links):
                        m.node_tree.links.remove(l)
                n.inputs["Roughness"].default_value = 0.5
                n.inputs["Metallic"].default_value = 0.0
    for o in sc.objects:
        if o.type == "MESH" and any(x.type == "ARMATURE" for x in o.modifiers):
            o.modifiers.new("zszyj", "WELD").merge_threshold = 0.0008
            d = o.modifiers.new("gesciej", "SUBSURF")
            d.levels = d.render_levels = 1
    cam = bpy.data.cameras.new("c")
    cam.sensor_fit = "HORIZONTAL"
    cam.angle = math.radians(fov)
    o = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(o)
    o.location = eye
    o.rotation_euler = ((Vector(to) - Vector(eye)).to_track_quat("-Z", "Y") @ Matrix.Rotation(math.radians(roll), 3, "Z").to_quaternion()).to_euler()
    sc.camera = o
    k = float(os.environ.get("SKALA", 1))                  # próbne zdjęcia: SKALA=0.4
    sc.cycles.samples = max(16, int(sc.cycles.samples * k))
    sc.render.resolution_x, sc.render.resolution_y = round(w * k), round(h * k)
    sc.render.image_settings.color_depth = "8"
    path = os.path.join(TMP, f"billboard_{os.getpid()}.png")
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    im = Image.open(path).convert("RGBA")
    im.load()
    os.remove(path)
    if k != 1:
        im = im.resize((w, h), Image.BICUBIC)
    os.makedirs(CUT, exist_ok=True)
    im.save(os.path.join(CUT, name + ".webp"), quality=90, method=6)
    print(name, im.size, flush=True)


def stage(samples=72, sky=0.75):
    sc = fresh(samples)
    nt = sc.world.node_tree
    nt.links.new(next(n for n in nt.nodes if n.type == "SEPXYZ").outputs["Z"], next(n for n in nt.nodes if n.type == "MATH").inputs[0])
    nt.nodes["Background"].inputs[1].default_value = sky
    return sc


# --- Rekwizyty -------------------------------------------------------------------------------------

def crown(at, r=0.17, tilt=(0, 0, 0)):
    """Złota korona z kulkami i czerwonym środkiem."""
    gold, red, gem = mat("zloto", "#f2b233", 0.18, 1.0), mat("aksamit", "#a3123a", 0.8), mat("kamien", "#e2264d", 0.08, coat=1.0)
    parts = [lathe("obrecz", [(r * 1.0, 0), (r * 1.06, 0.01), (r * 1.06, 0.07), (r * 1.0, 0.08), (r * 0.96, 0.05)], gold, 80)]
    n, verts, faces = 80, [], []
    for i in range(n):
        a = i * math.tau / n
        k = abs(((i / n * 7) % 1) - 0.5) * 2
        top = 0.08 + 0.17 * k ** 1.3
        for z, rr in ((0.06, r * 1.02), (top, r * (1.02 + 0.22 * top))):
            verts.append((rr * math.cos(a), rr * math.sin(a), z))
    faces = [(2 * i, 2 * ((i + 1) % n), 2 * ((i + 1) % n) + 1, 2 * i + 1) for i in range(n)]
    z = mesh("zeby", verts, faces, gold, True)
    z.modifiers.new("g", "SOLIDIFY").thickness = 0.012
    parts.append(z)
    for i in range(7):
        a = i * math.tau / 7
        parts.append(ball((r * 1.08 * math.cos(a), r * 1.08 * math.sin(a), 0.262), 0.022, gold))
        a += math.pi / 7
        parts.append(ball((r * 1.07 * math.cos(a), r * 1.07 * math.sin(a), 0.045), 0.017, gem))
    parts.append(ball((0, 0, 0.05), r * 0.94, red, 0.75))
    bpy.context.view_layer.update()
    t = Matrix.Translation(at) @ Matrix.Rotation(math.radians(tilt[2]), 4, "Z") @ Matrix.Rotation(math.radians(tilt[1]), 4, "Y") @ Matrix.Rotation(math.radians(tilt[0]), 4, "X")
    for o in parts:
        o.matrix_world = t @ o.matrix_world
    return parts


def picture(w, h, draw):
    """Etykieta: obraz PIL rysowany funkcją draw(ImageDraw, obraz)."""
    im = Image.new("RGB", (w, h))
    draw(ImageDraw.Draw(im), im)
    return im


def face(name):
    for d, n in (("tools/textures/fonts", name), ("assets/ui/fonts", name)):
        p = os.path.join(ROOT, d, n + ".ttf")
        if os.path.exists(p):
            return p


def centered(d, text, font_name, size, xy, fill, stroke=0, ink=None):
    d.text(xy, text, font=ImageFont.truetype(face(font_name), size), fill=fill, anchor="mm", stroke_width=stroke, stroke_fill=ink)


def tin(label, at, h=0.9, tilt=(0, 0, 0), drops=0, seed=3):
    """Puszka napoju z etykietą (obraz owinięty wokół), wieczkiem i kroplami rosy."""
    r_, alu = h * 0.27, mat("alu_puszki", "#dfe5ea", 0.18, 1.0)
    skin = mat("etykieta_puszki", rough=0.24, metal=0.35, coat=0.8, image=label)
    parts = [grid("bok", 1, 1, 128, 2, lambda u, v, x, y: (r_ * math.sin((u - 0.5) * math.tau), -r_ * math.cos((u - 0.5) * math.tau), h * (0.09 + 0.80 * v)), skin),
             lathe("gora", [(r_, h * 0.89), (r_ * 0.98, h * 0.91), (r_ * 0.86, h * 0.965), (r_ * 0.86, h * 0.985), (r_ * 0.82, h * 0.985), (r_ * 0.80, h * 0.965), (0, h * 0.965)], alu, 96),
             lathe("dol", [(0, h * 0.03), (r_ * 0.72, h * 0.03), (r_ * 0.76, h * 0.0), (r_ * 0.82, h * 0.02), (r_, h * 0.09)], alu, 96)]
    rng = np.random.default_rng(seed)
    wet = mat("rosa", "#ffffff", 0.02, coat=1.0)
    e = wet.node_tree.nodes["Principled BSDF"]
    e.inputs["Transmission Weight"].default_value = 1.0
    e.inputs["IOR"].default_value = 1.33
    for _ in range(drops):
        a, z, q = rng.uniform(-1.5, 1.5), rng.uniform(0.12, 0.86), rng.uniform(0.008, 0.026) * h
        b = ball((r_ * math.sin(a), -r_ * math.cos(a), h * z), q, wet, 1.35)
        parts.append(b)
    bpy.context.view_layer.update()
    t = Matrix.Translation(at) @ Matrix.Rotation(math.radians(tilt[2]), 4, "Z") @ Matrix.Rotation(math.radians(tilt[1]), 4, "Y") @ Matrix.Rotation(math.radians(tilt[0]), 4, "X")
    for o in parts:
        o.matrix_world = t @ o.matrix_world
    return parts


def flame(at, h=1.0, seed=0):
    """Płomień: skręcona kropla, od żółtego środka do czerwonego czubka."""
    m = bpy.data.materials.new("ogien")
    m.use_nodes = True
    nt = m.node_tree
    e, out = nt.nodes.new("ShaderNodeEmission"), nt.nodes["Material Output"]
    co, sep, ramp = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(co.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], e.inputs[0])
    nt.links.new(e.outputs[0], out.inputs[0])
    c = ramp.color_ramp.elements
    c[0].color, c[0].position = lin("#ffe98a"), 0.05
    c[1].color, c[1].position = lin("#e8330c"), 0.95
    k = c.new(0.45)
    k.color = lin("#ff9a1f")
    e.inputs[1].default_value = 1.35
    rng = np.random.default_rng(seed)
    for i in range(5):
        x, y, q = (0, 0, 1.0) if i == 0 else (rng.uniform(-0.24, 0.24) * h, rng.uniform(-0.16, 0.10) * h, rng.uniform(0.42, 0.78))
        hh, bend, ph = h * q, rng.uniform(0.05, 0.10) * h * q, rng.uniform(0, 6)
        prof = [(math.sin(math.pi * min(t ** 0.62, 1)) ** 0.9 * 0.20 * hh, t) for t in np.linspace(0, 1, 22)]
        verts = [(x + r_ * math.cos(j * math.tau / 28) + bend * math.sin(t * 5 + ph) * t, y + r_ * math.sin(j * math.tau / 28), t * hh) for r_, t in prof for j in range(28)]
        o = mesh("ogien", verts, [(a * 28 + j, a * 28 + (j + 1) % 28, (a + 1) * 28 + (j + 1) % 28, (a + 1) * 28 + j) for a in range(21) for j in range(28)], m, True)
        o.location = at


def box(x0, x1, y0, y1, z0, z1, m, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
    o = bpy.context.object
    o.scale = (x1 - x0, y1 - y0, z1 - z0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments = bevel, 3
    o.data.materials.append(m)
    return o


def hat(at, r=0.23, tilt=(0, 0, 0)):
    """Kowbojski kapelusz."""
    felt, band = mat("filc", "#a9713a", 0.85), mat("tasma_kap", "#4a2412", 0.6)
    n, k, verts = 72, 7, []
    prof = [(0.02, 0.170), (0.36, 0.190), (0.47, 0.150), (0.55, 0.0), (0.60, -0.012), (0.85, -0.004), (1.0, 0.012)]
    for a_, z in prof:
        for i in range(n):
            t = i * math.tau / n
            x, y = math.cos(t), math.sin(t)
            lift = 0.085 * max(0, a_ - 0.55) / 0.45 * abs(x) ** 2.0
            dent = -0.05 * (1 - min(a_ / 0.45, 1)) if a_ < 0.45 else 0
            verts.append((x * a_ * r * 1.9 * (0.94 if a_ > 0.6 else 1), y * a_ * r * 1.9 * 1.08, z * 1.25 + lift + dent))
    o = mesh("kapelusz", verts, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k - 1) for i in range(n)], felt, True)
    o.modifiers.new("g", "SOLIDIFY").thickness = 0.012
    s_ = o.modifiers.new("s", "SUBSURF")
    s_.levels = s_.render_levels = 2
    b = lathe("tasma", [(r * 1.045, 0.012), (r * 1.055, 0.02), (r * 1.045, 0.055), (r * 1.03, 0.06)], band, 72)
    b.scale.y = 1.08
    bpy.context.view_layer.update()
    t = Matrix.Translation(at) @ Matrix.Rotation(math.radians(tilt[2]), 4, "Z") @ Matrix.Rotation(math.radians(tilt[1]), 4, "Y") @ Matrix.Rotation(math.radians(tilt[0]), 4, "X")
    for q in (o, b):
        q.matrix_world = t @ q.matrix_world


def ring(at, R, r, m, tilt=0.0):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=96, minor_segments=20, location=at, rotation=(math.radians(tilt), 0, 0))
    o = bpy.context.object
    o.data.materials.append(m)
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    return o


def coin(at, r=0.5, turn=(0, 0, 0)):
    """Couchcoin: moneta z kanapą (następne to kopie pierwszej, więc stos monet robi się szybko)."""
    t = Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn[2]), 4, "Z") @ Matrix.Rotation(math.radians(turn[1]), 4, "Y") @ Matrix.Rotation(math.radians(90 + turn[0]), 4, "X") @ Matrix.Scale(r, 4)
    first = [o for o in bpy.data.objects if o.name.startswith("couchcoin_")]
    if first:
        for o in first:
            c = o.copy()
            c.name = "kopia"
            bpy.context.scene.collection.objects.link(c)
            c.matrix_world = t @ Matrix([list(o["miejsce"])[i * 4:i * 4 + 4] for i in range(4)])
        return
    gold, dark = mat("moneta", "#f6bd3a", 0.20, 1.0), mat("moneta_tlo", "#d98f1c", 0.32, 1.0)
    parts = [lathe("rant", [(0.84, 0.05), (0.88, 0.075), (0.97, 0.075), (1.0, 0.05), (1.0, -0.05), (0.97, -0.075), (0, -0.075)], gold, 96), lathe("pole", [(0, 0.05), (0.85, 0.05)], dark, 128)]
    for pts, z in ((rounded(1.16, 0.42, 0.12), 0.085), (rounded(1.02, 0.20, 0.06), 0.105), (rounded(0.22, 0.44, 0.09), 0.12), (rounded(0.22, 0.44, 0.09), 0.12)):
        parts.append(slab("znak", pts, 0.06, gold, 0.018, z=z))
    parts[2].location.y, parts[3].location.y = 0.12, -0.10
    parts[4].location.x, parts[4].location.y, parts[5].location.x, parts[5].location.y = -0.55, -0.06, 0.55, -0.06
    for x in (-0.48, 0.48):
        parts.append(slab("noga", rounded(0.09, 0.14, 0.03), 0.05, gold, 0.012, z=0.09))
        parts[-1].location.x, parts[-1].location.y = x, -0.33
    bpy.context.view_layer.update()
    for i, o in enumerate(parts):
        o["miejsce"] = [v for row in o.matrix_world for v in row]
        o.name = "couchcoin_%d" % i
        o.matrix_world = t @ o.matrix_world


# --- Sceny -----------------------------------------------------------------------------------------

def s_ekipa():
    """Dwóch tragarzy niesie kanapę, a na niej siedzi klientka."""
    stage()
    for x, yaw in ((-1.42, 62), (1.42, -62)):
        a = Actor("worker", "Walking", 0.15 if x < 0 else 0.65, (x, 0, 0), yaw)
        for s in ("Left", "Right"):
            q = 1 if s == "Left" else -1
            a.limb(s, (q * 0.25, -0.75, -0.62), (-q * 0.05, -1, 0.10), (0, -1, 0.25))
        a.turn("Head", z=-yaw * 0.55)
    thing("NEW/sofa_brown", (0, 0, 0.58), (0, 3, 0), size=2.05)
    b = Actor("babcia", "Idle_3", 0.3, (0.05, -0.30, 0), 0)
    b.sit(0.94, 0.1, 0.05, (-0.75, -0.65))
    for s, q in (("Left", 1), ("Right", -1)):
        b.limb(s, (q * 0.30, -0.25, -0.85), (-q * 0.45, -0.85, -0.10), (-q * 0.6, -0.7, -0.2))
    lamps((0, 0, 1.1), 1.0, r=2.8)
    photo("ekipa", 1500, 1060, (0, -7.4, 1.25), (0, 0, 1.24), 31)


def s_sofaking():
    """Król wyprzedaży na kanapie."""
    stage()
    thing("meble/sofa_chesterfield", (0, 0.1, 0), (0, 0, 0))
    a = Actor("mafiozo", "Idle_3", 0.3, (0, -0.12, 0), 0)
    a.sit(0.50, 0.30)
    a.limb("Left", (0.80, -0.20, -0.45), (0.75, -0.45, 0.50), (0.45, -0.35, 0.85))
    a.limb("Right", (-0.80, -0.20, -0.45), (-0.75, -0.45, 0.50), (-0.45, -0.35, 0.85))
    top = a.crest()
    crown((top.x, top.y, top.z - 0.075), 0.17, (-4, 7, 0))
    lamps((0, 0, 0.9), 1.1, r=2.4)
    photo("sofaking", 1200, 980, (0, -6.0, 1.15), (0, 0, 0.93), 27)


def s_dom():
    """Noc, trawnik, kanapa, facet i jego nowe życie. W oknie domu tańczą ona i trener."""
    stage(80, 0.10)
    grid("trawa", 60, 60, 1, 1, lambda u, v, x, y: (x, y, 0), mat("trawa", "#3f7040", 0.95, spec=0.1))
    wall, trim, roof, glow = mat("siding", "#dcd3c0", 0.8), mat("listwy", "#f7f2e6", 0.6), mat("dach", "#7a3527", 0.85), shine("okno", "#ffc061", 2.2)
    X, Y = 3.1, 6.5
    for x0, x1, z0, z1 in ((-4.2, -2.6, 0, 3.0), (-1.4, -0.9, 0, 3.0), (-2.6, -1.4, 2.2, 3.0), (-0.9, 2.5, 0, 0.62), (-0.9, 2.5, 2.35, 3.0), (2.5, 4.2, 0, 3.0)):
        box(X + x0, X + x1, Y, Y + 0.15, z0, z1, wall)
    for i in range(14):                                        # deski
        box(X - 4.2, X - 2.7, Y - 0.02, Y, i * 0.215, i * 0.215 + 0.02, trim)
        box(X + 2.6, X + 4.2, Y - 0.02, Y, i * 0.215, i * 0.215 + 0.02, trim)
    box(X - 2.6, X - 1.4, Y + 0.08, Y + 0.15, 0, 2.2, mat("drzwi", "#8c2f24", 0.5))
    box(X - 2.3, X - 1.7, Y + 0.05, Y + 0.09, 1.45, 1.95, glow)
    for z in (0.62, 2.35):
        box(X - 1.0, X + 2.6, Y - 0.08, Y + 0.02, z - 0.05, z + 0.05, trim)
    for x in (-0.9, 0.8, 2.5):
        box(X + x - 0.05, X + x + 0.05, Y - 0.08, Y + 0.02, 0.62, 2.35, trim)
    box(X - 1.2, X + 9.0, Y + 1.9, Y + 2.0, 0, 3.0, glow)
    box(X - 1.25, X - 1.15, Y + 0.15, Y + 2.0, 0, 3.0, wall)
    box(X - 1.2, X + 9.0, Y + 0.15, Y + 2.0, -0.02, 0.27, mat("podloga", "#7a4e2c", 0.7))
    box(X - 1.2, X + 9.0, Y + 0.15, Y + 2.0, 2.98, 3.0, wall)
    mesh("szczyt", [(X - 4.2, Y, 3.0), (X + 4.2, Y, 3.0), (X, Y, 5.4)], [(0, 1, 2)], wall)
    for sx in (-1, 1):
        o = mesh("polac", [(X + sx * 4.8, Y - 0.6, 2.72), (X, Y - 0.6, 5.55), (X, Y + 5, 5.55), (X + sx * 4.8, Y + 5, 2.72)], [(0, 1, 2, 3)], roof)
        o.modifiers.new("g", "SOLIDIFY").thickness = 0.18
    box(X - 0.55, X + 0.55, Y - 0.06, Y + 0.05, 3.55, 4.45, trim)
    box(X - 0.46, X + 0.46, Y - 0.09, Y, 3.64, 4.36, glow)
    k = Actor("kark", "Idle_3", 0.3, (X + 1.35, Y + 0.95, 0.28), -70)
    k.limb("Left", (0.3, -0.8, 0.1), (-0.2, -1, 0.2))
    k.limb("Right", (-0.3, -0.8, 0.1), (0.2, -1, 0.2))
    w = Actor("influ", "Talk_with_Hands_Open", 0.35, (X + 0.35, Y + 0.95, 0.28), 75)
    w.limb("Right", (-0.3, -0.8, 0.5), (0.1, -0.7, 0.8))
    thing("meble/sofa_pastelowa", (0, 0, 0), (0, 0, 10))
    a = Actor("nerd", "Idle_3", 0.3, (-0.30, -0.22, 0), 10)
    a.sit(0.46, 0.14)
    a.limb("Left", (0.30, -0.35, -0.8), (-0.40, -1, 0.05), (-0.5, -1, -0.2))
    a.limb("Right", (-0.30, -0.35, -0.8), (0.40, -1, 0.05), (0.5, -1, -0.2))
    a.turn("Head", x=10)
    thing("meble/lampa_stojaca", (-1.45, 0.30, 0))
    thing("NEW/box_taped", (1.50, -0.35, 0), (0, 0, 24), size=0.62)
    thing("NEW/plant_monstera", (1.50, -0.35, 0.55), (0, 0, 24), size=0.7)
    light((-1.45, -0.25, 1.30), 0.35, 26, "#ffb765", to=(-0.3, -0.5, 0.6))
    light((-4.5, -6, 4.5), 3.0, 330, "#86a6ff", to=(0, 0, 0.7))
    light((3.5, 3.0, 4.5), 2.0, 260, "#a9c0ff", to=(0.2, 0, 0.8))
    light((-3, -4, 8), 6.0, 420, "#6f8fe0", to=(X, Y, 2.5))
    photo("dom", 2048, 880, (-3.0, -8.6, 1.55), (-1.05, 0, 1.62), 38)


def s_moist():
    """Trener z puszką większą niż jego wątpliwości."""
    def label(d, im):
        im.paste(Image.fromarray(np.dstack([np.linspace(a, b, 700)[:, None].repeat(1400, 1) for a, b in ((20, 4), (196, 104), (190, 128))]).astype("u1")))
        for x in (-350, 350, 1050):
            centered(d, "MOIST", "Bangers-Regular", 250, (x + 350, 300), "#ffffff", 16, "#063f4a")
            centered(d, "EXTRA DAMP", "BebasNeue-Regular", 90, (x + 350, 470), "#d8ff4a")
            centered(d, "NOW WITH LIQUID", "BebasNeue-Regular", 56, (x + 350, 556), "#bff4ee")
    stage()
    a = Actor("kark", "Idle_3", 0.3, (0, 0, 0), 8)
    a.limb("Left", (0.95, -0.05, 0.05), (-0.10, -0.10, 1.0), (-0.5, -0.2, 0.7))
    a.fist("Left")
    a.limb("Right", (-0.62, -0.45, -0.55), (-0.30, -0.95, 0.12), (-0.25, -1, 0.05))
    h = a.at("RightHand")
    tin(picture(1400, 700, label), (h.x - 0.20, h.y - 0.20, h.z - 0.20), 1.02, (-6, -9, 6), 90)
    lamps((0, 0, 1.0), 1.05, rim="#a8fff4", rim_power=1.5, r=2.5)
    photo("moist", 1200, 1000, (0, -6.2, 0.95), (-0.10, 0, 0.98), 25)


def s_grzech():
    """Pokutnik z neonową aureolą i telefonem jak modlitewnik."""
    stage(80, 0.35)
    a = Actor("diler", "Idle_3", 0.3, (0, 0, 0), 0)
    for s, q in (("Left", 1), ("Right", -1)):
        a.limb(s, (q * 0.45, -0.30, -0.95), (-q * 0.55, -0.90, 0.12), (-q * 0.25, -0.60, 0.6))
    a.turn("Head", x=12)
    mid = (a.at("LeftHand") + a.at("RightHand")) / 2
    top = a.crest()
    ring((top.x, top.y + 0.05, top.z + 0.16), 0.27, 0.022, shine("neon", "#ffd84a", 9.0), 14)
    glass = mat("telefon", "#17131f", 0.25, coat=1.0)
    # telefon trzymany przed piersią, plecami do widza: aparaty i krzyżyk na etui
    case = [puff("telefon", (0.22, 0.034, 0.40), (0, 0, 0), glass, 0.35), puff("aparat", (0.085, 0.02, 0.085), (-0.052, -0.022, 0.135), mat("wyspa", "#2b2438", 0.3, coat=1.0), 0.35)]
    gold = mat("krzyzyk", "#ffcf4a", 0.25, 0.8)
    case += [puff("k1", (0.026, 0.012, 0.15), (0, -0.020, -0.03), gold, 0.3), puff("k2", (0.095, 0.012, 0.026), (0, -0.020, 0.0), gold, 0.3)]
    for q, z in ((-0.066, 0.150), (-0.036, 0.150), (-0.051, 0.118)):
        o = lathe("oko", [(0, 0.012), (0.009, 0.012), (0.0125, 0.0)], mat("szkielko", "#0b0a10", 0.05, coat=1.0), 24)
        o.location, o.rotation_euler = (q, -0.030, z), (math.radians(90), 0, 0)
        case.append(o)
    bpy.context.view_layer.update()
    hold = Matrix.Translation((mid.x, mid.y - 0.085, mid.z + 0.07)) @ Matrix.Rotation(math.radians(-20), 4, "X")
    for o in case:
        o.matrix_world = hold @ o.matrix_world
    light((mid.x, mid.y - 0.30, mid.z + 0.22), 0.30, 3.2, "#8fe9ff", to=(top.x, top.y - 0.05, top.z - 0.35))
    light((0, -2.0, 0.2), 0.8, 26, "#c06bff", to=(0, 0, 1.0))
    lamps((0, 0, 1.0), 0.55, warm="#e6c8ff", rim="#ff58c8", rim_power=1.6, fill="#7a5cff", r=2.4)
    photo("grzech", 900, 1000, (0, -5.4, 0.98), (0, 0, 1.12), 22)


def s_klitka():
    """Kawalerka: kuchnia, sypialnia i łazienka jednocześnie."""
    stage()
    wall, floor, side = mat("tapeta", "#e9d9a8", 0.9), mat("podloga", "#a87448", 0.7), mat("przekroj", "#fbf8f0", 0.6)
    w, d, h = 1.72, 1.05, 1.72
    box(-w / 2, w / 2, d / 2, d / 2 + 0.06, 0, h, wall)
    box(-w / 2 - 0.07, -w / 2, -d / 2, d / 2 + 0.06, -0.08, h + 0.08, side, 0.012)
    box(w / 2, w / 2 + 0.07, -d / 2, d / 2 + 0.06, -0.08, h + 0.08, side, 0.012)
    box(-w / 2, w / 2, -d / 2, d / 2 + 0.06, -0.08, 0, floor)
    box(-w / 2, w / 2, -d / 2, d / 2 + 0.06, h, h + 0.08, side, 0.012)
    strip = mat("paski", "#d9bf7e", 0.9)
    for i in range(9):
        box(-w / 2 + 0.05 + i * 0.195, -w / 2 + 0.12 + i * 0.195, d / 2 - 0.005, d / 2, 0, h, strip)
    thing("NEW/toilet", (-0.12, 0.22, 0), (0, 0, 0), size=0.74)
    a = Actor("czarnababa", "Idle_3", 0.3, (-0.12, 0.02, 0), 0, 0.92)
    a.sit(0.36, 0.16)
    a.limb("Left", (0.45, -0.35, -0.75), (0.35, -1, 0.15), (0.3, -1, 0.1))
    a.fist("Left", 50)
    a.limb("Right", (-0.35, -0.35, -0.8), (0.30, -0.95, 0.1), (0.4, -1, 0))
    h2 = a.at("LeftHandMiddle1") if a.bone("LeftHandMiddle1") else a.at("LeftHand")
    pan = mat("patelnia", "#26262b", 0.35, 0.6)
    lathe("patelnia", [(0, 0.0), (0.12, 0.0), (0.15, 0.045), (0.14, 0.045), (0.115, 0.012), (0, 0.012)], pan, 48).location = (h2.x + 0.24, h2.y - 0.13, h2.z - 0.03)
    rod((h2.x - 0.07, h2.y + 0.02, h2.z - 0.035), (h2.x + 0.13, h2.y - 0.08, h2.z + 0.005), 0.016, pan)
    ball((h2.x + 0.24, h2.y - 0.13, h2.z - 0.015), 0.085, mat("bialko", "#fdfaf0", 0.4), 0.18)
    ball((h2.x + 0.25, h2.y - 0.14, h2.z + 0.004), 0.034, mat("zoltko", "#ffb31a", 0.25, coat=0.8), 0.6)
    box(0.42, 0.85, 0.05, d / 2, 0.86, 0.90, floor)
    thing("meble/mikrofala_retro", (0.63, 0.28, 0.90), (0, 0, 0), size=0.42)
    thing("NEW/plant_cactus", (0.63, 0.25, 1.17), (0, 0, 0), size=0.26)
    thing("NEW/box_taped", (0.62, 0.20, 0), (0, 0, 12), size=0.44)
    thing("meble/lup_teddy", (0.62, 0.12, 0.42), (0, 0, -10), size=0.26)
    pipe = mat("rura", "#c9ced6", 0.2, 1.0)
    rod((-0.72, 0.40, 1.10), (-0.72, 0.40, 1.60), 0.018, pipe)
    rod((-0.72, 0.40, 1.58), (-0.58, 0.10, 1.60), 0.016, pipe)
    lathe("sluchawka", [(0, 0.03), (0.03, 0.03), (0.09, 0.0), (0, 0.0)], pipe, 40).location = (-0.57, 0.08, 1.55)
    rod((-w / 2, -0.32, 1.52), (w / 2, -0.32, 1.50), 0.006, mat("sznurek", "#f6f1e4", 0.8))
    for i, c in enumerate(("#d8402c", "#f3ead2", "#3f7fb8")):   # pranie
        box(0.05 + i * 0.24, 0.20 + i * 0.24, -0.325, -0.31, 1.24 + 0.03 * (i % 2), 1.51, mat("pranie%d" % i, c, 0.9), 0.006)
    light((-0.05, -0.1, 1.66), 0.25, 12, "#ffdca0", to=(-0.05, 0, 0.6))
    lamps((0, 0, 0.9), 0.95, rim_power=0.35, r=2.3)
    photo("klitka", 1000, 960, (-1.35, -5.4, 1.25), (0, 0, 0.84), 22)


def s_nikt():
    """Kandydat: garnitur, w którym nikogo nie ma."""
    stage()
    a = Actor("dziadek", "Idle_3", 0.3, (0, 0, 0), 0)
    a.limb("Right", (-0.80, -0.20, 0.35), (-0.25, -0.35, 0.9), (0, -0.1, 1))
    a.limb("Left", (0.78, 0.05, -0.62), (-0.62, -0.35, -0.70), (-0.6, -0.3, -0.7))
    a.drop(lambda n: n not in ("Head", "Neck", "HeadTop_End", "headfront", "head_end") and "Hand" not in n)
    for m in bpy.data.materials:
        for n in m.node_tree.nodes if m.node_tree else []:
            if n.type == "TEX_IMAGE" and n.outputs[0].links and any(l.to_socket.name == "Base Color" for l in n.outputs[0].links):
                bc = m.node_tree.nodes.new("ShaderNodeMix")       # czarny garnitur na granatowy
                bc.data_type, bc.blend_type = "RGBA", "ADD"
                bc.inputs[0].default_value = 1.0
                to = n.outputs[0].links[0].to_socket
                m.node_tree.links.new(n.outputs[0], bc.inputs[6])
                bc.inputs[7].default_value = lin("#1c2f66")
                m.node_tree.links.new(bc.outputs[2], to)
    chest = a.at("Spine2")
    red, white, gold = mat("krawat", "#c8202c", 0.45, coat=0.3), mat("rozeta", "#f7f5ee", 0.6), mat("guzik", "#f0c23c", 0.25, 0.8)
    for r_, m_, y in ((0.075, red, 0.0), (0.055, white, -0.010), (0.032, gold, -0.020)):
        o = lathe("rozeta", [(0, 0.02), (r_ * 0.9, 0.018), (r_, 0.0)], m_, 40)
        o.location, o.rotation_euler = (0.135, chest.y - 0.205 + y, chest.z + 0.07), (math.radians(90), 0, 0)
    lamps((0, 0, 1.0), 1.15, r=2.4)
    photo("nikt", 900, 1000, (0, -5.4, 1.02), (0, 0, 1.0), 22)


def s_areszt():
    """Ostatni klient, zdjęcie z aresztu. Korona też trafi do depozytu."""
    def board(d, im):
        d.rectangle((0, 0, 900, 460), fill="#15161a")
        d.rectangle((14, 14, 886, 446), outline="#f1efe6", width=8)
        d.rectangle((150, 56, 750, 60), fill="#15161a")
        centered(d, "COUCH CITY PD", "SairaStencilOne-Regular", 46, (402, 92), "#f1efe6")
        centered(d, "SOFA KING", "SairaStencilOne-Regular", 128, (450, 262), "#f1efe6")
        centered(d, "0069-420   STAIN FRAUD", "SpecialElite-Regular", 54, (450, 376), "#f1efe6")
    stage()
    a = Actor("mafiozo", "Idle_3", 0.3, (0, 0, 0), 0)
    for s, q in (("Left", 1), ("Right", -1)):
        a.limb(s, (q * 0.70, -0.25, -0.90), (q * 0.10, -0.95, 0.10), (-q * 0.45, -0.6, 0.4))
    top = a.crest()
    crown((top.x + 0.03, top.y, top.z - 0.07), 0.165, (-4, 17, 0))
    p = (a.at("LeftHand") + a.at("RightHand")) / 2
    grid("tablica", 0.98, 0.50, 1, 1, lambda u, v, x, y: (x, p.y - 0.10 + 0.16 * (v - 0.5), p.z - 0.10 + y), mat("tablica", rough=0.5, image=picture(900, 460, board)))
    light((0.2, -3.4, 1.9), 0.5, 210, "#fff8ee", to=(0, 0, 1.3))
    light((0, -2, 3.5), 2.0, 40, "#dfe8ff", to=(0, 0, 1.2))
    photo("areszt", 760, 900, (0, -4.6, 1.25), (0, 0, 1.22), 17.5)


def s_pivot():
    """Film akcji: dwóch tragarzy, kanapa i wybuch."""
    stage(80, 0.25)
    a = Actor("worker", "RunFast", 0.20, (-0.62, 0, 0), 12)
    for s, q in (("Left", 1), ("Right", -1)):
        a.limb(s, (q * 0.42, -0.10, 0.90), (q * 0.05, 0.02, 1.0), (0, 0.4, 1))
    b = Actor("worker", "RunFast", 0.70, (0.78, 0.30, 0), -10)
    for s, q in (("Left", 1), ("Right", -1)):
        b.limb(s, (q * 0.42, -0.10, 0.90), (q * 0.05, 0.02, 1.0), (0, 0.4, 1))
    top_ = max((a if k else b).at(q + "Hand", True).z for k in (0, 1) for q in ("Left", "Right"))
    y_ = sum((a if k else b).at(q + "Hand").y for k in (0, 1) for q in ("Left", "Right")) / 4
    thing("NEW/sofa_brown", (0.08, y_, top_ - 0.10), (5, -4, 3), size=2.15)
    thing("NEW/box_taped", (1.75, -0.7, 0.35), (30, 25, 40), size=0.42)
    thing("meble/krzeslo_drewniane", (-1.7, 1.0, 1.15), (120, 30, 20), size=0.8)
    thing("NEW/tv_vintage", (1.85, -0.4, 1.65), (30, -25, -30), size=0.5)
    light((0, 3.2, 1.2), 2.6, 1500, "#ff7a1f", to=(0, 0, 1.3))
    light((-3.0, 1.6, 2.6), 1.6, 420, "#ffb24a", to=(-0.5, 0, 1.2))
    light((3.0, 1.6, 2.6), 1.6, 420, "#ff5a1f", to=(0.6, 0, 1.2))
    light((-2.2, -3.6, 1.0), 2.0, 170, "#6fc4d8", to=(0, 0, 1.1))
    light((2.4, -3.4, 2.6), 2.0, 80, "#ffd9a8", to=(0, 0, 1.1))
    photo("pivot", 1500, 1200, (0, -6.0, 0.35), (0, 0, 1.45), 38, 3)


def _bust(name, who, yaw, pose="Idle_3", t=0.3):
    stage()
    a = Actor(who, pose, t, (0, 0, 0), yaw)
    z = a.crest().z
    lamps((0, 0, z - 0.4), 1.0, r=1.8)
    photo(name, 640, 760, (0, -4.0, z - 0.36), (0, 0, z - 0.42), 16)


def s_twarz_a():
    _bust("twarz_a", "babcia", 8)


def s_twarz_b():
    _bust("twarz_b", "influ", -6)


def s_twarz_c():
    _bust("twarz_c", "zul", 6)


def s_wypadek():
    """Auto w ogniu i klient, któremu firma obiecała myśleć."""
    stage(80, 0.45)
    car("npc_cars/hatchback", "#3f8fd0", (0.75, 1.1, 0), -58, 1.05)
    for x, y, z, h, s in ((0.35, 0.75, 0.72, 1.15, 1), (0.95, 1.1, 0.95, 1.45, 2), (0.10, 0.45, 0.60, 0.75, 3), (1.6, 1.5, 0.80, 1.0, 5)):
        flame((x, y, z), h, s)
    a = Actor("ziomek", "Talk_with_Hands_Open", 0.36, (-0.95, -0.7, 0), 12)
    for s, q in (("Left", 1), ("Right", -1)):
        a.limb(s, (q * 0.55, -0.20, -0.75), (q * 0.75, -0.75, 0.25), (q * 0.6, -0.8, 0.35))
    light((0.9, 0.2, 2.0), 1.2, 170, "#ff7d1f", to=(-0.95, -0.7, 0.9))
    lamps((-0.2, 0, 0.9), 0.95, rim="#ffb36b", rim_power=0.7, r=2.7)
    photo("wypadek", 1300, 1000, (-0.3, -7.4, 1.35), (0.15, 0, 1.30), 28)


def s_boom():
    """Babcia w fotelu z wyrzutnią."""
    stage()
    thing("meble/fotel_uszak", (0, 0.12, 0), (0, 0, 0), size=1.24)
    a = Actor("babcia", "Idle_3", 0.3, (0, -0.10, 0), 0)
    a.sit(0.50, 0.14, 0, (-0.35, -0.95))
    a.limb("Right", (-0.60, -0.45, -0.60), (-0.20, -0.75, 0.75), (-0.1, -0.6, 0.8))
    a.limb("Left", (0.35, -0.55, -0.75), (-0.60, -0.80, 0.10), (-0.5, -0.7, 0.3))
    a.turn("Head", z=-6)
    r_ = a.at("RightArm")
    olive, dark, red, brass = mat("oliwka", "#5d6b34", 0.45, coat=0.2), mat("czern", "#22242a", 0.45, 0.4), mat("glowica", "#d8402c", 0.35, coat=0.5), mat("mosiadz", "#e0ae3c", 0.3, 0.9)
    parts = [lathe("rura", [(0.0, -0.70), (0.095, -0.70), (0.14, -0.72), (0.15, -0.66), (0.10, -0.54), (0.092, -0.5), (0.092, 0.52), (0.115, 0.54), (0.115, 0.60), (0.08, 0.60)], olive, 64),
             lathe("glowica", [(0.075, 0.56), (0.075, 0.66), (0.135, 0.76), (0.135, 0.82), (0.05, 1.02), (0.02, 1.06), (0, 1.06)], red, 64),
             lathe("pierscien", [(0.137, 0.75), (0.142, 0.76), (0.142, 0.79), (0.137, 0.80)], brass, 64)]
    for z in (-0.28, 0.20):
        parts.append(lathe("obejma", [(0.093, z), (0.104, z + 0.01), (0.104, z + 0.06), (0.093, z + 0.07)], dark, 64))
    parts += [puff("celownik", (0.05, 0.14, 0.13), (0, 0.15, 0.10), dark, 0.2), puff("uchwyt", (0.05, 0.20, 0.07), (0, -0.17, 0.02), dark, 0.3), puff("uchwyt2", (0.05, 0.18, 0.07), (0, -0.16, 0.34), dark, 0.3)]
    bpy.context.view_layer.update()
    t = Matrix.Translation((r_.x - 0.13, r_.y - 0.12, r_.z + 0.17)) @ Matrix.Rotation(math.radians(-38), 4, "Z") @ Matrix.Rotation(math.radians(80), 4, "X")
    for o in parts:
        o.matrix_world = t @ o.matrix_world
    lamps((0, 0, 0.85), 1.05, r=2.4)
    photo("boom", 1100, 1000, (0, -6.0, 1.05), (-0.12, 0, 0.84), 23)


def s_moneta():
    """Twarz kryptowaluty i jego moneta."""
    stage()
    coin((0.62, 0.35, 1.02), 1.02, (0, 0, -16))
    a = Actor("czarnygruby", "Idle_3", 0.3, (-0.85, -0.25, 0), 14)
    a.limb("Left", (0.75, -0.20, -0.20), (0.80, -0.45, 0.35), (0.7, -0.5, 0.4))
    a.limb("Right", (-0.55, -0.30, -0.75), (0.30, -0.85, 0.45), (0.5, -0.6, 0.5))
    rng = np.random.default_rng(5)
    for i in range(46):
        x, y = rng.uniform(-1.6, 1.8), rng.uniform(-0.9, 0.9)
        coin((x, y, 0.03 + 0.05 * rng.integers(0, 3)), rng.uniform(0.13, 0.17), (-90 + rng.uniform(-14, 14), rng.uniform(-14, 14), rng.uniform(0, 360)))
    for x, z, q in ((-1.55, 1.75, 30), (1.80, 1.95, -40), (-0.15, 2.05, 65)):
        coin((x, -0.3, z), 0.16, (20, q, q))
    lamps((0, 0, 1.0), 1.1, rim="#fff0c0", r=2.7)
    photo("moneta", 1500, 1000, (0, -7.0, 1.15), (0.05, 0, 1.04), 35)


def s_randka():
    """Para roku na kanapie w kształcie ust."""
    stage()
    thing("meble/kanapa_usta", (0, 0.1, 0), (0, 0, 0), size=2.25)
    a = Actor("zul", "Idle_3", 0.3, (-0.46, -0.16, 0), 14)
    a.sit(0.50, 0.24)
    a.limb("Left", (0.85, 0.05, 0.02), (0.95, -0.15, 0.10))
    a.limb("Right", (-0.40, -0.45, -0.75), (0.15, -0.95, 0.1))
    a.turn("Head", z=24)
    b = Actor("influ", "Idle_3", 0.3, (0.50, -0.18, 0), 14)
    b.sit(0.50, -0.02)
    b.limb("Left", (0.45, -0.40, -0.75), (-0.20, -0.75, 0.75), (0, -0.3, 1))
    b.limb("Right", (-0.30, -0.45, -0.80), (0.35, -0.95, 0.05))
    b.turn("Head", z=16, x=6)
    h = b.at("LeftHand")
    thing("meble/lup_phone", (h.x - 0.02, h.y - 0.09, h.z + 0.06), (72, 0, 14), size=0.30)
    lamps((0, 0, 0.9), 1.1, rim="#ffd0ec", r=2.4)
    photo("randka", 1200, 900, (0, -6.0, 1.05), (0, 0, 0.80), 26)


def s_earl():
    """Wielki Earl i ciężarówka, o którą nie pytamy."""
    stage()
    car("npc_cars/pickup", "#c8321f", (0.70, 0.7, 0), -50, 1.15)
    a = Actor("grubas", "Idle_3", 0.3, (-1.32, -0.55, 0), 10)
    a.limb("Left", (0.80, -0.25, -0.20), (0.85, -0.40, 0.35), (0.7, -0.3, 0.6))
    a.limb("Right", (-0.50, -0.05, -0.85), (0.55, -0.45, -0.35), (0.6, -0.3, -0.3))
    top = a.crest()
    hat((top.x, top.y + 0.01, top.z - 0.09), 0.17, (-5, -6, 0))
    lamps((-0.1, 0, 0.9), 1.1, r=2.9)
    photo("earl", 1450, 950, (-0.2, -7.6, 1.35), (0.10, 0, 0.98), 30)


def s_kasyno():
    """Złota kanapa na górze żetonów i monet."""
    stage()
    gold = mat("zloto", "#f4b431", 0.22, 1.0)
    for o in thing("meble/sofa_chesterfield", (0, 0.10, 0.16), (0, 0, -14)):
        o.data.materials.clear()
        o.data.materials.append(gold)
        s_ = o.modifiers.new("s", "SUBSURF")
        s_.levels = s_.render_levels = 1
    rng = np.random.default_rng(8)
    for i in range(150):
        q = rng.uniform(0, math.tau)
        k = rng.uniform(0, 1) ** 0.6
        x, y = 1.95 * k * math.cos(q), 1.05 * k * math.sin(q) - 0.25
        z = 0.30 * max(0, 1 - k ** 2.2) + rng.uniform(0, 0.05)
        coin((x, y, z), 0.13, (-90 + rng.uniform(-22, 22), rng.uniform(-22, 22), rng.uniform(0, 360)))
    for i, (x, y, c) in enumerate(((-1.35, -0.85, "a"), (-1.05, -0.95, "b"), (1.25, -0.9, "c"), (1.55, -0.75, "a"))):
        for k in range(3 + i % 3):
            thing("kasyno/zeton_" + c, (x + rng.uniform(-0.02, 0.02), y, 0.02 + k * 0.066), (0, 0, rng.uniform(0, 90)), size=0.30)
    for x, y, z, t in ((-0.62, -1.02, 0.16, (20, 15, 30)), (-0.28, -1.12, 0.12, (0, 0, 62))):
        thing("kasyno/kostka", (x, y, z), t, size=0.24)
    lamps((0, 0, 0.8), 1.2, rim="#ffd98a", rim_power=1.2, r=2.6)
    photo("kasyno", 1350, 850, (0, -6.6, 1.55), (0, 0, 0.50), 32)


def s_pigula():
    """Łąka, spokój, wielka kapsułka i dom, który się pali."""
    stage(80, 1.0)
    rng = np.random.default_rng(4)
    grid("laka", 60, 40, 60, 40, lambda u, v, x, y: (x, y + 14, 1.1 * max(0, (y + 14) / 14) ** 1.6 + 0.12 * math.sin(x * 0.6) * min(1, max(0, (y + 13) / 6))), mat("laka", "#7cc04a", 0.95, spec=0.1))
    stem = mat("lodyga", "#4d9a35", 0.9)
    colors = [mat("kwiat%d" % i, c, 0.7) for i, c in enumerate(("#ffffff", "#ffd23c", "#ff8fb8", "#c79bff"))]
    for i in range(150):
        x, y = rng.uniform(-5.5, 5.5), rng.uniform(-1.6, 5)
        if abs(x) < 1.6 and -0.7 < y < 0.6:
            continue
        z = 1.1 * max(0, y / 14) ** 1.6
        h = rng.uniform(0.10, 0.24)
        rod((x, y, z), (x, y, z + h), 0.008, stem, 8)
        ball((x, y, z + h), rng.uniform(0.035, 0.06), colors[i % 4], 0.6)
    thing("suburban/building-type-a", (4.6, 13, 0.95), (0, 0, 180), size=4.4)
    for x, y, z, h, s in ((3.7, 12.4, 2.4, 1.7, 1), (4.9, 12.6, 2.8, 2.1, 2), (5.8, 12.4, 2.2, 1.4, 4)):
        flame((x, y, z), h, s)
    a = Actor("chinczyk", "Talk_with_Hands_Open", 0.36, (-0.75, -0.1, 0), 10)
    for s, q in (("Left", 1), ("Right", -1)):
        a.limb(s, (q * 0.92, -0.10, 0.10), (q * 0.85, -0.30, 0.40), (q * 0.6, -0.3, 0.7))
    pink, white = mat("kapsulka", "#ff6fa3", 0.12, coat=1.0), mat("kapsulka2", "#fdfdfb", 0.12, coat=1.0)
    prof = [(0.36 * math.sin(t), -0.36 * math.cos(t)) for t in np.linspace(0, math.pi / 2, 16)]
    parts = [lathe("pol1", [(r_, z - 0.32) for r_, z in prof] + [(0.36, 0.0)], pink, 80), lathe("pol2", [(0.372, -0.02)] + [(0.372, 0.0)] + [(r_ * 1.033, -z + 0.32) for r_, z in reversed(prof)], white, 80)]
    bpy.context.view_layer.update()
    for o in parts:
        o.matrix_world = Matrix.Translation((0.85, 0.1, 0.72)) @ Matrix.Rotation(math.radians(24), 4, "Y") @ o.matrix_world
    s_ = light((-4, -5, 9), 3.0, 1500, "#fff1cf", to=(0, 0, 0.5))
    light((6, 4, 7), 4.0, 900, "#ffe6bf", to=(0, 2, 0.5))
    light((3, -5, 1.5), 3.0, 160, "#ffd9e4", to=(0, 0, 0.8))
    photo("pigula", 2048, 880, (-2.0, -8.6, 1.35), (-1.55, 0, 1.16), 44)


def s_bank():
    """Same kraty: świnka jest z aplikacji banku (assets/ui/bank/swinka_panika.png)."""
    stage()
    bars = mat("kraty", "#6d757f", 0.32, 0.95)
    for i in range(12):
        rod((-2.07 + i * 0.38, -1.0, -0.06), (-2.07 + i * 0.38, -1.0, 1.98), 0.035, bars)
    for z in (0.02, 1.86):
        box(-2.4, 2.4, -1.05, -0.95, z - 0.05, z + 0.05, bars, 0.02)
    lamps((0, 0, 0.8), 1.1, rim="#e8ffd8", r=2.3)
    photo("bank", 1200, 900, (0.2, -6.0, 1.05), (0, 0, 0.94), 30)


def s_noga():
    """Kanapa, która spadła z nieba, i turysta pod nią."""
    stage()
    Actor("chinczyk", "Stand_Up1", 0.02, (0, -0.42, 0.0), 0)
    thing("NEW/sofa_brown", (0.05, 0.45, 0.24), (3, -7, -8), size=2.25)
    for x, y, q in ((-1.25, -0.35, 20), (1.30, -0.2, -40), (0.95, -0.75, 70)):
        thing("NEW/box_open", (x * 1.05, y, 0), (0, 0, q), size=0.34)
    lamps((0, 0, 0.6), 1.1, r=2.5)
    photo("noga", 1350, 950, (0, -5.6, 2.0), (0, 0, 0.55), 30)


def s_cola():
    """Pierwszy łyk Regret Cola."""
    def label(d, im):
        d.rectangle((0, 0, 1400, 700), fill="#c01624")
        for x in (-350, 350, 1050):
            d.polygon([(x, 430), (x + 700, 300), (x + 700, 350), (x, 500)], fill="#ffffff")
            centered(d, "Regret", "Lobster-Regular", 210, (x + 340, 200), "#ffffff", 5, "#7a0a14")
            centered(d, "COLA", "BebasNeue-Regular", 120, (x + 350, 590), "#ffffff")
    stage()
    a = Actor("meksykanin", "Idle_3", 0.3, (-0.55, 0, 0), 8)
    a.limb("Left", (0.45, -0.55, -0.70), (-0.35, -0.70, 0.75), (-0.2, -0.4, 0.8))
    a.limb("Right", (-0.45, -0.10, -0.85), (0.60, -0.55, -0.10), (0.8, -0.3, 0))
    h = a.at("LeftHand")
    im = picture(1400, 700, label)
    tin(im, (h.x - 0.02, h.y - 0.10, h.z - 0.03), 0.25, (-10, -8, 0), 0)
    tin(im, (0.72, -0.1, 0), 1.72, (0, 5, 0), 150)
    lamps((0, 0, 0.95), 1.05, rim="#ffe0d0", rim_power=1.3, r=2.5)
    photo("cola", 1200, 1000, (0, -6.2, 1.0), (0.05, 0, 0.90), 25)


def _curve(x, *pts):
    """Gładka krzywa przez punkty [(x, y), ...]."""
    xs, ys = [q[0] for q in pts], [q[1] for q in pts]
    if x <= xs[0]:
        return ys[0]
    if x >= xs[-1]:
        return ys[-1]
    i = max(k for k in range(len(xs)) if xs[k] <= x)
    d = [(ys[min(k + 1, len(xs) - 1)] - ys[max(k - 1, 0)]) / (xs[min(k + 1, len(xs) - 1)] - xs[max(k - 1, 0)]) for k in (i, i + 1)]
    w = xs[i + 1] - xs[i]
    t = (x - xs[i]) / w
    return ys[i] * (2 * t ** 3 - 3 * t * t + 1) + d[0] * w * (t ** 3 - 2 * t * t + t) + ys[i + 1] * (3 * t * t - 2 * t ** 3) + d[1] * w * (t ** 3 - t * t)


def couch_logo(w=1200, h=600):
    """Znak Couchers: kanapa na pełnym gazie (maska L), ten sam co na butach ziomka."""
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((430, 120, 1090, 400), 80, fill=255)
    d.line((760, 120, 760, 300), fill=0, width=28)
    d.rounded_rectangle((350, 235, 520, 480), 70, fill=255)
    d.rounded_rectangle((1000, 235, 1170, 480), 70, fill=255)
    d.rounded_rectangle((470, 325, 1050, 480), 34, fill=255)
    d.line((520, 316, 1000, 316), fill=0, width=28)
    for x in (520, 760, 1000):
        d.line((x, 316, x, 470), fill=0, width=24)
    d.rounded_rectangle((410, 470, 470, 540), 14, fill=255)
    d.rounded_rectangle((1050, 470, 1110, 540), 14, fill=255)
    for y, x0 in ((200, 130), (320, 30), (440, 110)):
        d.rounded_rectangle((x0, y - 24, 300, y + 24), 24, fill=255)
    return im.transform(im.size, Image.AFFINE, (1, 0.16, -50, 0, 1, 0), Image.BICUBIC)


SHOE_L, SHOE_Z = 3.0, (0.34, 1.74)          # długość i zakres wysokości, na który rzutowany jest rysunek paneli


def _shoe_skin(flip):
    """Rysunek cholewki z boku: kolor i wypukłość (szwy, panele, dziurki)."""
    w, h = 3100, 1400

    def P(x, z):
        return x / SHOE_L * (w - 100) + 50, h - (z - SHOE_Z[0]) / (SHOE_Z[1] - SHOE_Z[0]) * h
    im, bump = Image.new("RGB", (w, h), "#fbf9f4"), Image.new("L", (w, h), 128)
    d, e = ImageDraw.Draw(im), ImageDraw.Draw(bump)
    red, dark = "#dc1f2c", "#16161a"

    def panel(pts, color, lift=170):
        q = [P(*v) for v in pts]
        d.polygon(q, fill=color)
        e.polygon(q, fill=lift)
        e.line(q + q[:1], fill=70, width=9, joint="curve")
        d.line(q + q[:1], fill="#8d1018" if color == red else "#c9c4b8", width=5, joint="curve")
        cx, cy = sum(v[0] for v in q) / len(q), sum(v[1] for v in q) / len(q)
        k = [((x - cx) * 0.965 + cx, (y - cy) * 0.93 + cy) for x, y in q]
        for (x0, y0), (x1, y1) in zip(k, k[1:] + k[:1]):                   # ścieg
            n = max(1, int(math.hypot(x1 - x0, y1 - y0) / 24))
            for i in range(n):
                a, b = i / n, (i + 0.55) / n
                seg = (x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, x0 + (x1 - x0) * b, y0 + (y1 - y0) * b)
                d.line(seg, fill="#ffffff" if color == red else "#b9b2a2", width=5)
                e.line(seg, fill=235, width=6)

    def bow(*pts, n=26):
        xs = np.linspace(pts[0][0], pts[-1][0], n)
        return [(x, _curve(x, *pts)) for x in xs]
    panel([(-0.1, 0.2)] + [(-0.1, 1.05)] + bow((0.0, 1.06), (0.35, 1.0), (0.66, 0.82), (0.86, 0.2)), red)                                    # zapiętek
    panel(bow((1.98, 0.2), (2.10, 0.62), (2.4, 0.80), (3.2, 0.76)) + [(3.2, 0.2)], red)                                                       # osłona palców
    panel(bow((1.02, 1.52), (1.30, 1.18), (1.62, 0.98), (2.02, 0.86), (2.30, 0.88)) + [(2.36, 1.02), (1.9, 1.34), (1.46, 1.80), (1.0, 1.80)], red)   # pas na dziurki
    d.rectangle((*P(-0.2, 1.74), *P(1.06, 1.36)), fill=dark)                                                                                 # kołnierz
    e.rectangle((*P(-0.2, 1.74), *P(1.06, 1.36)), fill=165)
    for i in range(5):                                                                                                                     # dziurki w nosku
        for k in range(3):
            x, y = P(2.36 + i * 0.075, 0.90 + k * 0.045)
            d.ellipse((x - 9, y - 9, x + 9, y + 9), fill="#b9b2a2")
            e.ellipse((x - 9, y - 9, x + 9, y + 9), fill=20)
    logo = couch_logo()
    if flip:
        logo = logo.transpose(Image.FLIP_LEFT_RIGHT).transpose(Image.FLIP_LEFT_RIGHT)
    k = 1.10 / SHOE_L * (w - 100) / logo.width
    logo = logo.resize((round(logo.width * k), round(logo.height * k)), Image.LANCZOS)
    x, y = P(1.31, 0.78)
    spot = (round(x - logo.width / 2), round(y - logo.height / 2))
    im.paste(Image.new("RGB", logo.size, dark), spot, logo)
    bump.paste(Image.new("L", logo.size, 200), spot, logo)
    return im, bump.filter(ImageFilter.GaussianBlur(2.2))


def shoe(at, turn, scale, flip=False):
    """Couchers: but od zera. Długość 3 (pięta x = 0, palce x = 3), podeszwa od z = 0; potem ustawiany jak każda rzecz."""
    n, m, base = 220, 34, 0.46
    red, white, dark, chrome = mat("but_guma", "#dc1f2c", 0.55, spec=0.35), mat("but_pianka", "#fbf9f4", 0.62), mat("but_wnetrze", "#1a1a1f", 0.9), mat("but_sprezyna", "#dfe3ea", 0.16, 1.0)

    def wide(x):
        return _curve(x, (0, 0.40), (0.5, 0.47), (1.2, 0.44), (2.1, 0.60), (2.6, 0.55), (3.0, 0.36))

    def spring(x):                                                          # nosek lekko w górę
        return 0.16 * max(0, (x - 2.1) / 0.9) ** 2
    ring_ = []                                                              # obrys stopy od pięty dookoła
    for i in range(n):
        a = i * math.tau / n
        c, s_ = math.cos(a), math.sin(a)
        x = 1.5 - 1.5 * math.copysign(abs(c) ** 0.72, c)
        edge = math.sqrt(max(0.0, 1 - abs((x - 1.5) / 1.5) ** 5))
        ring_.append((x, wide(x) * edge * (1 if s_ >= 0 else -1), s_))
    verts, uvs = [], []
    for j in range(m + 1):
        t = j / m
        for x, y, s_ in ring_:
            xr = x if x < 1.2 else 1.2 + (x - 1.2) * _curve(x, (1.2, 1.0), (2.2, 0.90), (3.0, 0.72))
            xr = xr + 0.12 * (1 - min(x / 0.5, 1)) ** 2
            gap = _curve(xr, (0.0, 0.0), (0.12, 0.16), (0.5, 0.29), (1.0, 0.27), (1.25, 0.20), (1.7, 0.13), (2.0, 0.08), (2.3, 0.0))
            top = _curve(xr, (0.1, 1.54), (0.55, 1.38), (1.0, 1.52), (1.3, 1.44), (1.7, 1.21), (2.1, 1.02), (2.5, 0.88))
            arch = _curve(x, (0.9, 0.0), (2.1, 1.0))
            th = t * math.pi / 2
            f = (1 - arch) * t ** 1.9 + arch * (1 - math.cos(th))
            g = (1 - arch) * (t * 0.86 + 0.14 * math.sin(th)) + arch * math.sin(th)
            side = math.copysign(1, s_) if abs(y) > 1e-6 else 0
            yy = y + (gap * side - y) * f
            swell = 0.045 * math.sin(math.pi * min(t * 1.25, 1)) * (1 - arch)
            verts.append((x + (xr - x) * f, yy + side * swell, base + (top - base) * g + spring(x)))
    faces = [((j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n, j * n + i) for j in range(m) for i in range(n)]
    im, bump = _shoe_skin(flip)
    skin = mat("but_skora", rough=0.42, coat=0.25, image=im, bump=(bump, 0.35))
    me = bpy.data.meshes.new("cholewka")
    me.from_pydata(verts, [], faces)
    uv = me.uv_layers.new()
    for l in me.loops:
        v = me.vertices[l.vertex_index].co
        uv.data[l.index].uv = ((v.x / SHOE_L * 3000 + 50) / 3100, (v.z - spring(v.x) - SHOE_Z[0]) / (SHOE_Z[1] - SHOE_Z[0]))
    me.materials.append(skin)
    me.materials.append(dark)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    up = bpy.data.objects.new("cholewka", me)
    bpy.context.scene.collection.objects.link(up)
    up.modifiers.new("zszyj", "WELD").merge_threshold = 0.004
    so = up.modifiers.new("grubosc", "SOLIDIFY")
    so.thickness, so.offset, so.material_offset, so.material_offset_rim = 0.055, -1, 1, 1
    bv = up.modifiers.new("brzeg", "BEVEL")
    bv.width, bv.segments, bv.limit_method, bv.angle_limit = 0.02, 3, "ANGLE", math.radians(50)
    parts = [up]

    def sole(z0, z1, grow, material, x0=None, x1=None, bevel=0.05):
        pts = [(x + (x - 1.5) * grow / 1.5, y * (1 + grow * 1.7)) for x, y, _ in ring_]
        for lim, side in ((x0, 1), (x1, -1)):                               # przycięcie do odcinka [x0, x1]
            if lim is None:
                continue
            out = []
            for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
                ia, ib = (ax - lim) * side >= 0, (bx - lim) * side >= 0
                if ia:
                    out.append((ax, ay))
                if ia != ib:
                    k = (lim - ax) / (bx - ax)
                    out.append((lim, ay + (by - ay) * k))
            pts = [q for i, q in enumerate(out) if math.dist(q, out[i - 1]) > 1e-4]
        o = slab("podeszwa", pts, z1 - z0, material, bevel, z=z1, segments=5)
        o.data.materials[0] = material
        for v in o.data.vertices:
            v.co.z += spring(v.co.x)
        parts.append(o)
    sole(0.0, 0.11, 0.055, red, bevel=0.03)                                 # bieżnik
    sole(0.38, 0.56, 0.060, white)                                          # rant pod cholewką
    sole(0.09, 0.42, 0.050, white, 1.18, 3.4)                               # pianka pod śródstopiem
    sole(0.09, 0.42, 0.050, white, -0.3, 0.16)                              # zderzak pod piętą
    for k, x in enumerate((0.36, 0.67, 0.98)):                              # sprężyny z kanapy w pięcie
        for y in (-0.30, 0.30):
            pts = [(x + 0.115 * math.cos(q), y + 0.115 * math.sin(q), 0.10 + 0.30 * q / (math.tau * 4)) for q in np.linspace(0, math.tau * 4, 90)]
            cu = bpy.data.curves.new("sprezyna", "CURVE")
            cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", 0.021, 4
            sp = cu.splines.new("POLY")
            sp.points.add(len(pts) - 1)
            for v, c in zip(sp.points, pts):
                v.co = (*c, 1)
            cu.materials.append(chrome)
            o = bpy.data.objects.new("sprezyna", cu)
            bpy.context.scene.collection.objects.link(o)
            parts.append(o)
    o = box(0.2, 1.2, -0.12, 0.12, 0.1, 0.4, dark)
    parts.append(o)
    # język i wyściółka
    tv, nx, nz = [], 14, 24
    for j in range(nz + 1):
        t = j / nz
        x = 2.10 - 1.16 * t - 0.10 * t * t
        z = _curve(x, (0.85, 1.84), (1.0, 1.70), (1.3, 1.45), (1.7, 1.21), (2.14, 0.98)) - 0.035 + spring(x)
        for i in range(nx + 1):
            q = (i / nx - 0.5) * 2
            tv.append((x + 0.02 * abs(q), q * (0.17 + 0.09 * t), z - 0.10 * q * q))
    tongue = mesh("jezyk", tv, [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(nz) for i in range(nx)], white, True)
    so = tongue.modifiers.new("grubosc", "SOLIDIFY")
    so.thickness, so.offset = 0.09, 0
    bv = tongue.modifiers.new("brzeg", "BEVEL")
    bv.width, bv.segments = 0.035, 4
    parts += [tongue, slab("wkladka", [(x * 0.92 + 0.1, y * 0.86) for x, y, _ in ring_], 0.05, dark, 0.01, z=0.66)]
    # sznurówki: płaskie taśmy na krzyż
    lace = mat("but_sznurowka", "#17171b", 0.75)
    for k in range(6):
        x = 1.98 - k * 0.155
        z = _curve(x, (1.0, 1.52), (1.3, 1.44), (1.7, 1.20), (2.14, 0.98)) + spring(x)
        gap = _curve(x, (1.0, 0.27), (1.25, 0.20), (1.7, 0.13), (2.02, 0.07)) + 0.085
        for s_ in (-1, 1):
            pts = [Vector((x + 0.055 * q * s_, q * gap, z + 0.050 - 0.062 * abs(q) ** 2.6 + 0.012 * s_ * q)) for q in np.linspace(-1, 1, 13)]
            cu = bpy.data.curves.new("sznurowka", "CURVE")
            cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", 0.032, 5
            sp = cu.splines.new("NURBS")
            sp.points.add(len(pts) - 1)
            for v, c in zip(sp.points, pts):
                v.co = (*c, 1)
            sp.use_endpoint_u, sp.order_u = True, 4
            cu.use_fill_caps = True
            cu.materials.append(lace)
            o = bpy.data.objects.new("sznurowka", cu)
            bpy.context.scene.collection.objects.link(o)
            parts.append(o)
    bpy.context.view_layer.update()
    r = Matrix.Rotation(math.radians(turn[2]), 4, "Z") @ Matrix.Rotation(math.radians(turn[1]), 4, "Y") @ Matrix.Rotation(math.radians(turn[0]), 4, "X")
    t = Matrix.Translation(at) @ r @ Matrix.Scale(scale, 4) @ (Matrix.Scale(-1, 4, (0, 1, 0)) if flip else Matrix()) @ Matrix.Translation((-1.5, 0, 0))
    for o in parts:
        o.matrix_world = t @ o.matrix_world
    return parts


def s_couchers():
    """Para Couchersów odpoczywa na kanapie."""
    stage()
    hide = mat("skora_kanapy", "#30333f", 0.42, coat=0.35)
    for o in thing("meble/sofa_chesterfield", (0, 0.30, 0), (0, 0, 0), size=2.75):
        o.data.materials.clear()
        o.data.materials.append(hide)
        q = o.modifiers.new("s", "SUBSURF")
        q.levels = q.render_levels = 1
    shoe((0.28, 0.30, 0.60), (0, 0, -6), 0.50, flip=True)
    shoe((-0.10, -0.32, 0.60), (0, 0, -16), 0.56)
    lamps((0, 0, 0.8), 1.15, r=2.7, rim="#f4ffd0")
    photo("couchers", 1400, 1000, (0, -6.6, 1.75), (0, 0, 0.72), 28)


def smoke(at, r, m, seed=0, n=9, spread=(1.0, 0.7, 0.6)):
    """Kłąb dymu z miękkich kul."""
    rng = np.random.default_rng(seed)
    big = []
    for _ in range(n):
        big.append(((at[0] + rng.uniform(-1, 1) * r * spread[0], at[1] + rng.uniform(-1, 1) * r * spread[1], at[2] + rng.uniform(-0.3, 1) * r * spread[2]), r * rng.uniform(0.35, 0.85)))
        ball(*big[-1], m)
    for _ in range(n * 5):                              # drobne kłębki na wierzchu
        c, q = big[rng.integers(0, len(big))]
        d = rng.normal(size=3)
        d /= np.linalg.norm(d)
        ball(tuple(c[k] + d[k] * q * 0.86 for k in range(3)), q * rng.uniform(0.22, 0.45), m)


def s_drift():
    """Babcia idzie bokiem w kabriolecie."""
    stage(80, 0.55)
    ms = car("npc_cars/kabriolet", "#e8437f", (0, 0, 0.02), -38, 1.15)
    lo, hi = bounds(ms)
    print("auto", [round(v, 2) for v in lo], [round(v, 2) for v in hi])
    pane = bpy.data.materials["auto2"].node_tree.nodes["Principled BSDF"]              # szyba, przez którą widać kierowcę
    pane.inputs["Alpha"].default_value = 0.20
    pane.inputs["Base Color"].default_value = lin("#cfe6f0")
    fwd = Matrix.Rotation(math.radians(-38), 3, "Z")
    b = Actor("babcia", "Idle_3", 0.3, (0, 0, 0), -38, 0.92)
    b.sit(0.56)
    for q, k in (("Left", 1), ("Right", -1)):
        b.limb(q, (k * 0.45, -0.75, -0.50), (-k * 0.30, -0.95, 0.12), (-k * 0.3, -0.9, 0.2))
    b.root.location += fwd @ Vector((0.27, 0.12, 0.0))
    puffy = mat("dym", "#ffffff", 1.0, spec=0.0)
    e = puffy.node_tree.nodes["Principled BSDF"]
    e.inputs["Emission Color"].default_value = lin("#ffd9ea")
    e.inputs["Emission Strength"].default_value = 0.10
    back = fwd @ Vector((0.0, 1.35, 0.0))
    for i in range(7):
        t = i / 6
        smoke((back.x + 0.15 + t * 2.3, back.y + 0.25 - t * 0.7, 0.16 + 0.06 * t), 0.26 + 0.24 * t, puffy, i, 26, (1.2, 0.8, 0.9))
    smoke((back.x - 0.75, back.y - 0.75, 0.10), 0.20, puffy, 20, 18, (1.6, 0.6, 0.6))
    lamps((0, 0, 0.7), 1.1, warm="#ffe3d0", rim="#ff9ad0", rim_power=1.3, r=2.8)
    photo("drift", 1500, 850, (-0.4, -7.4, 1.15), (0.42, 0, 0.62), 31, -4)


def megaphone(who, yaw, roll=90, k=1.30, palm=(-0.45, -0.88, 0.15)):
    """Megafon w prawej dłoni: ustnik przy ustach, pięść na uchwycie. yaw = dokąd patrzy wylot (0 = na widza)."""
    r = Matrix.Rotation(math.radians(yaw), 3, "Z")
    d, up = r @ Vector((0, -1, 0)), Vector((0, 0, 1))
    top = who.crest()
    mouth = Vector((top.x, top.y - 0.235, top.z - 0.435))
    grip = mouth + d * (0.05 + 0.055 * k) - up * 0.125 * k                         # środek uchwytu
    who.fist("Right", 66)
    wrist = grip.copy()
    for i in range(5):                                                            # dłoń ma swoją długość, więc dosuwamy ją do uchwytu
        who.reach("Right", wrist, (-1, 0.35, -0.9))
        who.aim("RightHand", palm)
        if i == 0:
            b = who.bone("RightHand")
            b.matrix = b.matrix @ Matrix.Rotation(math.radians(roll), 4, "Y")
        bpy.context.view_layer.update()
        curl = [(who.at("RightHand" + f + "1") * 0.8 + who.at("RightHand") * 0.2 + who.at("RightHand" + f + "3", True)) / 2 for f in ("Index", "Middle", "Ring")]
        fist = sum(curl, Vector()) / 3                                            # środek zwiniętych palców: tędy przechodzi uchwyt
        wrist += grip - fist
    piv = thing("sprzet/megafon", (0, 0, 0))[0]                                   # początek modelu = środek spodu (thing), uchwyt ma y = 0,11, z = 0,075
    while piv.parent:
        piv = piv.parent
    base = grip - r @ Vector((0, 0.108, 0)) * k - up * 0.080 * k
    piv.matrix_world = Matrix.Translation(base) @ r.to_4x4() @ Matrix.Scale(k, 4)
    bpy.context.view_layer.update()


def s_lodz():
    """Jacht szefa: kanapa na morzu, wiosłuje załoga."""
    sc = stage(80, 0.95)
    ramp = next(n for n in sc.world.node_tree.nodes if n.type == "VALTORGB").color_ramp.elements
    ramp[0].color, ramp[1].color = lin("#1f7fb0"), lin("#d6f1ff")
    sea = mat("morze", "#0a86b8", 0.16, spec=0.35)
    rng = np.random.default_rng(3)
    ph = [(rng.uniform(0.6, 4.2), rng.uniform(0.6, 4.2), rng.uniform(0, 6), rng.uniform(0.4, 1)) for _ in range(9)]

    def wave(u, v, x, y):
        y2 = y + 12
        return (x, y2, 0.032 * sum(a * math.sin(x * p + y2 * q * 0.8 + f) for p, q, f, a in ph) / (1 + abs(y2) * 0.05))
    grid("morze", 46, 34, 260, 190, wave, sea)
    gold = mat("zloto", "#f4b431", 0.24, 1.0)
    for o in thing("meble/sofa_chesterfield", (0, 0.05, -0.20), (0, 2, 0), size=2.5):
        o.data.materials.clear()
        o.data.materials.append(gold)
        q = o.modifiers.new("s", "SUBSURF")
        q.levels = q.render_levels = 1
    boss_ = Actor("wazniak", "Idle_3", 0.3, (0, -0.16, 0), 0)
    boss_.sit(0.40, 0.26)
    boss_.limb("Left", (0.42, -0.45, -0.80), (-0.10, -0.98, -0.18), (0, -1, -0.3))
    megaphone(boss_, -44)
    wood, blade = mat("wioslo", "#b9773c", 0.6), mat("pioro", "#d8402c", 0.45, coat=0.4)
    for k in (-1, 1):
        w = Actor("worker", "Walking", 0.30, (k * 1.13, -0.20, 0.0), -k * 10, 0.82)
        w.sit(0.70, 0.10, 0, (-0.30, -0.95))
        d = Vector((k * 0.66, -0.42, -0.62)).normalized()
        mid = Vector((k * 1.17, -0.62, w.at("Spine2").z - 0.10))
        for q in ("Left", "Right"):
            low = (q == "Left") == (k > 0)                                  # dłoń bliżej wody
            w.fist(q, 58)
            w.reach(q, mid + d * (0.20 if low else -0.14) + Vector((0, 0.07, 0.02)), (0.6 if q == "Left" else -0.6, 0.3, -1))
        rod(mid - d * 0.34, mid + d * 1.20, 0.030, wood)
        p_ = puff("pioro", (0.20, 0.045, 0.50), (0, 0, 0), blade, 0.4)
        p_.matrix_world = Matrix.Translation(mid + d * 1.32) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    foam = mat("piana", "#ffffff", 0.9)
    for _ in range(420):
        a, k = rng.uniform(0, math.tau), 1 + abs(rng.normal(0, 0.09))
        ball((1.33 * k * math.copysign(abs(math.cos(a)) ** 0.5, math.cos(a)), 0.05 + 0.56 * k * math.copysign(abs(math.sin(a)) ** 0.5, math.sin(a)), 0.01 + rng.uniform(0, 0.03)), rng.uniform(0.014, 0.045), foam, 0.6)
    mid = Vector((0, 0, 0.9))
    light(mid + Vector((-4, -6, 7)), 3.0, 1500, "#fff0d2", to=mid)
    light(mid + Vector((4, -5, 2)), 3.0, 260, "#ffe0c0", to=mid)
    light(mid + Vector((2, 5, 4)), 2.0, 520, "#d8f2ff", to=mid)
    photo("lodz", 2048, 880, (-1.30, -8.0, 1.35), (-1.15, 0, 0.93), 43)


SCENES = {k[2:]: v for k, v in list(globals().items()) if k.startswith("s_")}

if __name__ == "__main__":
    if sys.argv[1] == "sceny":
        for q in sys.argv[2:] or SCENES:
            SCENES[q]()
    else:
        import billboards_layout as L
        L.preview(sys.argv[2], sys.argv[3:])
