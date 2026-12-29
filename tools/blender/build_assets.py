"""Builds every Blast Box model plus the shared palette textures.

Headless:  blender.exe --background --python tools/blender/build_assets.py
Live (MCP): exec this file with __file__ defined. It only touches its own "BlastBox" scene.

Conventions: 1 unit = 1 m, front of every model faces -Y (Godot +Z, the camera),
colours come only from UVs pointing at cells of palette_*.png (no per-model textures).
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODELS = os.path.join(ROOT, "assets", "models")
MATERIALS = os.path.join(ROOT, "assets", "materials")
COLS, ROWS, CELL = 8, 4, 8

# name: (hex, emission 0-1, roughness, metallic)
PALETTE = {
    "yellow": ("FFC21A", 0.0, 0.45, 0.0),
    "yellow_dk": ("E08A00", 0.0, 0.5, 0.0),
    "charcoal": ("262A34", 0.0, 0.6, 0.0),
    "metal_dk": ("3D4554", 0.0, 0.45, 0.2),
    "metal": ("667286", 0.0, 0.4, 0.2),
    "metal_lt": ("B4BFCD", 0.0, 0.35, 0.2),
    "cyan": ("14E3F2", 0.75, 0.35, 0.0),
    "cyan_dk": ("0B7488", 0.1, 0.5, 0.0),
    "red": ("EC352E", 0.12, 0.45, 0.0),
    "white": ("F6F2E8", 0.05, 0.5, 0.0),
    "wood": ("CC8644", 0.0, 0.8, 0.0),
    "wood_dk": ("8C5427", 0.0, 0.8, 0.0),
    "wood_lt": ("E6AC68", 0.0, 0.8, 0.0),
    "gold": ("FFCB2E", 0.25, 0.3, 0.2),
    "gold_dk": ("DE8F0C", 0.12, 0.35, 0.2),
    "visor": ("0D1018", 0.0, 0.2, 0.0),
    "eye": ("A6FFFF", 1.0, 0.3, 0.0),
    "slate": ("2B3C59", 0.0, 0.8, 0.0),
    "slate_dk": ("1F2B42", 0.0, 0.85, 0.0),
    "slate_lt": ("3D5276", 0.0, 0.75, 0.0),
    "orange": ("FF7A1A", 0.9, 0.4, 0.0),
    "glow_white": ("FFF6DC", 1.0, 0.4, 0.0),
    "chrome": ("CBD6E2", 0.0, 0.18, 0.35),
    "beige": ("E3D2A8", 0.0, 0.6, 0.0),
    "beige_dk": ("B39C70", 0.0, 0.65, 0.0),
    "teal": ("17858A", 0.0, 0.5, 0.0),
    "screen": ("2FE9E4", 0.8, 0.3, 0.0),
    "toast": ("E8B36A", 0.0, 0.8, 0.0),
    "brass": ("D9A441", 0.05, 0.3, 0.3),
    "copper": ("B8623A", 0.03, 0.35, 0.3),
    "magenta": ("FF3FC8", 0.9, 0.4, 0.0),
    "girder": ("C4482E", 0.05, 0.6, 0.0),
}
CELLS = {n: i for i, n in enumerate(PALETTE)}


def cell_uv(name):
    i = CELLS[name]
    return ((i % COLS + 0.5) / COLS, (i // COLS + 0.5) / ROWS)


def write_palette():
    w, h = COLS * CELL, ROWS * CELL
    layers = {"albedo": [], "emission": [], "orm": []}
    values = list(PALETTE.values())
    for y in range(h):
        for x in range(w):
            i = (y // CELL) * COLS + x // CELL
            hexc, emit, rough, metal = values[i] if i < len(values) else ("FF00FF", 0, 1, 0)
            rgb = [int(hexc[k:k + 2], 16) / 255 for k in (0, 2, 4)]
            layers["albedo"] += rgb + [1]
            layers["emission"] += [c * emit for c in rgb] + [1]
            layers["orm"] += [1, rough, metal, 1]
    images = {}
    for key, px in layers.items():
        name = "palette_" + key
        old = bpy.data.images.get(name)
        if old:
            bpy.data.images.remove(old)
        img = bpy.data.images.new(name, w, h, alpha=False)
        if key == "orm":
            img.colorspace_settings.name = next(
                (n for n in ("Non-Color", "Raw") if n in
                 img.colorspace_settings.bl_rna.properties["name"].enum_items), "Non-Color")
        img.pixels = px
        img.filepath_raw = os.path.join(MATERIALS, name + ".png")
        img.file_format = "PNG"
        img.save()
        images[key] = img
    return images


def build_material(images):
    old = bpy.data.materials.get("palette")
    if old:
        bpy.data.materials.remove(old)
    mat = bpy.data.materials.new("palette")
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(img):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"
        return node

    tree.links.new(tex(images["albedo"]).outputs[0], bsdf.inputs["Base Color"])
    tree.links.new(tex(images["emission"]).outputs[0], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.4
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(tex(images["orm"]).outputs[0], split.inputs[0])
    tree.links.new(split.outputs[1], bsdf.inputs["Roughness"])
    tree.links.new(split.outputs[2], bsdf.inputs["Metallic"])
    return mat


class Builder:
    """Accumulates coloured primitives into one mesh object."""

    def __init__(self, name, scene, mat):
        self.name, self.scene, self.mat = name, scene, mat
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def _merge(self, tmp, color, matrix):
        # Same layer name as self.uv, otherwise the merge adds a second, unused UV set.
        uv_tmp = tmp.loops.layers.uv.get("UVMap") or tmp.loops.layers.uv.new("UVMap")
        u = cell_uv(color)
        for f in tmp.faces:
            f.smooth = True
            for loop in f.loops:
                loop[uv_tmp].uv = u
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        tmp.transform(matrix)
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)

    @staticmethod
    def _matrix(loc, rot):
        r = Matrix.Identity(4)
        for axis, deg in rot:
            r = Matrix.Rotation(math.radians(deg), 4, axis) @ r
        return Matrix.Translation(Vector(loc)) @ r

    def box(self, size, loc, color, bevel=0.0, segs=1, rot=(), taper=1.0):
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        for v in tmp.verts:
            k = taper if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
        if bevel:
            bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=bevel, segments=segs,
                            profile=0.5, affect="EDGES", clamp_overlap=True)
        self._merge(tmp, color, self._matrix(loc, rot))

    def cyl(self, r1, depth, loc, color, r2=None, sides=12, bevel=0.0, segs=1, rot=()):
        tmp = bmesh.new()
        bmesh.ops.create_cone(tmp, cap_ends=True, segments=sides, radius1=r1,
                              radius2=r1 if r2 is None else r2, depth=depth)
        if bevel:
            caps = [e for e in tmp.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-5]
            bmesh.ops.bevel(tmp, geom=caps, offset=bevel, segments=segs,
                            profile=0.5, affect="EDGES", clamp_overlap=True)
        self._merge(tmp, color, self._matrix(loc, rot))

    def prism(self, points, y0, y1, color, bevel=0.0, matrix=None):
        """Extrudes an XZ outline between y0 (front) and y1 (back)."""
        tmp = bmesh.new()
        front = [tmp.verts.new((x, y0, z)) for x, z in points]
        back = [tmp.verts.new((x, y1, z)) for x, z in points]
        n = len(points)
        cap = tmp.faces.new(front)
        tmp.faces.new(back[::-1])
        for i in range(n):
            tmp.faces.new((front[i], back[i], back[(i + 1) % n], front[(i + 1) % n]))
        if bevel:
            bmesh.ops.bevel(tmp, geom=list(cap.edges), offset=bevel, segments=1,
                            profile=0.5, affect="EDGES", clamp_overlap=True)
        self._merge(tmp, color, matrix or Matrix.Identity(4))

    def ring(self, r_out, r_in, depth, color, sides=24, bevel=0.0, loc=(0, 0, 0)):
        """Flat ring whose hole faces -Y."""
        tmp = bmesh.new()
        loops = []
        for r, y in ((r_out, -depth / 2), (r_in, -depth / 2), (r_in, depth / 2), (r_out, depth / 2)):
            loops.append([tmp.verts.new((r * math.cos(2 * math.pi * i / sides), y,
                                         r * math.sin(2 * math.pi * i / sides))) for i in range(sides)])
        front = []
        for k in range(4):
            a, b = loops[k], loops[(k + 1) % 4]
            for i in range(sides):
                j = (i + 1) % sides
                tmp.faces.new((a[i], a[j], b[j], b[i]))
        if bevel:
            front = [e for e in tmp.edges if all(abs(v.co.y + depth / 2) < 1e-6 for v in e.verts)
                     and abs(e.verts[0].co.length - e.verts[1].co.length) < 1e-5]
            bmesh.ops.bevel(tmp, geom=front, offset=bevel, segments=1, profile=0.5, affect="EDGES")
        self._merge(tmp, color, Matrix.Translation(Vector(loc)))

    def carved_box(self, size, color, bevel, segs, dents):
        """Rounded box with spherical dents: (centre, radius, colour of the dent)."""
        def temp(build):
            t = Builder("carve", self.scene, self.mat)
            build(t)
            me = bpy.data.meshes.new("carve")
            t.bm.to_mesh(me)
            t.bm.free()
            ob = bpy.data.objects.new("carve", me)
            self.scene.collection.objects.link(ob)
            return ob

        body = temp(lambda t: t.box(size, (0, 0, 0), color, bevel, segs))

        def cutters(t):
            for centre, radius, dent in dents:
                ball = bmesh.new()
                bmesh.ops.create_uvsphere(ball, u_segments=12, v_segments=8, radius=radius)
                t._merge(ball, dent, Matrix.Translation(Vector(centre)))
        tool = temp(cutters)
        mod = body.modifiers.new("cut", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.solver = "EXACT"
        mod.object = tool
        layer = self.scene.view_layers[0]
        layer.update()
        me = bpy.data.meshes.new_from_object(body.evaluated_get(layer.depsgraph))
        self.bm.from_mesh(me)
        for f in self.bm.faces:
            f.smooth = True
            f.material_index = 0
        bpy.data.meshes.remove(me)
        for ob in (body, tool):
            bpy.data.objects.remove(ob, do_unlink=True)

    def finish(self, sharp=50):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        me.materials.append(self.mat)
        me.set_sharp_from_angle(angle=math.radians(sharp))
        ob = bpy.data.objects.new(self.name, me)
        self.scene.collection.objects.link(ob)
        mod = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        return ob


FRONT = [("X", 90)]  # turns a +Z cylinder axis towards -Y


def stripes(b, x0, x1, z0, z1, y, color, count, thick=0.03, slant=None):
    """Parallelogram hazard stripes on a front face."""
    slant = (z1 - z0) if slant is None else slant
    step = (x1 - x0 - slant) / (count - 0.5)
    for i in range(count):
        x = x0 + i * step
        w = step * 0.5
        b.prism([(x, z0), (x + w, z0), (x + w + slant, z1), (x + slant, z1)], y - thick, y + 0.02, color)


def player_box(new):
    b = new("Body")
    b.box((0.94, 0.94, 0.94), (0, 0, 0), "yellow", 0.13, 3)
    # Bumper corners on the front and a dark belt give the cube a toy silhouette.
    b.box((0.99, 0.99, 0.15), (0, 0, -0.27), "charcoal", 0.05, 2)
    b.box((0.36, 1.03, 0.2), (0, 0, -0.27), "yellow_dk", 0.05, 2)
    for i in range(3):
        b.box((0.05, 0.03, 0.11), (-0.09 + 0.09 * i, -0.52, -0.27), "charcoal", 0.012)
    b.box((0.8, 0.14, 0.45), (0, -0.44, 0.12), "charcoal", 0.09, 3)
    b.box((0.69, 0.1, 0.34), (0, -0.485, 0.12), "visor", 0.07, 3)
    for sx in (-1, 1):
        b.box((0.15, 0.06, 0.21), (sx * 0.16, -0.525, 0.12), "eye", 0.05, 2)
        b.cyl(0.2, 0.1, (sx * 0.48, 0, 0.1), "metal_dk", sides=14, bevel=0.03, rot=[("Y", 90)])
        b.cyl(0.11, 0.14, (sx * 0.485, 0, 0.1), "orange", sides=12, bevel=0.025, rot=[("Y", 90)])
    b.box((0.5, 0.5, 0.09), (0, 0, 0.475), "charcoal", 0.035, 2)
    b.box((0.26, 0.26, 0.08), (0, 0, 0.53), "metal", 0.03, 2)
    b.finish()

    n = new("Nozzle")  # pivots around the box centre, rest pose points down
    n.cyl(0.25, 0.16, (0, 0, -0.5), "metal_dk", sides=16, bevel=0.04, segs=2)
    n.cyl(0.24, 0.22, (0, 0, -0.65), "metal", r2=0.18, sides=16, bevel=0.02)
    n.cyl(0.28, 0.12, (0, 0, -0.78), "charcoal", sides=16, bevel=0.035, segs=2)
    n.cyl(0.19, 0.03, (0, 0, -0.845), "orange", sides=16)
    n.finish()


def bumper(new, rim="cyan_dk", pad="cyan", arrow="glow_white", cap="charcoal"):
    b = new("Bumper")
    b.box((2.0, 1.2, 0.2), (0, 0, -0.44), "charcoal", 0.06, 2)
    b.box((1.2, 0.9, 0.14), (0, 0, -0.57), "metal_dk", 0.05, 1)
    for x in (-0.68, 0.0, 0.68):
        b.cyl(0.13, 0.4, (x, -0.3, -0.17), "metal_lt", sides=10)
        for z in (-0.3, -0.2, -0.1):
            b.cyl(0.21, 0.055, (x, -0.3, z), "yellow", sides=10, bevel=0.015)
    b.box((2.3, 1.45, 0.24), (0, 0, 0.13), rim, 0.09, 2)
    b.box((2.12, 1.28, 0.16), (0, 0, 0.21), pad, 0.07, 2)
    for x in (-0.62, 0.0, 0.62):  # chevrons point along the launch direction
        b.prism([(x - 0.17, 0.06), (x - 0.17, 0.13), (x, 0.24), (x + 0.17, 0.13), (x + 0.17, 0.06),
                 (x, 0.17)], -0.76, -0.6, arrow)
    for x in (-1.04, 1.04):
        b.box((0.2, 1.52, 0.32), (x, 0, 0.13), cap, 0.06, 2)
    if cap != "charcoal":  # sea-anemone tufts on the bioluminescent version
        for sx in (-1, 1):
            for i, (dx, h) in enumerate(((0.0, 0.34), (0.13, 0.24), (-0.1, 0.22))):
                b.cyl(0.045, h, (sx * (1.02 + dx * 0.6), -0.35 + 0.28 * i, 0.27 + h / 2), pad, r2=0.03, sides=6,
                      rot=[("Y", sx * (12 + 60 * dx))])
                b.box((0.11, 0.11, 0.11), (sx * (1.04 + dx), -0.35 + 0.28 * i, 0.3 + h), "glow_white", 0.045, 1)
    b.finish()


def bumper_abyss(new):
    bumper(new, "cyan_dk", "cyan", "magenta", "magenta")


def fan(new):
    f = new("Frame")
    f.ring(1.42, 1.24, 0.34, "metal_dk", sides=28, bevel=0.04)
    for i in range(8):
        a = math.radians(45 * i + 22.5)
        f.box((0.34, 0.4, 0.2), (1.35 * math.cos(a), 0, 1.35 * math.sin(a)),
              "yellow" if i % 2 else "charcoal", 0.04, 1, rot=[("Y", -math.degrees(a) + 90)])
    for a in (45, 135):
        f.box((2.6, 0.08, 0.12), (0, 0.2, 0), "charcoal", 0.03, 1, rot=[("Y", a)])
    f.finish()

    b = new("Blades")
    for i in range(4):
        turn = Matrix.Rotation(math.radians(90 * i), 4, "Y")
        pitch = Matrix.Rotation(math.radians(24), 4, "Z")
        for (z0, z1, w0, w1, c) in ((0.2, 0.55, 0.15, 0.24, "red"), (0.55, 0.84, 0.24, 0.31, "white"),
                                    (0.84, 1.17, 0.31, 0.3, "red")):
            b.prism([(-w0, z0), (w0 * 0.7, z0), (w1 * 0.7, z1), (-w1, z1)], -0.05, 0.05, c,
                    bevel=0.02, matrix=turn @ pitch)
    b.cyl(0.31, 0.3, (0, -0.02, 0), "charcoal", sides=16, bevel=0.06, segs=2, rot=FRONT)
    b.cyl(0.2, 0.12, (0, -0.19, 0), "red", sides=16, bevel=0.04, segs=2, rot=FRONT)
    b.cyl(0.08, 0.08, (0, -0.26, 0), "white", sides=10, bevel=0.02, rot=FRONT)
    b.finish()


def crate(new):
    b = new("Crate")
    tones = ("wood", "wood_lt", "wood", "wood_lt")
    for i, c in enumerate(tones):
        b.box((1.0, 1.0, 0.235), (0, 0, -0.36 + 0.24 * i), c, 0.025, 1)
    s = 0.5
    for x in (-s, s):
        for y in (-s, s):
            b.box((0.17, 0.17, 1.14), (x, y, 0), "wood_dk", 0.035, 1)
    for z in (-s, s):
        for y in (-s, s):
            b.box((1.1, 0.15, 0.17), (0, y, z), "wood_dk", 0.035, 1)
        for x in (-s, s):
            b.box((0.15, 1.1, 0.17), (x, 0, z), "wood_dk", 0.035, 1)
    b.box((1.14, 0.08, 0.17), (0, -0.525, 0), "yellow", 0.025, 1, rot=[("Y", 45)])
    # Hazard badge
    b.prism([(-0.27, -0.2), (0.27, -0.2), (0, 0.29)], -0.63, -0.5, "charcoal", bevel=0.03)
    b.prism([(-0.17, -0.145), (0.17, -0.145), (0, 0.17)], -0.65, -0.6, "yellow")
    b.box((0.045, 0.03, 0.13), (0, -0.66, 0.02), "charcoal")
    b.box((0.045, 0.03, 0.04), (0, -0.66, -0.1), "charcoal")
    for x in (-s, s):
        for z in (-s, s):
            b.box((0.24, 0.24, 0.24), (x, -s, z), "metal_dk", 0.05, 1)
            b.cyl(0.05, 0.04, (x, -0.63, z), "metal_lt", sides=8, bevel=0.012, rot=FRONT)
    b.finish()


def crate_chunk(new):
    b = new("Chunk")
    b.box((0.46, 0.1, 0.17), (0, 0, 0), "wood_lt", 0.02, 1)
    b.box((0.12, 0.13, 0.19), (-0.14, 0, 0), "wood_dk", 0.02, 1)
    b.finish()


def ledge(new):
    b = new("Ledge")
    b.box((4.0, 2.0, 0.3), (0, 0, 0.0), "metal_dk", 0.06, 2)
    b.box((3.84, 1.86, 0.1), (0, 0, 0.19), "metal", 0.035, 1)
    b.box((3.4, 0.08, 0.24), (0, -1.0, 0), "charcoal", 0.02, 1)
    stripes(b, -1.66, 1.66, -0.09, 0.09, -1.04, "yellow", 9, thick=0.015)
    for x in (-1.86, 1.86):
        b.box((0.32, 2.1, 0.44), (x, 0, 0.01), "charcoal", 0.07, 2)
        b.cyl(0.07, 0.05, (x, -1.06, 0.02), "metal_lt", sides=8, bevel=0.018, rot=FRONT)
    b.box((3.3, 1.3, 0.12), (0, 0, -0.2), "charcoal", 0.03, 1)
    for x in (-1.1, 0, 1.1):
        b.box((0.18, 1.6, 0.2), (x, 0, -0.23), "metal_dk", 0.04, 1)
    b.finish()


def coin(new):
    b = new("Coin")
    b.ring(0.4, 0.29, 0.17, "gold", sides=20, bevel=0.03)
    b.cyl(0.3, 0.09, (0, 0, 0), "gold_dk", sides=20, rot=FRONT)
    pts = []
    for i in range(10):
        r = 0.21 if i % 2 == 0 else 0.1
        a = math.pi / 2 + i * math.pi / 5
        pts.append((r * math.cos(a), r * math.sin(a)))
    b.prism(pts, -0.075, 0.075, "gold")
    b.finish()


def aim_arrow(new):
    b = new("Arrow")  # points +Z, tail at the origin
    outline = [(-0.13, 0.0), (0.13, 0.0), (0.13, 0.42), (0.34, 0.42), (0, 0.86), (-0.34, 0.42), (-0.13, 0.42)]
    b.prism([(x * 1.0, z) for x, z in outline], -0.1, 0.1, "orange", bevel=0.04)
    c = 0.4
    b.prism([(x * 0.55, c + (z - c) * 0.62) for x, z in outline], -0.12, 0.0, "glow_white")
    b.finish()


def wall_panel(new):
    b = new("Panel")  # 4 x 4 m, surface at y = 0, thickness goes back
    b.box((4.0, 0.3, 4.0), (0, 0.17, 0), "slate_dk")
    b.box((3.86, 0.2, 2.42), (0, 0.07, 0.72), "slate", 0.07, 1)
    b.box((1.88, 0.2, 1.26), (-0.99, 0.07, -1.28), "slate", 0.07, 1)
    b.box((1.88, 0.2, 1.26), (0.99, 0.07, -1.28), "slate", 0.07, 1)
    for x in (-1.72, 1.72):
        for z in (1.73, -0.3):
            b.cyl(0.07, 0.05, (x, -0.04, z), "slate_lt", sides=6, rot=FRONT)
    b.finish()


def wall_trim(new):
    b = new("Trim")  # 4 m tall pillar framing the shaft mouth
    b.box((0.5, 0.6, 3.9), (0, 0, 0), "slate_lt", 0.09, 1)
    b.box((0.62, 0.72, 0.42), (0, 0, 1.79), "slate", 0.08, 1)
    b.box((0.14, 0.06, 2.6), (0, -0.31, -0.2), "slate_dk", 0.02, 1)
    b.finish()


def eyes(b, z=0.12, y=-0.525, gap=0.16, color="eye"):
    for sx in (-1, 1):
        b.box((0.15, 0.06, 0.21), (sx * gap, y, z), color, 0.05, 2)


# --- Skins: "Body" replaces the player body, optional "Pop" hops up on every blast.
# All stay inside the same 0.94 m cube; the nozzle always comes from player_box.glb.

def chrome_toaster(new):
    b = new("Body")
    b.box((0.94, 0.9, 0.9), (0, 0, 0.01), "chrome", 0.19, 4)
    b.box((0.98, 0.95, 0.17), (0, 0, -0.38), "red", 0.06, 2)
    b.box((0.8, 0.62, 0.06), (0, 0, 0.455), "red", 0.025, 1)
    for y in (-0.15, 0.15):
        b.box((0.66, 0.15, 0.04), (0, y, 0.48), "visor", 0.015, 1)
    b.box((0.72, 0.1, 0.36), (0, -0.44, 0.1), "red", 0.08, 3)
    b.box((0.63, 0.1, 0.27), (0, -0.475, 0.1), "visor", 0.06, 3)
    eyes(b, 0.1, -0.52, 0.15)
    b.box((0.05, 0.12, 0.5), (0.455, 0, 0.02), "visor", 0.015, 1)
    b.box((0.12, 0.26, 0.11), (0.5, 0, 0.18), "red", 0.04, 2)
    b.cyl(0.09, 0.06, (-0.47, -0.05, -0.1), "red", sides=12, bevel=0.02, rot=[("Y", 90)])
    b.finish()
    t = new("Pop")
    for y, dx in ((-0.15, -0.02), (0.15, 0.03)):
        t.box((0.54, 0.1, 0.36), (dx, y, 0.47), "wood_dk", 0.05, 2)
        t.box((0.43, 0.115, 0.27), (dx, y, 0.465), "toast", 0.04, 1)
    t.finish()


def retro_crt(new):
    b = new("Body")
    b.box((0.94, 0.62, 0.9), (0, -0.14, 0.02), "beige", 0.09, 3)
    b.box((0.76, 0.5, 0.72), (0, 0.24, 0.02), "beige_dk", 0.12, 2)
    b.box((0.98, 0.7, 0.12), (0, -0.1, -0.42), "teal", 0.045, 2)
    b.box((0.8, 0.08, 0.6), (0, -0.44, 0.12), "beige_dk", 0.06, 2)
    b.box((0.7, 0.09, 0.5), (0, -0.46, 0.12), "screen", 0.09, 3)
    eyes(b, 0.18, -0.5, 0.15, "visor")
    b.prism([(-0.13, -0.02), (-0.07, -0.075), (0.07, -0.075), (0.13, -0.02), (0.09, -0.02),
             (0.05, -0.045), (-0.05, -0.045), (-0.09, -0.02)], -0.525, -0.49, "visor")
    for x, c in ((0.2, "teal"), (0.34, "red")):
        b.cyl(0.05, 0.06, (x, -0.46, -0.275), c, sides=10, bevel=0.015, rot=FRONT)
    for i in range(3):
        b.box((0.24, 0.03, 0.022), (-0.25, -0.455, -0.24 - 0.04 * i), "charcoal")
    for i in range(4):
        b.box((0.5, 0.04, 0.03), (0, 0.06 + 0.1 * i - 0.14, 0.47), "beige_dk", 0.01, 1)
    b.finish()
    a = new("Pop")  # rabbit-ear antenna
    a.cyl(0.11, 0.06, (0, 0.05, 0.49), "teal", sides=12, bevel=0.02)
    for sx in (-1, 1):
        a.cyl(0.018, 0.34, (sx * 0.1, 0.05, 0.64), "metal_lt", sides=6, rot=[("Y", sx * 32)])
        a.box((0.07, 0.07, 0.07), (sx * 0.19, 0.05, 0.785), "red", 0.025, 1)
    a.finish()


def lucky_die(new):
    b = new("Body")
    h, r, o = 0.51, 0.115, 0.24
    dents = [((sx * o, -h, 0.2), 0.135, "visor") for sx in (-1, 1)]  # eye sockets
    dents += [((sx * o, -h, -0.24), r, "visor") for sx in (-1, 1)]
    dents += [((x * o, y * o, h), r, "red" if x == 0 else "visor")
              for x, y in ((-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1))]
    dents += [((h, k * o, k * o), r, "visor") for k in (-1, 0, 1)]
    dents += [((-h, k * o, -k * o), r, "visor") for k in (-1, 1)]
    dents += [((x * o, h, z * 0.26), r, "visor") for x in (-1, 1) for z in (-1, 0, 1)]
    b.carved_box((0.94, 0.94, 0.94), "white", 0.15, 4, dents)
    for sx in (-1, 1):
        b.cyl(0.085, 0.05, (sx * o, -0.45, 0.2), "eye", sides=14, bevel=0.02, rot=FRONT)
    b.finish()


def treasure_chest(new):
    b = new("Body")
    b.box((0.92, 0.86, 0.5), (0, 0, -0.21), "wood", 0.05, 2)
    for z in (-0.33, -0.17):
        b.box((0.94, 0.88, 0.02), (0, 0, z), "wood_dk")
    for x in (-0.36, 0.36):
        b.box((0.14, 0.93, 0.55), (x, 0, -0.21), "gold", 0.035, 2)
        for z in (-0.38, -0.05):
            b.cyl(0.03, 0.03, (x, -0.47, z), "gold_dk", sides=8, rot=FRONT)
    b.box((0.98, 0.92, 0.1), (0, 0, -0.44), "gold_dk", 0.035, 2)
    b.box((0.84, 0.78, 0.2), (0, 0, 0.1), "visor", 0.04, 1)
    eyes(b, 0.12, -0.4, 0.17)
    for x, y, z in ((-0.2, 0.05, 0.22), (0.05, -0.1, 0.24), (0.24, 0.1, 0.22), (0, 0.2, 0.23)):
        b.cyl(0.13, 0.05, (x, y, z), "gold", sides=12, bevel=0.015, rot=[("X", 14)])
    b.finish()

    lid = new("Pop")
    arch = [(-0.43, 0.24), (0.43, 0.24)] + [
        (0.43 * math.cos(math.pi * i / 8), 0.24 + 0.27 * math.sin(math.pi * i / 8)) for i in range(1, 8)]
    turn = Matrix.Rotation(math.radians(90), 4, "Z")
    lid.prism(arch, -0.46, 0.46, "wood", bevel=0.03, matrix=turn)
    big = [(x * 1.07, 0.22 + (z - 0.22) * 1.08) for x, z in arch]
    for x in (-0.36, 0.36):
        lid.prism(big, x - 0.07, x + 0.07, "gold", bevel=0.02, matrix=turn)
    lid.box((0.2, 0.1, 0.18), (0, -0.44, 0.3), "gold", 0.035, 2)
    lid.box((0.05, 0.04, 0.08), (0, -0.49, 0.29), "visor", 0.01, 1)
    lid.finish()


def deep_diver(new):
    b = new("Body")
    b.box((0.92, 0.9, 0.86), (0, 0, 0.04), "brass", 0.24, 4)
    b.box((0.98, 0.96, 0.14), (0, 0, -0.4), "copper", 0.05, 2)
    b.box((0.9, 0.9, 0.05), (0, 0, -0.29), "copper", 0.02, 1)
    for sx in (-1, 1):
        for y in (-0.485, 0.485):
            for x in (0.14, 0.37):
                b.cyl(0.04, 0.05, (sx * x, y, -0.4), "gold", sides=8, bevel=0.012, rot=FRONT)
    # Front porthole: copper flange, brass lip, dark glass with the face behind it.
    b.cyl(0.36, 0.12, (0, -0.43, 0.09), "copper", sides=24, bevel=0.03, segs=2, rot=FRONT)
    b.ring(0.325, 0.265, 0.12, "brass", sides=24, bevel=0.02, loc=(0, -0.48, 0.09))
    b.cyl(0.275, 0.05, (0, -0.475, 0.09), "visor", sides=24, rot=FRONT)
    for i in range(8):
        a = math.radians(45 * i + 22.5)
        b.cyl(0.024, 0.04, (0.342 * math.cos(a), -0.5, 0.09 + 0.342 * math.sin(a)), "gold", sides=6, rot=FRONT)
    eyes(b, 0.09, -0.5, 0.105)
    side = [("Y", 90)]
    for sx in (-1, 1):
        b.cyl(0.21, 0.1, (sx * 0.45, 0, 0.09), "copper", sides=18, bevel=0.025, rot=side)
        b.cyl(0.14, 0.12, (sx * 0.455, 0, 0.09), "cyan_dk", sides=16, rot=side)
        for r in (0, 90):
            b.box((0.03, 0.3, 0.035), (sx * 0.515, 0, 0.09), "brass", rot=[("X", r)])
    b.cyl(0.17, 0.08, (0, 0, 0.49), "copper", sides=16, bevel=0.025)
    b.finish()
    t = new("Pop")  # air valve that burps upwards
    t.cyl(0.07, 0.1, (0, 0, 0.55), "brass", sides=10)
    t.box((0.3, 0.07, 0.05), (0, 0, 0.6), "red", 0.02, 1)
    t.box((0.07, 0.3, 0.05), (0, 0, 0.6), "red", 0.02, 1)
    t.finish()


def boombox(new):
    b = new("Body")
    b.box((0.98, 0.86, 0.88), (0, 0, -0.02), "charcoal", 0.09, 3)
    b.box((0.9, 0.06, 0.76), (0, -0.42, -0.02), "metal", 0.03, 1)
    for sx in (-1, 1):  # twin speakers double as cheeks
        at = lambda y: (sx * 0.225, y, -0.17)
        b.cyl(0.215, 0.08, at(-0.45), "chrome", sides=22, bevel=0.025, rot=FRONT)
        b.cyl(0.175, 0.05, at(-0.475), "visor", sides=22, rot=FRONT)
        b.cyl(0.15, 0.05, at(-0.49), "metal_dk", r2=0.1, sides=20, rot=FRONT)
        b.cyl(0.07, 0.06, at(-0.505), "red", sides=14, bevel=0.022, segs=2, rot=FRONT)
    b.box((0.8, 0.07, 0.29), (0, -0.44, 0.2), "visor", 0.05, 2)
    eyes(b, 0.2, -0.485, 0.11)
    for sx in (-1, 1):  # level meters
        for i, c in enumerate(("cyan", "cyan", "yellow", "red")):
            b.box((0.09, 0.03, 0.04), (sx * 0.31, -0.48, 0.115 + 0.056 * i), c)
    for sx in (-1, 1):
        b.box((0.06, 0.3, 0.3), (sx * 0.49, 0, -0.05), "red", 0.025, 1)
    for i, c in enumerate(("red", "metal_lt", "metal_lt", "yellow")):
        b.box((0.12, 0.12, 0.06), (-0.24 + 0.16 * i, -0.24, 0.435), c, 0.02, 1)
    b.finish()
    h = new("Pop")  # carry handle
    for sx in (-1, 1):
        h.box((0.09, 0.12, 0.22), (sx * 0.38, 0.08, 0.49), "chrome", 0.03, 1)
    h.box((0.86, 0.14, 0.1), (0, 0.08, 0.6), "red", 0.045, 2)
    h.finish()


def gold_bullion(new):
    b = new("Body")
    # Stacked cast bars with the classic sloped sides, bound into one cube.
    b.box((1.0, 0.98, 0.48), (0, 0, -0.23), "brass", 0.05, 2, taper=0.9)
    b.box((1.0, 0.98, 0.48), (0, 0, 0.25), "gold", 0.05, 2, taper=0.86)
    b.box((0.9, 0.88, 0.06), (0, 0, 0.01), "gold_dk", 0.02, 1)
    b.box((0.66, 0.64, 0.03), (0, 0, 0.485), "gold_dk", 0.012, 1)
    b.box((0.54, 0.52, 0.04), (0, 0, 0.495), "yellow", 0.015, 1)
    # Hard white glints sell the polish without real reflections.
    for x, w, z0, z1, y in ((-0.41, 0.07, -0.42, -0.1, -0.5), (-0.3, 0.03, -0.42, -0.1, -0.5), (0.27, 0.06, 0.07, 0.43, -0.49)):
        b.prism([(x, z0), (x + w, z0), (x + w + 0.12, z1), (x + 0.12, z1)], y + 0.01, y + 0.1, "glow_white")
    # Vault-style visor and dial
    b.box((0.68, 0.12, 0.3), (0, -0.42, 0.24), "gold_dk", 0.06, 2)
    b.box((0.59, 0.1, 0.225), (0, -0.455, 0.24), "visor", 0.05, 2)
    eyes(b, 0.24, -0.495, 0.14)
    b.cyl(0.14, 0.09, (0, -0.47, -0.22), "gold_dk", sides=18, bevel=0.025, rot=FRONT)
    b.cyl(0.095, 0.11, (0, -0.48, -0.22), "glow_white", sides=16, bevel=0.02, rot=FRONT)
    for r in (0, 60, 120):
        b.box((0.3, 0.04, 0.035), (0, -0.535, -0.22), "gold_dk", 0.01, 1, rot=[("Y", r)])
    b.finish()


def toy_rocket(new):
    b = new("Body")
    b.box((0.88, 0.88, 0.62), (0, 0, -0.1), "white", 0.16, 3)
    b.box((0.93, 0.93, 0.16), (0, 0, -0.36), "red", 0.06, 2)
    b.box((0.9, 0.9, 0.07), (0, 0, 0.16), "metal_lt", 0.03, 1)
    b.box((0.88, 0.88, 0.3), (0, 0, 0.31), "red", 0.05, 2, taper=0.55)
    for i in range(3):
        b.box((0.1, 0.025, 0.1), (-0.2 + 0.2 * i, -0.47, -0.36), "yellow", 0.01, 1, rot=[("Y", 45)])
    b.cyl(0.27, 0.1, (0, -0.42, 0.0), "metal_lt", sides=22, bevel=0.03, segs=2, rot=FRONT)
    b.cyl(0.21, 0.1, (0, -0.435, 0.0), "visor", sides=22, bevel=0.02, rot=FRONT)
    eyes(b, 0.0, -0.485, 0.095)
    fin = [(0.4, 0.02), (0.565, -0.22), (0.565, -0.46), (0.4, -0.36)]
    for deg in (0, 90, 180, 270):  # the front fin is left out, it would hide the face
        if deg != 270:
            b.prism(fin, -0.05, 0.05, "red", bevel=0.02, matrix=Matrix.Rotation(math.radians(deg), 4, "Z"))
    b.finish()
    t = new("Pop")  # nose cone
    t.cyl(0.2, 0.09, (0, 0, 0.49), "metal_lt", sides=14, bevel=0.02)
    t.cyl(0.05, 0.1, (0, 0, 0.56), "yellow", sides=8)
    t.box((0.11, 0.11, 0.11), (0, 0, 0.62), "red", 0.045, 2)
    t.finish()


# --- Environment kit for the open-air and underwater maps.

def scaffold(new):
    """4 m of open steel tower, 1.5 m wide, whose inner face sits at x = 0. Same from front and back."""
    b = new("Scaffold")
    for y in (-1.75, 1.75):
        for x in (0.14, 1.5):
            b.box((0.24, 0.24, 4.0), (x, y, 0), "girder")
        b.box((1.5, 0.14, 0.2), (0.82, y, -1.86), "girder")
        b.box((1.5, 0.1, 0.12), (0.82, y, 0.0), "girder")
        for z, sign in ((-0.93, 1), (0.95, -1)):
            b.box((2.15, 0.08, 0.12), (0.82, y, z), "metal_dk", rot=[("Y", sign * 53)])
        for x in (0.14, 1.5):
            for z in (-1.86, 0.0):
                b.box((0.36, 0.32, 0.36), (x, y, z), "metal_dk", 0.05, 1)
    b.box((0.16, 3.5, 0.2), (0.14, 0, -1.86), "girder")
    b.box((0.1, 3.5, 0.12), (0.14, 0, 0), "metal_dk")
    for sign in (-1, 1):
        b.box((0.08, 3.9, 0.12), (0.14, 0, sign * 0.95), "metal_dk", rot=[("X", sign * 28)])
    b.box((0.12, 0.1, 0.2), (0.14, -1.9, 0.9), "orange", 0.03, 1)
    b.finish()


def cloud(new):
    b = new("Cloud")
    for (x, y, z), r in (((0, 0, 0), 1.0), ((1.15, 0.1, -0.2), 0.72), ((-1.2, 0.05, -0.15), 0.78),
                         ((0.55, -0.15, 0.45), 0.66), ((-0.55, 0.1, 0.5), 0.6), ((1.95, 0, -0.42), 0.42),
                         ((-2.0, 0, -0.4), 0.45)):
        ball = bmesh.new()
        bmesh.ops.create_icosphere(ball, subdivisions=2, radius=r)
        for v in ball.verts:  # flat base
            v.co.z = max(v.co.z, -0.62 - z)
        b._merge(ball, "white", Matrix.Translation(Vector((x, y * 1.0, z))))
    b.finish(sharp=80)


def spire(new):
    """Distant tower, 40 m tall with its tip at the origin."""
    b = new("Spire")
    b.box((4.0, 4.0, 26.0), (0, 0, -27.0), "slate")
    b.box((3.0, 3.0, 8.0), (0, 0, -10.5), "slate")
    b.box((1.8, 1.8, 4.0), (0, 0, -5.0), "slate")
    b.box((4.6, 4.6, 0.6), (0, 0, -14.2), "slate")
    b.box((3.5, 3.5, 0.5), (0, 0, -6.8), "slate")
    b.cyl(0.9, 1.6, (0, 0, -2.2), "slate", r2=0.2, sides=6)
    b.cyl(0.12, 2.0, (0, 0, -1.0), "slate", sides=5)
    b.finish()


def rock_panel(new):
    """4 x 4 m of faceted rock. Border vertices are periodic so neighbours line up."""
    b = new("Panel")
    n = 6
    tones = ("slate", "slate", "slate_dk", "slate_lt", "slate")
    uv = b.uv

    def height(i, j):
        i, j = i % n, j % n
        return (math.sin(i * 2.4 + j * 5.1) + math.sin(i * 4.7 - j * 1.9 + 1.0)) * 0.19

    def shift(i, j, k):
        inner = 0 < (i if k else j) < n
        return math.sin((i % n) * 3.3 + (j % n) * 2.1 + k * 2.0) * 0.17 if inner else 0.0
    grid = [[b.bm.verts.new((-2 + 4 * i / n + (shift(i, j, 1) if 0 < i < n else 0),
                             0.25 - height(i, j),
                             -2 + 4 * j / n + (shift(i, j, 0) if 0 < j < n else 0)))
             for j in range(n + 1)] for i in range(n + 1)]
    for i in range(n):
        for j in range(n):
            quad = (grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1])
            flip = (i + j) % 2
            tris = ((quad[0], quad[1], quad[2]), (quad[0], quad[2], quad[3])) if flip else \
                   ((quad[0], quad[1], quad[3]), (quad[1], quad[2], quad[3]))
            for t, tri in enumerate(tris):
                face = b.bm.faces.new(tri)
                face.smooth = True
                for loop in face.loops:
                    loop[uv].uv = cell_uv(tones[(i * 3 + j * 2 + t) % len(tones)])
    b.finish(sharp=8)


def rock_trim(new):
    """Boulder pillar with glowing coral, replaces the wall trim underwater."""
    b = new("Trim")
    for i, (x, z, sx, sz, c) in enumerate(((0.05, -1.5, 0.95, 1.25, "slate"), (-0.06, -0.45, 0.8, 1.2, "slate_lt"),
                                           (0.08, 0.6, 1.0, 1.25, "slate"), (-0.04, 1.6, 0.82, 1.1, "slate_dk"))):
        b.box((sx, 0.95, sz), (x, 0, z), c, 0.24, 1, rot=[("Y", 9 * (-1) ** i), ("Z", 14 * i)])
    for x, z, h, c, lean in ((-0.22, -0.9, 0.42, "magenta", -24), (-0.05, -0.95, 0.55, "magenta", 4), (0.13, -0.9, 0.36, "magenta", 28),
                             (0.2, 1.0, 0.4, "cyan", 20), (0.02, 1.0, 0.5, "cyan", -8)):
        turn = math.radians(lean)
        b.cyl(0.07, h, (x + math.sin(turn) * h / 2, -0.52, z + math.cos(turn) * h / 2), c, r2=0.035, sides=6, rot=[("Y", lean)])
        b.box((0.13, 0.13, 0.13), (x + math.sin(turn) * h, -0.52, z + math.cos(turn) * h), "glow_white", 0.05, 1)
    b.finish(sharp=20)


def crate_power(new):
    """Same outline as the crate, but armoured with glowing gold and cyan trim."""
    b = new("Crate")
    b.box((1.04, 1.04, 1.04), (0, 0, 0), "charcoal", 0.06, 1)
    s = 0.5
    for x in (-s, s):
        for y in (-s, s):
            b.box((0.16, 0.16, 1.14), (x, y, 0), "gold", 0.035, 1)
    for z in (-s, s):
        for y in (-s, s):
            b.box((1.1, 0.15, 0.16), (0, y, z), "gold", 0.035, 1)
        for x in (-s, s):
            b.box((0.15, 1.1, 0.16), (x, 0, z), "gold", 0.035, 1)
    # Lightning badge over a cyan core, bright enough to spot from the bottom of the screen
    b.cyl(0.36, 0.1, (0, -0.54, 0), "cyan", sides=6, bevel=0.02, rot=FRONT)
    b.prism([(0.1, 0.27), (-0.17, -0.04), (-0.02, -0.04), (-0.1, -0.27), (0.17, 0.05), (0.02, 0.05)], -0.66, -0.55, "glow_white")
    for x in (-s, s):
        for z in (-s, s):
            b.box((0.27, 0.27, 0.27), (x, -s, z), "cyan", 0.06, 1)
    b.finish()


def ice_ramp(new):
    """3.4 m slab of ice, tilted by the game."""
    b = new("Ramp")
    b.box((3.4, 1.8, 0.34), (0, 0, 0), "metal", 0.1, 1)
    b.box((3.1, 1.6, 0.08), (0, 0, 0.17), "metal_lt", 0.03, 1)
    for x in (-1.1, -0.2, 0.9):  # skid marks of light
        b.box((0.5, 1.3, 0.02), (x, 0, 0.215), "cyan", rot=[("Z", 30)])
    b.box((3.0, 0.06, 0.1), (0, -0.91, 0.02), "cyan", 0.02, 1)
    for i, (x, h) in enumerate(((-1.35, 0.42), (-0.8, 0.26), (-0.2, 0.5), (0.45, 0.3), (0.95, 0.46), (1.4, 0.24))):
        b.cyl(0.02, h, (x, -0.55 + 0.35 * (i % 3), -0.14 - h / 2), "metal_lt", r2=0.13, sides=5)
    b.finish(sharp=25)


def vent(new):
    """Cold-air grille that hangs behind the play plane. Air leaves upwards."""
    b = new("Vent")
    b.box((2.7, 1.3, 0.34), (0, 0, 0), "metal_dk", 0.08, 1)
    b.box((2.4, 1.0, 0.1), (0, 0, 0.17), "cyan_dk", 0.02, 1)
    for i in range(6):
        b.box((0.14, 1.0, 0.14), (-1.0 + 0.4 * i, 0, 0.21), "metal_lt", 0.03, 1, rot=[("Y", 20)])
    b.box((2.3, 0.06, 0.12), (0, -0.67, 0), "cyan", 0.02, 1)
    for x in (-0.95, 0.95):
        b.cyl(0.24, 0.7, (x, 0.1, -0.45), "metal", sides=8, bevel=0.03)
        b.cyl(0.28, 0.1, (x, 0.1, -0.35), "cyan", sides=8)
    b.finish()


def rail(new):
    """Track behind a shifting bumper, 1 m long and stretched by the game."""
    b = new("Rail")
    b.box((1.0, 0.16, 0.3), (0, 0, 0), "charcoal")
    b.box((1.0, 0.06, 0.09), (0, -0.09, 0), "yellow")
    b.finish()


def cryo_panel(new):
    """4 x 4 m of cut ice: big mirrored facets around a raised crystal, framed by a coolant line."""
    b = new("Panel")
    uv = b.uv
    b.box((4.0, 0.2, 4.0), (0, 0.32, 0), "slate_dk")
    outer = [(-2, -1.86), (0, -1.86), (2, -1.86), (2, 0), (2, 1.86), (0, 1.86), (-2, 1.86), (-2, 0)]
    inner = [(-0.95, -0.95), (0, -1.3), (0.95, -0.95), (1.3, 0), (0.95, 0.95), (0, 1.3), (-0.95, 0.95), (-1.3, 0)]
    ring_a = [b.bm.verts.new((x, 0.2, z)) for x, z in outer]
    ring_b = [b.bm.verts.new((x, -0.12, z)) for x, z in inner]
    peak = b.bm.verts.new((0.25, -0.02, 0.3))
    tones = ("metal", "metal_lt", "slate_lt", "metal", "slate_lt")

    def tri(points, tone):
        face = b.bm.faces.new(points)
        face.normal_update()
        if face.normal.y > 0:
            face.normal_flip()
        face.smooth = True
        for loop in face.loops:
            loop[uv].uv = cell_uv(tone)
    for i in range(8):
        j = (i + 1) % 8
        tri((ring_a[i], ring_a[j], ring_b[i]), tones[i % 5])
        tri((ring_a[j], ring_b[j], ring_b[i]), tones[(i * 2 + 1) % 5])
        tri((ring_b[i], ring_b[j], peak), ("metal_lt", "metal", "metal", "chrome")[i % 4])
    b.box((4.0, 0.2, 0.2), (0, 0.12, -1.96), "metal_lt", 0.05, 1)
    b.box((4.0, 0.05, 0.07), (0, 0.0, -1.96), "cyan_dk")
    b.finish(sharp=8)


def cryo_trim(new):
    """Frosted six-sided rib with two glowing coolant pipes."""
    b = new("Trim")
    b.cyl(0.42, 4.0, (0, 0.05, 0), "metal_lt", sides=6)
    for x in (-0.24, 0.24):
        b.cyl(0.1, 4.0, (x, -0.4, 0), "cyan", sides=8)
    for z in (-1.7, 0.3):
        b.box((0.86, 0.3, 0.26), (0, -0.36, z), "metal_dk", 0.06, 1)
    for x, z, h in ((-0.3, -1.9, 0.5), (0.05, -1.95, 0.7), (0.32, -1.9, 0.4), (-0.12, 0.12, 0.55), (0.26, 0.12, 0.36)):
        b.cyl(0.02, h, (x, -0.45, z - h / 2 + 0.1), "chrome", r2=0.12, sides=5)
    b.finish(sharp=25)


def ice_shard(new):
    b = new("Shard")
    b.prism([(-0.2, -0.16), (0.24, -0.1), (0.08, 0.26)], -0.05, 0.05, "eye", bevel=0.02)
    b.box((0.12, 0.13, 0.08), (0.02, 0, 0), "chrome", 0.02, 1)
    b.finish(sharp=20)


def bolt(new):
    b = new("Bolt")  # 1 m tall zigzag
    b.prism([(0.02, 0.5), (0.2, 0.5), (0.07, 0.14), (0.22, 0.14), (-0.13, -0.5), (-0.02, -0.04), (-0.18, -0.04)],
            -0.04, 0.04, "eye")
    b.finish()


def star(new):
    b = new("Star")
    pts = [((0.2 if i % 2 == 0 else 0.095) * math.cos(math.pi / 2 + i * math.pi / 5),
            (0.2 if i % 2 == 0 else 0.095) * math.sin(math.pi / 2 + i * math.pi / 5)) for i in range(10)]
    b.prism(pts, -0.045, 0.045, "yellow", bevel=0.03)
    b.finish()


def popcorn(new):
    b = new("Kernel")
    for (x, y, z), size, c in (((0, 0, 0.02), 0.13, "white"), ((0.1, 0.02, 0.05), 0.1, "white"),
                               ((-0.09, 0.03, 0.06), 0.1, "beige"), ((0.01, -0.07, -0.08), 0.08, "yellow")):
        ball = bmesh.new()
        bmesh.ops.create_icosphere(ball, subdivisions=1, radius=size)
        b._merge(ball, c, Matrix.Translation(Vector((x, y, z))))
    b.finish()


FOLDERS = {"chrome_toaster": "skins", "retro_crt": "skins", "lucky_die": "skins",
           "treasure_chest": "skins", "popcorn": "fx", "bolt": "fx", "star": "fx",
           "deep_diver": "skins", "boombox": "skins", "gold_bullion": "skins", "toy_rocket": "skins",
           "scaffold": "env", "cloud": "env", "spire": "env", "rock_panel": "env", "rock_trim": "env",
           "cryo_panel": "env", "cryo_trim": "env", "ice_shard": "fx"}
ASSETS = (player_box, bumper, fan, crate, ledge, coin, crate_chunk, aim_arrow, wall_panel, wall_trim,
          chrome_toaster, retro_crt, lucky_die, treasure_chest, popcorn,
          deep_diver, boombox, gold_bullion, toy_rocket, bumper_abyss, scaffold, cloud, spire, rock_panel,
          rock_trim, bolt, star, crate_power, ice_ramp, vent, rail, cryo_panel, cryo_trim, ice_shard)


def main():
    os.makedirs(MODELS, exist_ok=True)
    os.makedirs(MATERIALS, exist_ok=True)
    scene = bpy.data.scenes.get("BlastBox") or bpy.data.scenes.new("BlastBox")
    for ob in list(scene.collection.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    (bpy.context.window or bpy.data.window_managers[0].windows[0]).scene = scene
    mat = build_material(write_palette())
    layout_x = 0.0
    for fn in ASSETS:
        made = []

        def new(name):
            b = Builder(name, scene, mat)
            orig = b.finish

            def finish(**kw):
                made.append(orig(**kw))
            b.finish = finish
            return b

        fn(new)
        # The window already shows this scene. Do not use temp_override(scene=...) here:
        # it crashes Blender 5.3 inside the glTF exporter's depsgraph evaluation.
        layer = scene.view_layers[0]
        layer.update()
        for ob in scene.collection.objects:
            ob.select_set(ob in made, view_layer=layer)
        layer.objects.active = made[0]
        path = os.path.join(MODELS, FOLDERS.get(fn.__name__, ""), fn.__name__ + ".glb")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  use_active_scene=True, export_apply=True,
                                  export_image_format="NONE",
                                  export_animations=False, export_yup=True)
        tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in made)
        print(f"{fn.__name__}: {tris} tris, {os.path.getsize(path)} bytes")
        # Lay the models out side by side for inspection after exporting them at the origin.
        half = max(max(abs(c[0]) for c in o.bound_box) for o in made)
        layout_x += half + 0.4
        for o in made:
            o.name = f"{fn.__name__}.{o.data.name}"
            o.location.x = layout_x
        layout_x += half


main()
