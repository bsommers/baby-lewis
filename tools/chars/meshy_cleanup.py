"""Clean up the Meshy-rigged Clara for the game.

usage: blender -b --factory-startup -P tools/chars/meshy_cleanup.py -- <rigged.glb> <out.glb>

Shortens the pointed ear tips, paints out texture flecks, patches a hole
in the hair, adds the Root bone the humanoid retarget needs,
drops Meshy's clip (the game's shared clips replace it) and downsizes textures to 2K.
Positions are in metres, Blender axes (+Z up, face towards -Y); they are specific to this one mesh.
"""
import sys

import bmesh
import bpy
import mathutils
import numpy as np

TEX_SIZE = 2048
# Ear box: vertices beyond these planes are pulled back towards them.
EAR_Z = (1.462, 1.545)
EAR_Y = (-0.050, 0.045)
EAR_X0, EAR_X_KEEP = 0.079, 0.22
EAR_Y0, EAR_Y_KEEP = -0.008, 0.40
# Hole in the back of the hair that shows the inside of the face: patched just inside the hair surface.
GAP_X, GAP_Y, GAP_Z = (-0.080, -0.036), 0.036, (1.503, 1.550)
GAP_DONOR = (-0.050, 1.538)  # (x, z) on the back view whose texture the patch borrows
# (name, screen point on a head render, view, radius m, strength)
FLECKS = [
    ("hairline", (0.026, 1.628), "front", 0.011, 1.0),
    ("cheek_l", (0.052, 1.496), "front", 0.014, 0.65),
    ("cheek_r", (-0.060, 1.505), "front", 0.011, 0.65),
]


def pixels(image):
    a = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(a)
    return a.reshape(image.size[1], image.size[0], 4)


def shorten_ears(obj):
    mw, inv = obj.matrix_world, obj.matrix_world.inverted()
    moved = 0
    for v in obj.data.vertices:
        p = mw @ v.co
        if not (EAR_Z[0] < p.z < EAR_Z[1] and EAR_Y[0] < p.y < EAR_Y[1] and abs(p.x) > EAR_X0):
            continue
        side = 1.0 if p.x > 0 else -1.0
        p.x = side * (EAR_X0 + (abs(p.x) - EAR_X0) * EAR_X_KEEP)
        if p.y > EAR_Y0:
            p.y = EAR_Y0 + (p.y - EAR_Y0) * EAR_Y_KEEP
        v.co = inv @ p
        moved += 1
    obj.data.update()
    return moved


def surface_point(obj, xz, view):
    """Cast a ray at (x, z) from the front or back and return the hit in world space."""
    direction = mathutils.Vector((0, 1 if view == "front" else -1, 0))
    origin = mathutils.Vector((xz[0], -2 * direction.y, xz[1]))
    inv = obj.matrix_world.inverted()
    hit, loc, _n, _i = obj.ray_cast(inv @ origin, (inv.to_3x3() @ direction).normalized())
    return obj.matrix_world @ loc if hit else None


def texels_near(obj, centre, radius, size):
    """Texel coordinates (rows, cols) within `radius` of `centre`, with their distance to it."""
    mesh = obj.data
    uv = mesh.uv_layers.active.data
    world = [np.array(obj.matrix_world @ v.co) for v in mesh.vertices]
    c = np.array(centre)
    found = {}
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        p = np.array([world[i] for i in tri.vertices])
        if np.any(p.min(0) - radius > c) or np.any(p.max(0) + radius < c):
            continue
        t = np.array([uv[i].uv for i in tri.loops]) * size - 0.5
        lo, hi = np.floor(t.min(0)).astype(int), np.ceil(t.max(0)).astype(int)
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        q = np.stack([xs.ravel(), ys.ravel()], 1)
        m = np.array([t[1] - t[0], t[2] - t[0]]).T
        if abs(np.linalg.det(m)) < 1e-9:
            continue
        b = np.linalg.solve(m, (q - t[0]).T).T
        w = np.column_stack([1 - b.sum(1), b])
        inside = np.all(w >= -0.02, 1)
        d = np.linalg.norm(w[inside] @ p - c, axis=1)
        for (x, y), dist in zip(q[inside], d):
            if dist < radius and 0 <= x < size and 0 <= y < size:
                found[(y, x)] = min(dist, found.get((y, x), 9.0))
    keys = np.array(list(found.keys()))
    return keys[:, 0], keys[:, 1], np.array(list(found.values()))


