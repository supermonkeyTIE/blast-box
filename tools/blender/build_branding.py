"""Renders the icon, boot splash and menu title from the real game models.

blender.exe --background --python tools/blender/build_branding.py
"""
import math
import os

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
UI = os.path.join(HERE, "..", "..", "assets", "ui")
source = os.path.join(HERE, "build_assets.py")
exec(compile(open(source, encoding="utf8").read(), source, "exec"), {"__file__": source, "__name__": "build"})

scene = bpy.data.scenes["BlastBox"]
models = {o.name.split(".")[0] + "." + o.data.name.split(".")[0]: o for o in scene.collection.objects}
for ob in models.values():
    ob.hide_render = True


def material(name, color, emission=0.0, rough=0.4):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Emission Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def link(ob):
    scene.collection.objects.link(ob)
    return ob


def text(body, size, mat, back_mat, at):
    made = []
    for offset, depth, m, y in ((0.022, 0.08, mat, 0.0), (0.075, 0.1, back_mat, 0.16)):
        curve = bpy.data.curves.new(body, "FONT")
        curve.body = body
        curve.size = size
        curve.align_x, curve.align_y = "CENTER", "CENTER"
        curve.offset, curve.extrude = offset, depth
        curve.bevel_depth, curve.bevel_resolution = 0.025, 2
        curve.space_character = 1.12
        curve.materials.append(m)
        ob = link(bpy.data.objects.new(body, curve))
        ob.rotation_euler = (math.radians(90), 0, 0)
        ob.location = (at[0], at[1] + y, at[2])
        made.append(ob)
    return made


def flame(at):
    made = []
    for color, r, length, y in (((1.0, 0.2, 0.01), 0.3, 1.0, 0.1), ((1.0, 0.5, 0.03), 0.22, 0.75, 0.0),
                                ((1.0, 0.86, 0.45), 0.13, 0.48, -0.1)):
        bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.02, radius2=r, depth=length,
                                        location=(at[0], at[1] + y, at[2] - length / 2))
        cone = bpy.context.object
        cone.data.materials.append(material("flame", color, 2.2))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, radius=r,
                                             location=(at[0], at[1] + y, at[2]))
        ball = bpy.context.object
        ball.data.materials.append(cone.data.materials[0])
        made += [cone, ball]
    return made


world = bpy.data.worlds.new("brand")
world.use_nodes = True
background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value = (0.35, 0.45, 0.7, 1)
background.inputs[1].default_value = 0.6
scene.world = world
for kind, energy, color, rot in (("key", 3.2, (1, 0.95, 0.85), (50, 10, -35)), ("rim", 2.5, (1, 0.45, 0.12), (120, 0, 150))):
    light = bpy.data.lights.new(kind, "SUN")
    light.energy, light.color = energy, color
    link(bpy.data.objects.new(kind, light)).rotation_euler = [math.radians(a) for a in rot]

camera = link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
camera.rotation_euler = (math.radians(90), 0, 0)
camera.data.type = "ORTHO"
scene.camera = camera
render = scene.render
render.image_settings.file_format = "PNG"
scene.view_settings.view_transform = "Standard"


def shoot(name, width, height, span, centre, transparent):
    render.resolution_x, render.resolution_y, render.resolution_percentage = width, height, 100
    render.film_transparent = transparent
    render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    camera.data.ortho_scale = span
    camera.location = (centre[0], -12, centre[1])
    render.filepath = os.path.join(UI, name)
    bpy.ops.render.render(write_still=True, scene=scene.name)


dark = material("dark", (0.012, 0.018, 0.035), rough=0.9)
slate = material("slate", (0.03, 0.055, 0.115), rough=0.9)
yellow = material("yellow", (1.0, 0.5, 0.01), 0.25)
orange = material("orange", (1.0, 0.16, 0.01), 0.35)

# Title logo
title = text("BLAST", 1.5, yellow, dark, (-1.95, 0, 50)) + text("BOX", 1.5, orange, dark, (2.6, 0, 50))
shoot("title.png", 1000, 210, 9.1, (0.03, 50), True)

# Icon: the bot riding its own blast
hero = [models["player_box.Body"], models["player_box.Nozzle"]]
for ob in hero:
    ob.hide_render = False
    ob.location = (0, 0, 0.17)
    ob.rotation_euler = (math.radians(8), math.radians(10), math.radians(-20))
fire = flame((-0.13, 0.1, -0.72))
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 1.6, -0.2))
tile = bpy.context.object
tile.scale = (2.36, 0.4, 2.36)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
bevel = tile.modifiers.new("b", "BEVEL")
bevel.width, bevel.segments, bevel.affect = 0.19, 5, "EDGES"
tile.data.materials.append(slate)
shoot("icon.png", 256, 256, 2.5, (0, -0.2), True)

# Boot splash: same background colour as project.godot so it blends edge to edge
tile.hide_render = True
for ob in title:
    ob.location.x *= 0.52
    ob.location.z = -1.75
    ob.scale = (0.52, 0.52, 0.52)
for ob in hero + fire:
    ob.location.z += 0.55
shoot("splash.png", 960, 640, 6.0, (0, -0.4), True)
print("branding done")
