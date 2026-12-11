"""Clean up the Meshy-rigged Clara for the game.

usage: blender -b --factory-startup -P tools/chars/meshy_cleanup.py -- <rigged.glb> <out.glb>

Shortens the pointed ear tips, paints out texture flecks, closes holes
in the hair, adds the Root bone the humanoid retarget needs, coat spring chains, smooth skirt weights and face shapes,
drops Meshy's clip (the game's shared clips replace it) and downsizes textures to 2K.
Positions are in metres, Blender axes (+Z up, face towards -Y); they are specific to this one mesh.
"""
import colorsys
import os
import sys

import bmesh
import bpy
import mathutils
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshy_face import EYES, add_face_shapes  # noqa: E402

TEX_SIZE = 2048
# Ear box: vertices beyond these planes are pulled back towards them.
EAR_Z = (1.462, 1.545)
EAR_Y = (-0.050, 0.045)
EAR_X0, EAR_X_KEEP = 0.079, 0.22
EAR_Y0, EAR_Y_KEEP = -0.008, 0.40
# Holes in the hair: open edge loops this small and this high are gaps (the larger ones outline the eyes).
HOLE_MIN_Z, HOLE_MAX_EDGES = 1.50, 6
# Coat spring chains, named as in data/characters/garments/redingote_clara.json. Joint heights in metres.
COAT_JOINTS = (0.90, 0.74, 0.59, 0.45)
COAT_TOP, COAT_SHARE = 0.92, 0.75  # weighting starts here; largest part of a vertex given to the chains
# Skirt weights: how far down the thigh and spring shares reach full strength.
SKIRT_TOP, THIGH_FULL_Z, STOCKING_Z = 0.92, 0.50, 0.40
THIGH_SHARE = float(os.environ.get("THIGH_SHARE", 0.55))
SPRING_SHARE = float(os.environ.get("SPRING_SHARE", 0.25))
LEG_CLEAR = 0.085  # below STOCKING_Z, closer to a leg bone than this is stocking
SMOOTH_PASSES = 6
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


def fill_hair_holes(obj):
    """Close small holes in the hair, texturing each patch from the largest face beside it."""
    mw = obj.matrix_world
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)  # glTF splits UV seams; weld to see real holes
    uv_layer = bm.loops.layers.uv.active
    todo = {e for e in bm.edges if len(e.link_faces) == 1}
    holes = []
    while todo:
        stack, loop_edges = [todo.pop()], []
        while stack:
            edge = stack.pop()
            loop_edges.append(edge)
            for v in edge.verts:
                for other in v.link_edges:
                    if other in todo:
                        todo.remove(other)
                        stack.append(other)
        if len(loop_edges) <= HOLE_MAX_EDGES and all((mw @ v.co).z > HOLE_MIN_Z for e in loop_edges for v in e.verts):
            holes.append(loop_edges)
    head = mathutils.Vector((0, 0, 1.55))
    for loop_edges in holes:
        donor = max((e.link_faces[0] for e in loop_edges), key=lambda f: f.calc_area())
        uvs = [loop[uv_layer].uv.copy() for loop in donor.loops]
        # walk the loop to get its vertices in order (holes_fill silently skips some of these)
        ring, left = [loop_edges[0].verts[0]], set(loop_edges)
        while left:
            edge = next(e for e in left if ring[-1] in e.verts)
            left.remove(edge)
            ring.append(edge.other_vert(ring[-1]))
        for face in [bm.faces.new(ring[:-1])]:
            face.normal_update()
            if face.normal.dot(mw @ face.calc_center_median() - head) < 0:
                face.normal_flip()
            for i, loop in enumerate(face.loops):
                loop[uv_layer].uv = uvs[i % len(uvs)]
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    print(f"HOLES filled={len(holes)}")


def coat_positions(obj, base):
    """Positions of coat vertices below the waist, picked by texture colour (teal cloth, mustard lining),
    plus the trim they surround. Keyed by rounded position so UV-seam duplicates stay together."""
    mesh, size = obj.data, base.shape[0]
    uv = mesh.uv_layers.active.data
    key = [tuple(np.round(np.array(obj.matrix_world @ v.co), 4)) for v in mesh.vertices]
    colours = {}
    for loop in mesh.loops:
        u, v = uv[loop.index].uv
        colours.setdefault(key[loop.vertex_index], []).append(base[int(v * size) % size, int(u * size) % size, :3])
    cloth, other = set(), set()
    for k, c in colours.items():
        if k[2] >= COAT_TOP or k[2] < COAT_JOINTS[-1] - 0.05:
            continue
        h, s, v = colorsys.rgb_to_hsv(*np.median(c, 0))
        if (0.42 < h < 0.60 and s > 0.3) or (0.08 < h < 0.16 and s > 0.5 and v > 0.2):
            cloth.add(k)
        else:
            other.add(k)
    near = {}
    for e in mesh.edges:
        a, b = key[e.vertices[0]], key[e.vertices[1]]
        near.setdefault(a, set()).add(b)
        near.setdefault(b, set()).add(a)
    # trim, braid and shaded folds: anything mostly surrounded by coat moves with it
    for _ in range(4):
        grown = {k for k in other if len(near.get(k, set()) & cloth) * 2 >= len(near.get(k, ()))}
        cloth |= grown
        other -= grown
    return key, cloth


def smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def add_coat_chains(arm, obj, base):
    key, coat = coat_positions(obj, base)
    pts = np.array(sorted(coat))
    axis = arm.data.bones["Hips"].head_local
    quads = {"fl": (1, -1), "fr": (-1, -1), "bl": (1, 1), "br": (-1, 1)}  # sign of x, y from the hip axis
    joints = {}
    for name, (sx, sy) in quads.items():
        quad = pts[((pts[:, 0] - axis.x) * sx > 0) & ((pts[:, 1] - axis.y) * sy > 0)]
        joints[name] = []
        for z in COAT_JOINTS:
            band = quad[np.argsort(np.abs(quad[:, 2] - z))[:40]]
            joints[name].append(mathutils.Vector((float(np.median(band[:, 0])), float(np.median(band[:, 1])), z)))
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, p in joints.items():
        parent = arm.data.edit_bones["Hips"]
        for i in range(3):
            bone = arm.data.edit_bones.new(f"coat_tail_{name}_{i + 1:02d}")
            bone.head, bone.tail, bone.parent = p[i], p[i + 1], parent
            parent = bone
    bpy.ops.object.mode_set(mode="OBJECT")

    groups = {f"{n}_{i}": obj.vertex_groups.new(name=f"coat_tail_{n}_{i + 1:02d}") for n in quads for i in range(3)}
    mids = [(COAT_JOINTS[i] + COAT_JOINTS[i + 1]) / 2 for i in range(3)]
    weighted = 0
    for v in obj.data.vertices:
        k = key[v.index]
        if k not in coat:
            continue
        x, y, z = k
        share = COAT_SHARE * smooth((COAT_TOP - z) / (COAT_TOP - mids[1]))
        if share <= 0.0:
            continue
        for g in v.groups:
            g.weight *= 1.0 - share
        left, front = smooth((x - axis.x + 0.12) / 0.24), smooth((axis.y - y + 0.10) / 0.20)
        around = {"fl": left * front, "fr": (1 - left) * front, "bl": left * (1 - front), "br": (1 - left) * (1 - front)}
        down = np.interp(z, mids[::-1], [2.0, 1.0, 0.0])  # fractional chain bone index at this height
        for name, a in around.items():
            for i in range(3):
                w = share * a * max(0.0, 1.0 - abs(down - i))
                if w > 0.01:
                    groups[f"{name}_{i}"].add([v.index], w, "REPLACE")
        weighted += 1
    print(f"COAT vertices={weighted}")
    return key, coat


def leg_distance(arm, p):
    """Distance from a point to the nearest thigh or shin bone."""
    best = 9.0
    for side in ("Left", "Right"):
        for top, end in ((side + "UpLeg", side + "Leg"), (side + "Leg", side + "Foot")):
            a, b = arm.data.bones[top].head_local, arm.data.bones[end].head_local
            _at, t = mathutils.geometry.intersect_point_line(p, a, b)
            best = min(best, (p - a.lerp(b, min(max(t, 0.0), 1.0))).length)
    return best


def skirt_positions(arm, obj, key):
    """The largest connected shell below the waist, bar arms and hands and the stockings under the hem."""
    parent = {}

    def find(k):
        while parent.setdefault(k, k) != k:
            parent[k] = parent[parent[k]]
            k = parent[k]
        return k

    for e in obj.data.edges:
        parent[find(key[e.vertices[0]])] = find(key[e.vertices[1]])
    shells = {}
    for k in set(key):
        shells.setdefault(find(k), set()).add(k)
    arms = {g.index for g in obj.vertex_groups if "Arm" in g.name or "Hand" in g.name}
    held = {key[v.index] for v in obj.data.vertices if sum(g.weight for g in v.groups if g.group in arms) > 0.5}
    return {k for k in max(shells.values(), key=len) - held
            if k[2] < SKIRT_TOP and (k[2] > STOCKING_Z or leg_distance(arm, mathutils.Vector(k)) > LEG_CLEAR)}


