"""Turn the Meshy chase cart (four wheels) into a two-wheeled costermonger's cart.

usage: blender -b --factory-startup -P tools/props/cart_two_wheel.py -- <in.glb> <out.glb>

Works on the prepared game copy (metres, origin at the bottom centre, shafts toward +x). Each wheel is a set of loose
mesh parts (rims, spokes, hub) lying wholly inside its own box beside the bed, joined by low axle pieces. The pair nearest the shafts is
deleted and the other pair is slid along x to sit under the middle of the bed. The undercarriage stays as it is.
"""
import sys

import bmesh
import bpy
import mathutils

args = sys.argv[sys.argv.index("--") + 1:]
src, dst = args[0], args[1]
# Wheel centres along x (Blender axes, metres) in the prepared cart, measured from its loose parts.
FRONT_X = 0.56
REAR_X = -0.68
# Where the kept pair goes: the middle of the bed, which runs from about -1.45 to +1.0.
MIDDLE_X = -0.2
HALF = 0.47  # wheel radius plus a margin
WHEEL_TOP = 0.92  # wheels end below the bed
WHEEL_Y = 0.4  # wheels lie outside |y| > this
AXLE_TOP = 0.65  # axle and hub pieces between the wheels stay below this


def loose_parts(bm: bmesh.types.BMesh) -> list:
    seen = set()
    parts = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        part = []
        seen.add(v.index)
        while stack:
            x = stack.pop()
            part.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen:
                    seen.add(y.index)
                    stack.append(y)
        parts.append(part)
    return parts


def in_wheel(part: list, cx: float) -> bool:
    """A wheel piece beside the bed, or an axle piece low down between the wheels."""
    if not all(abs(v.co.x - cx) <= HALF for v in part):
        return False
    return all(abs(v.co.y) >= WHEEL_Y and v.co.z <= WHEEL_TOP for v in part) or all(v.co.z <= AXLE_TOP for v in part)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
assert len(meshes) == 1, "expected one mesh, got %d" % len(meshes)
obj = meshes[0]
assert obj.matrix_world == mathutils.Matrix.Identity(4), "run on the prepared cart (transforms applied)"
bm = bmesh.new()
bm.from_mesh(obj.data)
bm.verts.ensure_lookup_table()
drop = []
moved = 0
for part in loose_parts(bm):
    if in_wheel(part, FRONT_X):
        drop.extend(part)
    elif in_wheel(part, REAR_X):
        for v in part:
            v.co.x += MIDDLE_X - REAR_X
        moved += len(part)
assert drop and moved, "no wheels found: has the cart model changed?"
bmesh.ops.delete(bm, geom=drop, context="VERTS")
bm.to_mesh(obj.data)
bm.free()
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO", export_animations=False)
print("TWO_WHEEL", dst, "dropped", len(drop), "moved", moved)
