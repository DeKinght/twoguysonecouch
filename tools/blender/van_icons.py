"""Ikony części dostawczaka do menu warsztatu - rendery prawdziwych części w stylu naklejek.

    blender -b --factory-startup -P tools/blender/van_icons.py -- KATALOG_ROBOCZY
    python tools/blender/van_icons.py KATALOG_ROBOCZY      (obrys i biała ramka, zapis do assets/ui/workshop)
"""
import os
import sys

# ikona -> (węzły modelu, kierunek kamery w układzie gry: x = lewo auta, y = góra, z = przód)
ICONS = {
    "tires": (["tire_2", "rim_4"], (1, .25, .55)),
    "rims": (["rim_5"], (1, .12, .4)),
    "group_wheels": (["tire_3", "rim_2"], (1, .15, .5)),
    "nitro": (["nitro_3"], (-1, .35, .7)),
    "tailgate": (["door"], (.5, .35, -1)),
    "exhaust": (["EXH"], (.55, .35, -1)),
    "bumper": (["bumper_2"], (.55, .35, 1)),
    "grille": (["grille_1"], (.25, .15, 1)),
    "roof": (["roof_5"], (.55, .25, 1)),
    "skirt": (["SKIRT"], (1, .3, .5)),
    "spoiler": (["spoiler_1"], (.6, .35, -1)),
    "bling": (["bling_3"], (.45, .3, 1)),
    "group_body": (["cab", "grille_0", "bumper_1"], (.75, .35, 1)),
    "height": (["cab", "grille_0", "bumper_0", "WHEELS"], (1, .12, .35)),
    "drive": (["AXLE"], (.8, .45, 1)),
    "finish": (["BALLS"], (.3, .4, 1)),
    "neon": (["TUBES"], (.4, .5, 1)),
}
SIZE = 300