def weight_skirt(arm, obj, key):
    """The skirt is one shell of large triangles with no legs under it, so its weights depend only on
    position: hips, easing towards the thighs and the coat spring chains further down. Never the shins."""
    cloth = skirt_positions(arm, obj, key)
    axis = arm.data.bones["Hips"].head_local
    names = ["Hips", "LeftUpLeg", "RightUpLeg"]
    names += [f"coat_tail_{q}_{i + 1:02d}" for q in ("fl", "fr", "bl", "br") for i in range(3)]
    groups = {n: obj.vertex_groups[n] for n in names}
    mids = [(COAT_JOINTS[i] + COAT_JOINTS[i + 1]) / 2 for i in range(3)]
    for v in obj.data.vertices:
        k = key[v.index]
        if k not in cloth:
            continue
        x, y, z = k
        down = smooth((SKIRT_TOP - z) / (SKIRT_TOP - THIGH_FULL_Z))
        thigh, spring = THIGH_SHARE * down, SPRING_SHARE * down
        left, front = smooth((x - axis.x + 0.12) / 0.24), smooth((axis.y - y + 0.10) / 0.20)
        mix = {"Hips": 1 - thigh - spring, "LeftUpLeg": thigh * left, "RightUpLeg": thigh * (1 - left)}
        along = np.interp(z, mids[::-1], [2.0, 1.0, 0.0])
        around = {"fl": left * front, "fr": (1 - left) * front, "bl": left * (1 - front), "br": (1 - left) * (1 - front)}
        for q, a in around.items():
            for i in range(3):
                mix[f"coat_tail_{q}_{i + 1:02d}"] = spring * a * max(0.0, 1.0 - abs(along - i))
        for g in [g.group for g in v.groups]:
            obj.vertex_groups[g].remove([v.index])
        top = sorted(mix.items(), key=lambda nw: -nw[1])[:4]  # glTF keeps four influences
        total = sum(w for _n, w in top)
        for n, w in top:
            groups[n].add([v.index], w / total, "REPLACE")
    print(f"SKIRT vertices={len(cloth)}")
    smooth_weights(obj, key, cloth)


def smooth_weights(obj, key, cloth):
    """Average the weights of cloth vertices with their neighbours, so that no vertex is left behind as a spike."""
    mesh = obj.data
    verts, near = {}, {}
    for v in mesh.vertices:
        verts.setdefault(key[v.index], []).append(v.index)
    for e in mesh.edges:
        a, b = key[e.vertices[0]], key[e.vertices[1]]
        near.setdefault(a, set()).add(b)
        near.setdefault(b, set()).add(a)
    weights = {k: {g.group: g.weight for g in mesh.vertices[ids[0]].groups} for k, ids in verts.items()}
    for _ in range(SMOOTH_PASSES):
        step = {}
        for k in cloth:
            mix = {}
            around = [weights[n] for n in near.get(k, ())]
            for source, share in [(weights[k], 0.5)] + [(w, 0.5 / len(around)) for w in around]:
                for group, w in source.items():
                    mix[group] = mix.get(group, 0.0) + w * share
            step[k] = mix
        weights.update(step)
    for k in cloth:
        top = sorted(weights[k].items(), key=lambda gw: -gw[1])[:4]  # glTF keeps four influences
        total = sum(w for _g, w in top)
        for i in verts[k]:
            for g in [g.group for g in mesh.vertices[i].groups]:
                obj.vertex_groups[g].remove([i])
            for group, w in top:
                obj.vertex_groups[group].add([i], w / total, "REPLACE")


def uv_at(obj, xz):
    """UV of the surface seen from the front at (x, z)."""
    inv = obj.matrix_world.inverted()
    hit, loc, _n, face = obj.ray_cast(
        inv @ mathutils.Vector((xz[0], -2, xz[1])), (inv.to_3x3() @ mathutils.Vector((0, 1, 0))).normalized())
    if not hit:
        raise SystemExit("uv_at: ray missed")
    poly = obj.data.polygons[face]
    corners = [obj.data.vertices[i].co for i in poly.vertices]
    uvs = [obj.data.uv_layers.active.data[i].uv for i in poly.loop_indices]
    mapped = mathutils.geometry.barycentric_transform(loc, *corners[:3], *[mathutils.Vector((u.x, u.y, 0)) for u in uvs[:3]])
    return (mapped.x, mapped.y)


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
    fill_hair_holes(body)
    paint_flecks(body, base, normal)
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
    weight_skirt(arm, body, add_coat_chains(arm, body, base)[0])
    add_face_shapes(body, uv_at(body, EYES[1]))  # the pupil is the darkest texel to hand
    body.name = body.data.name = "ClaraBody"
    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_animations=False, export_yup=True)


main()
