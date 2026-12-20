"""Prepare a Meshy-textured prop for the game.

usage: blender -b --factory-startup -P tools/props/meshy_prop_prep.py -- <in.glb> <out.glb> <axis> <metres> [tex_px]

Meshy returns props scaled so their longest side is 1 m. This scales the prop uniformly so that its size along
<axis> (x, y = height, or z, in glTF axes) is <metres>, puts the origin at the bottom centre, applies the transform
and halves textures down to tex_px (default 1024) so the game copy stays small. The source GLB is not changed.
"""
import sys

import bpy
import mathutils

args = sys.argv[sys.argv.index("--") + 1:]
src, dst, axis, metres = args[0], args[1], args[2], float(args[3])
tex_px = int(args[4]) if len(args) > 4 else 1024
# glTF y-up maps to Blender z-up: x -> x, y (height) -> z, z -> -y.
AXIS = {"x": 0, "y": 2, "z": 1}[axis]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
lo = mathutils.Vector((1e9, 1e9, 1e9))
hi = -lo
for o in meshes:
    for c in o.bound_box:
        w = o.matrix_world @ mathutils.Vector(c)
        lo = mathutils.Vector(map(min, lo, w))
        hi = mathutils.Vector(map(max, hi, w))
scale = metres / (hi[AXIS] - lo[AXIS])
shift = mathutils.Vector(((lo.x + hi.x) * -0.5, (lo.y + hi.y) * -0.5, -lo.z))
for o in bpy.context.scene.objects:
    if o.parent is None:
        o.location = (o.location + shift) * scale
        o.scale = o.scale * scale
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.transform_apply(location=True, rotation=False, scale=True)
for img in bpy.data.images:
    w, h = img.size
    if w > tex_px:
        img.scale(tex_px, max(1, h * tex_px // w))
        img.pack()
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO", export_animations=False)
print("PREP", dst, "scale %.3f" % scale, "size_m", [round((hi[i] - lo[i]) * scale, 2) for i in range(3)])