def render(out):
    here = os.path.dirname(os.path.abspath(__file__))
    g = {"__file__": os.path.join(here, "player_van.py"), "__name__": "van"}
    src = open(g["__file__"], encoding="utf-8").read()
    exec(compile(src[:src.rindex("\nrun()")], "player_van.py", "exec"), g)
    import bpy
    from mathutils import Matrix, Vector
    obs = g["build"]()
    with g["part"]("AXLE"):
        for s in (1, -1):
            for n in ("tire_0", "rim_0"):
                o = obs[n].copy()
                o.data = obs[n].data.copy()
                o.data.transform(Matrix.Translation(g["to_bl"]((s * .5, 0, 0))) @ (Matrix.Rotation(3.14159, 4, "Z") if s < 0 else Matrix.Identity(4)))
                g["COL"].objects.link(o)
        g["cyl"]((0, 0, 0), .05, .95, "x", "grey", 14)
        g["ball"]((0, 0, 0), .16, "red", 18)
    with g["part"]("BALLS"):
        g["ball"]((-.17, 0, 0), .2, "paint", 28)
        g["ball"]((.2, .02, .08), .16, "chrome", 28)
        g["ball"]((.05, .24, -.05), .12, "blue", 24)
    with g["part"]("TUBES"):
        for i, slot in enumerate(("beacon_blue", "hot", "green")):
            g["cyl"]((0, .0, -.18 + .18 * i), .055, .8, "x", slot, 14)
            for x in (.42, -.42):
                g["cyl"]((x, .0, -.18 + .18 * i), .068, .1, "x", "chrome", 14)
    with g["part"]("WHEELS"):
        for z in (g["AXLE_F"],):
            for n in ("tire_2", "rim_4"):
                o = obs[n].copy()
                o.data = obs[n].data.copy()
                o.data.transform(Matrix.Translation(g["to_bl"]((g["TRACK"], .2, z))))
                g["COL"].objects.link(o)
    with g["part"]("EXH"):                      # jedna dysza z bliska
        o = g["lathe"]([(0, .1), (.05, .115), (.24, .1), (.36, .072), (.36, .055), (.2, .07), (.1, .02)], "chrome", 28, 50)
        o.data.transform(Matrix.Rotation(3.14159 / 2, 4, "Z"))
        g["cyl"]((0, 0, -.2), .062, .02, "z", "hot", 20)
        g["cyl"]((0, 0, .06), .07, .3, "z", "trim", 18)
    with g["part"]("SKIRT"):                    # odcinek progu z nitami
        g["rbox"]((0, 0, 0), (.04, .22, .6), "paint", .02)
        g["rbox"]((.03, -.1, 0), (.07, .04, .64), "trim", .01)
        for i in range(4):
            g["ball"]((.022, .05, -.22 + .147 * i), .022, "chrome", 12)
    for n in ("AXLE", "BALLS", "TUBES", "WHEELS", "EXH", "SKIRT"):
        obs[n] = g["join"](g["GROUPS"][n], n)
    img = bpy.data.images.new("pal", g["N"], 1)
    px = []
    for s in g["SLOTS"]:
        c = (.95, .42, .06) if s == "paint" else (.55, .22, .03) if s == "paint_dark" else g["PREVIEW"][s]
        px += [v ** (1 / 2.2) for v in c] + [1]
    img.pixels = px
    m = bpy.data.materials.new("pal")
    m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image, t.interpolation = img, "Closest"
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Roughness"].default_value = .4
    m.node_tree.links.new(t.outputs[0], p.inputs["Base Color"])
    s = bpy.context.scene
    for o in obs.values():
        o.data.materials.clear()
        o.data.materials.append(m)
        o.hide_render = True
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    cam.data.type = "ORTHO"
    s.collection.objects.link(cam)
    s.camera = cam
    sun = bpy.data.lights.new("s", "SUN")
    sun.energy = 3.2
    lo = bpy.data.objects.new("s", sun)
    s.collection.objects.link(lo)
    s.world = bpy.data.worlds.new("w")
    s.world.use_nodes = True
    bg = s.world.node_tree.nodes.get("Background") or s.world.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value = (.75, .8, .9, 1)
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = SIZE
    s.view_settings.view_transform = "Standard"
    for name, (nodes, d) in ICONS.items():
        pts = []
        for n in nodes:
            obs[n].hide_render = False
            pts += [obs[n].matrix_world @ Vector(c) for c in obs[n].bound_box]
        view = g["to_bl"](d).normalized()
        q = (-view).to_track_quat("-Z", "Y")
        ctr = sum(pts, Vector()) / len(pts)
        loc = [q.inverted() @ (pt - ctr) for pt in pts]
        x0, x1 = min(v.x for v in loc), max(v.x for v in loc)
        y0, y1 = min(v.y for v in loc), max(v.y for v in loc)
        cam.rotation_euler = q.to_euler()
        cam.location = ctr + q @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0)) + view * 8
        cam.data.ortho_scale = max(x1 - x0, y1 - y0) * 1.05
        lo.rotation_euler = (q @ Matrix.Rotation(-.6, 3, "X").to_quaternion() @ Matrix.Rotation(-.5, 3, "Y").to_quaternion()).to_euler()
        s.render.filepath = os.path.join(out, name + ".png")
        bpy.ops.render.render(write_still=True)
        for n in nodes:
            obs[n].hide_render = True


def stickers(src):
    import numpy as np
    from PIL import Image
    from scipy import ndimage as ndi
    for name in ICONS:
        im = Image.open(os.path.join(src, name + ".png")).convert("RGBA")
        im = im.crop(im.getchannel("A").getbbox())
        k = 250 / max(im.size)
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        pad = Image.new("RGBA", (im.width + 44, im.height + 44))
        pad.paste(im, (22, 22))
        a = np.asarray(pad).astype(np.float32)
        dist = ndi.distance_transform_edt(a[..., 3] < 128)
        dark = np.clip(7 - dist, 0, 1)[..., None]
        white = np.clip(18 - dist, 0, 1)
        fg = a[..., 3:] / 255
        rgb = np.clip((a[..., :3] - 128) * 1.08 + 140, 0, 255) * fg + np.array([42, 24, 48]) * (1 - fg)
        rgb = rgb * dark + 255 * (1 - dark)
        out = Image.fromarray(np.dstack([rgb, white * 255]).astype(np.uint8), "RGBA")
        k = 96 / max(out.size)
        out.resize((round(out.width * k), round(out.height * k)), Image.LANCZOS).save("assets/ui/workshop/icon_%s.png" % name)
    print("ikony:", len(ICONS))


if "bpy" in sys.modules:
    render(sys.argv[sys.argv.index("--") + 1])
else:
    stickers(sys.argv[1])
