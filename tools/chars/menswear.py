"""Loose straight trousers and open-fronted coat tails for the men (build_character.py). The figure faces -Y."""
import math

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree


def _finish(name, bm, material, weights, set_weights, smooth):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    me.materials.append(material)
    set_weights(obj, weights)
    return obj


def trousers(body_snap, height, material, set_weights):
    """One loose tube per leg from the crotch to over the boot, sized to clear the leg, with a turned-in hem."""
    pts = body_snap[1]
    top, hem, seg, rows = 0.49 * height, 0.075, 20, 16
    bm = bmesh.new()
    weights = []
    for side in (1.0, -1.0):
        half = [(co, w) for co, w in pts if co.x * side > 0.004 and co.z < top + 0.03
                and sum(x for n, x in w.items() if n.startswith(("thigh", "calf", "foot", "pelvis"))) > 0.5]
        kd = KDTree(len(half))
        for i, (co, _) in enumerate(half):
            kd.insert(co, i)
        kd.balance()
        shape = []
        for j in range(rows + 1):
            z = top + (hem - top) * j / rows
            ring = [co for co, _ in half if abs(co.z - z) < 0.03]
            x0, x1 = min(p.x for p in ring), max(p.x for p in ring)
            y0, y1 = min(p.y for p in ring), max(p.y for p in ring)
            clear = 0.006 + 0.008 * min(1.0, j / 4)  # snug under the seat, loose below it
            shape.append([z, (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 + clear, (y1 - y0) / 2 + clear])
        # straight cut: the cloth never narrows faster than a line from the thigh to a wide hem
        for k, hem_r in ((3, 0.074), (4, 0.082)):
            r_top = shape[2][k]
            for j, s in enumerate(shape):
                s[k] = max(s[k], r_top + (hem_r - r_top) * j / rows)
        rings = []
        for z, cx, cy, rx, ry in shape + [shape[-1][:3] + [shape[-1][3] - 0.01, shape[-1][4] - 0.01]]:
            ring = []
            for s in range(seg):
                a = 2 * math.pi * s / seg
                co = Vector((cx + math.cos(a) * rx, cy + math.sin(a) * ry, z))
                weights.append(dict(half[kd.find(co)[1]][1]))
                ring.append(bm.verts.new(co))
            rings.append(ring)
        for r0, r1 in zip(rings, rings[1:]):
            for s in range(seg):
                bm.faces.new((r0[s], r1[s], r1[(s + 1) % seg], r0[(s + 1) % seg]))
    return _finish("Trousers", bm, material, weights, set_weights, True)


def flatten_front(obj, body_snap, height):
    """Keep the cloth over the fork no further forward than the belly."""
    front = min(co.y for co, _ in body_snap[1] if abs(co.x) < 0.04 and abs(co.z - 0.56 * height) < 0.03) - 0.006
    for v in obj.data.vertices:
        if abs(v.co.x) < 0.11 and 0.40 * height < v.co.z < 0.56 * height:
            v.co.y = max(v.co.y, front)


def trim_hem(coat, z):
    """Level the bottom edge of the body of a coat (sleeves, out to the sides, are left alone)."""
    bm = bmesh.new()
    bm.from_mesh(coat.data)
    faces = [f for f in bm.faces if abs(f.calc_center_median().x) < 0.23 and f.calc_center_median().z < z + 0.08]
    geom = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, z), plane_no=(0, 0, -1), clear_outer=True)
    bm.to_mesh(coat.data)
    bm.free()


def tails(g, coat_snap, hem_of_coat, height, material, set_weights, smoothstep):
    """The skirt of a frock coat: starts on the coat's own surface at the waist, open in front, hangs to the knee."""
    bvh = coat_snap[0]
    top, join, hem = hem_of_coat + 0.035, hem_of_coat + 0.012, g["hem_frac"] * height
    cols, rows = 28, 11
    ys = [co.y for co, _ in coat_snap[1] if abs(co.z - join) < 0.04 and abs(co.x) < 0.2]
    cy = (min(ys) + max(ys)) / 2
    bm = bmesh.new()
    rings, weights = [], []
    for j in range(rows + 1):
        t = 0.0 if j == 0 else (j - 1) / (rows - 1)
        z = top if j == 0 else join + (hem - join) * t
        gap = math.radians(g["gap_top_deg"] + (g["gap_hem_deg"] - g["gap_top_deg"]) * t)
        ring = []
        for s in range(cols + 1):
            th = gap + (2 * math.pi - 2 * gap) * s / cols
            d = Vector((math.sin(th), -math.cos(th), 0))
            hit = bvh.ray_cast(Vector((0, cy, top if j == 0 else join)), d, 0.4)
            waist = (hit[3] if hit[0] is not None else 0.15) + 0.005
            low = 1.0 / math.hypot(d.x / g["hem_rx_m"], d.y / g["hem_ry_m"])
            r = waist + max(0.0, low - waist) * t ** 0.9
            ring.append(bm.verts.new(Vector((0, cy, z)) + d * r))
            f = g.get("leg_follow", 0.6) * smoothstep((join - z) / (join - hem))
            left = smoothstep(0.5 + d.x * r / 0.24)
            weights.append({"pelvis": 1.0 - f, "thigh_l": f * left, "thigh_r": f * (1.0 - left)})
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for s in range(cols):
            bm.faces.new((r0[s], r1[s], r1[s + 1], r0[s + 1]))
    return _finish("Tails", bm, material, weights, set_weights, False)