def paint_flecks(obj, base, normal):
    size = base.shape[0]
    rng = np.random.default_rng(1854)
    for name, xz, view, radius, strength in FLECKS:
        centre = surface_point(obj, xz, view)
        if centre is None:
            raise SystemExit(f"fleck {name}: ray missed the mesh")
        rows, cols, dist = texels_near(obj, centre, radius * 2.0, size)
        inner, ring = dist < radius, dist > radius * 1.25
        donors = base[rows[ring], cols[ring], :3]
        median = np.median(donors, 0)
        # donors near the ring median only, so neighbouring edges (eye, collar) do not bleed in
        close = donors[np.linalg.norm(donors - median, axis=1) < 0.12]
        fill = median + 0.35 * (close[rng.integers(0, len(close), int(inner.sum()))] - median)
        feather = np.clip((radius - dist[inner]) / (radius * 0.35), 0, 1)[:, None] * strength
        r, c = rows[inner], cols[inner]
        base[r, c, :3] = base[r, c, :3] * (1 - feather) + fill * feather
        if normal is not None:
            flat = np.array([0.5, 0.5, 1.0])
            normal[r, c, :3] = normal[r, c, :3] * (1 - feather) + flat * feather
        print(f"FLECK {name} texels={len(r)}")


def plug_hair_gap(obj):
    """Add a hair-textured quad behind the hole, using the UVs of the hair triangle beside it."""
    mesh = obj.data
    inv = obj.matrix_world.inverted()
    hit, _loc, _n, face = obj.ray_cast(
        inv @ mathutils.Vector((GAP_DONOR[0], 2, GAP_DONOR[1])), (inv.to_3x3() @ mathutils.Vector((0, -1, 0))).normalized())
    if not hit:
        raise SystemExit("hair gap: donor ray missed")
    donor = [mesh.uv_layers.active.data[i].uv.copy() for i in mesh.polygons[face].loop_indices]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    # wound so the normal faces +Y (the back of the head)
    corners = [(GAP_X[1], GAP_Z[0]), (GAP_X[0], GAP_Z[0]), (GAP_X[0], GAP_Z[1]), (GAP_X[1], GAP_Z[1])]
    verts = [bm.verts.new(inv @ mathutils.Vector((x, GAP_Y, z))) for x, z in corners]
    quad = bm.faces.new(verts)
    uv_layer, deform = bm.loops.layers.uv.active, bm.verts.layers.deform.verify()
    for loop, uv in zip(quad.loops, (donor[0], donor[1], donor[2], donor[2].lerp(donor[0], 0.5))):
        loop[uv_layer].uv = uv
    for v in verts:
        v[deform][obj.vertex_groups["Head"].index] = 1.0
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def add_root_bone(arm):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    root = arm.data.edit_bones.new("Root")
    root.head, root.tail = (0, 0, 0), (0, 0, 0.1)
    arm.data.edit_bones["Hips"].parent = root
    bpy.ops.object.mode_set(mode="OBJECT")


def main():
    src, dst = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
    for o in list(bpy.data.objects):
        if o not in (arm, body):
            bpy.data.objects.remove(o)
    arm.animation_data_clear()
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    for bone in arm.pose.bones:
        bone.matrix_basis.identity()
    # Meshy exports centimetre bones under a 0.01 armature; bake it so the rig is in metres.
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.context.view_layer.update()

    nodes = body.data.materials[0].node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    base_img = bsdf.inputs["Base Color"].links[0].from_node.image
    normal_node = next((n for n in nodes if n.type == "NORMAL_MAP"), None)
    normal_img = normal_node.inputs["Color"].links[0].from_node.image if normal_node else None

    print(f"EARS moved={shorten_ears(body)}")
    base = pixels(base_img)
    normal = pixels(normal_img) if normal_img else None
    paint_flecks(body, base, normal)
    plug_hair_gap(body)
    for image, data in ((base_img, base), (normal_img, normal)):
        if image is not None:
            image.pixels.foreach_set(data.ravel())
            image.update()
    for image in bpy.data.images:
        if image.size[0] > TEX_SIZE:
            image.scale(TEX_SIZE, TEX_SIZE)
        if image.size[0]:
            image.pack()

    add_root_bone(arm)
    body.name = body.data.name = "ClaraBody"
    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_animations=False, export_yup=True)


main()
