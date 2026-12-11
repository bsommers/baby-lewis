"""Mouth opening and face shape keys for the Meshy Clara (used by meshy_cleanup.py).

The Meshy head is one closed surface, so the lips are split along their contact line and given a dark pocket,
then the 25 shapes named in game/scripts/characters/face_shapes.gd are built from a few parameters.
Positions are metres in Blender axes (+Z up, face towards -Y) and belong to this one mesh.
"""
import math

import bmesh
import mathutils

MM = 0.001
# lip contact line, corner to corner: (x, z) of existing vertices, in mm
LIP_PATH = [(-29.8, 1465.1), (-22.9, 1463.4), (-18.6, 1462.6), (-16.8, 1463.4), (-11.7, 1463.4), (-5.6, 1464.3),
            (0.4, 1464.3), (5.6, 1464.3), (11.7, 1463.4), (16.8, 1463.4), (18.6, 1461.7), (22.9, 1463.4), (29.8, 1465.1)]
MOUTH_Z, MOUTH_HALF = 1.4640, 0.0298
EYES = {1: (0.0355, 1.5360), -1: (-0.0355, 1.5362)}  # +1 is Clara's left
BROW = (0.036, 1.555)

# jaw drop, lip narrowing (fraction), pucker forward, corner widen, corner lift, press, lid closed (neg = wider),
# inner brow lift, outer brow lift. Lengths in mm. Pairs are (left, right) where a shape is lopsided.
SHAPES = {
    "viseme_sil": {}, "viseme_PP": {"press": 1.2}, "viseme_FF": {"jaw": 2.0, "press": 0.6, "wide": 0.8},
    "viseme_TH": {"jaw": 3.0}, "viseme_DD": {"jaw": 3.0, "wide": 1.0}, "viseme_kk": {"jaw": 4.0},
    "viseme_CH": {"jaw": 3.0, "narrow": 0.18, "pucker": 3.0}, "viseme_SS": {"jaw": 1.8, "wide": 2.5},
    "viseme_nn": {"jaw": 2.5}, "viseme_RR": {"jaw": 3.0, "narrow": 0.15, "pucker": 2.0}, "viseme_aa": {"jaw": 8.5},
    "viseme_E": {"jaw": 4.5, "wide": 3.0}, "viseme_ih": {"jaw": 3.2, "wide": 2.0},
    "viseme_oh": {"jaw": 6.5, "narrow": 0.28, "pucker": 3.5}, "viseme_ou": {"jaw": 4.0, "narrow": 0.42, "pucker": 5.0},
    "expr_smile_warm": {"wide": 4.5, "corner": 5.5, "lid": 0.18},
    "expr_smile_wry": {"wide": (4.0, 0.0), "corner": (5.0, -0.5)},
    "expr_curious": {"brow_in": (3.5, 1.0), "brow_out": (4.0, 0.5), "lid": -0.15, "jaw": 1.0},
    "expr_sceptical": {"brow_in": (-1.0, -2.0), "brow_out": (5.0, -1.5), "corner": (-1.0, 2.0), "lid": 0.15},
    "expr_shocked": {"jaw": 8.0, "narrow": 0.15, "brow_in": 5.5, "brow_out": 5.0, "lid": -0.35},
    "expr_determined": {"brow_in": -2.5, "press": 0.8, "lid": 0.15},
    "expr_angry": {"brow_in": -5.0, "brow_out": 1.0, "corner": -2.5, "press": 0.6, "lid": 0.2},
    "expr_worried": {"brow_in": 5.0, "brow_out": -1.5, "corner": -3.0},
    "blink_l": {"lid": (1.0, 0.0)}, "blink_r": {"lid": (0.0, 1.0)},
}


def smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def front(p):
    return smooth((-0.045 - p.y) / 0.03)


def lip_height(x):
    pts = [(a * MM, b * MM) for a, b in LIP_PATH]
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        if x0 <= x <= x1:
            return z0 + (z1 - z0) * (x - x0) / (x1 - x0)
    return MOUTH_Z


def open_mouth(obj, dark_uv):
    """Split the lips and add a pocket behind them. Returns (lower lip and pocket indices, upper pocket indices)."""
    mw, inv = obj.matrix_world, obj.matrix_world.inverted()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # glTF splits vertices at UV seams; weld them so the lip path is one chain of edges
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    path = []
    for x, z in LIP_PATH:
        near = [v for v in bm.verts if (mw @ v.co).y < -0.06]
        v = min(near, key=lambda v: math.hypot((mw @ v.co).x - x * MM, (mw @ v.co).z - z * MM))
        p = mw @ v.co
        if math.hypot(p.x - x * MM, p.z - z * MM) > 0.4 * MM:
            raise SystemExit(f"lip path: no vertex at ({x}, {z})")
        path.append(v)
    edges = []
    for a, b in zip(path, path[1:]):
        edge = bm.edges.get((a, b))
        if edge is None:
            raise SystemExit("lip path: missing edge")
        edges.append(edge)
    positions = [mw @ v.co for v in path]
    bmesh.ops.split_edges(bm, edges=edges)
    bm.verts.ensure_lookup_table()

    def copy_at(p, lower):
        found = [v for v in bm.verts if (mw @ v.co - p).length < 1e-5 and v.link_faces]
        if len(found) == 1:
            return found[0]
        height = lambda v: sum((mw @ f.calc_center_median()).z for f in v.link_faces) / len(v.link_faces)
        return (min if lower else max)(found, key=height)

    upper = [copy_at(p, False) for p in positions]
    lower = [copy_at(p, True) for p in positions]
    uv_layer, deform = bm.loops.layers.uv.active, bm.verts.layers.deform.verify()
    head = obj.vertex_groups["Head"].index

    def pocket_row(rim, dz):
        row = []
        for i, v in enumerate(rim):
            end = i in (0, len(rim) - 1)
            p = mw @ v.co + mathutils.Vector((0, 0 if end else 0.014, 0 if end else dz))
            new = v if end else bm.verts.new(inv @ p)
            if not end:
                new[deform][head] = 1.0
            row.append(new)
        return row

    upper_back, lower_back = pocket_row(upper, 0.004), pocket_row(lower, -0.004)
    for i in range(len(path) - 1):
        for quad in ((upper[i], upper[i + 1], upper_back[i + 1], upper_back[i]),
                     (lower_back[i], lower_back[i + 1], lower[i + 1], lower[i]),
                     (upper_back[i], upper_back[i + 1], lower_back[i + 1], lower_back[i])):
            verts = list(dict.fromkeys(quad))
            if len(verts) < 3:
                continue
            face = bm.faces.new(verts)
            for loop in face.loops:
                loop[uv_layer].uv = dark_uv
    bm.verts.index_update()
    interior = range(1, len(path) - 1)
    low = {lower[i].index for i in interior} | {lower_back[i].index for i in interior}
    up = {upper[i].index for i in interior} | {upper_back[i].index for i in interior}
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return low, up


def lid_offset(p, side, amount):
    """Vertical move that closes (amount 1) or widens (amount < 0) one painted eye."""
    cx, cz = EYES[side]
    u = (p.x - cx) / 0.019
    if amount == 0.0 or abs(u) >= 1.35 or p.y > -0.06:
        return 0.0
    k = max(0.0, 1 - u * u)
    top, bottom, line = cz + 0.0078 * k, cz - 0.0085 * k, cz - 0.0052 * k
    fade = smooth((1.35 - abs(u)) / 0.35)
    if amount < 0:
        near = smooth(1 - abs(p.z - top) / 0.008)
        return -amount * 0.0035 * k * near * fade
    if bottom <= p.z <= top:
        dz = line - p.z
    elif top < p.z < top + 0.013:
        dz = (line - top) * smooth(1 - (p.z - top) / 0.013)
    elif bottom - 0.007 < p.z < bottom:
        dz = (line - bottom) * smooth(1 - (bottom - p.z) / 0.007)
    else:
        return 0.0
    return dz * fade * amount


def offset(p, spec, is_lower, is_upper):
    def get(name, side):
        v = spec.get(name, 0.0)
        return v[0 if side > 0 else 1] if isinstance(v, tuple) else v

    side = 1 if p.x >= 0 else -1
    d = mathutils.Vector((0, 0, 0))
    d.z += lid_offset(p, side, get("lid", side))
    # which side of the mouth line, using the split to decide for the rim vertices
    below = is_lower or (not is_upper and p.z < lip_height(p.x))
    jaw = get("jaw", side) * MM
    if jaw and below and p.z > 1.40:
        wide = smooth(1 - (abs(p.x) / 0.048) ** 2)
        d.z -= jaw * wide * smooth((p.z - 1.405) / 0.030) * front(p)
    near = smooth(1 - math.hypot(p.x / 0.042, (p.z - MOUTH_Z) / 0.022)) * front(p)
    if near:
        d.x -= p.x * get("narrow", side) * min(1.0, near * 1.6)
        d.y -= get("pucker", side) * MM * near
        d.z += get("press", side) * MM * near * (1 if below else -1)
    corner = smooth(1 - math.hypot((p.x - side * MOUTH_HALF) / 0.022, (p.z - MOUTH_Z) / 0.018)) * front(p)
    d.x += side * get("wide", side) * MM * corner
    d.z += get("corner", side) * MM * corner
    if p.y < -0.07:
        for name, at in (("brow_in", BROW[0] - 0.019), ("brow_out", BROW[0] + 0.017)):
            w = smooth(1 - math.hypot((p.x - side * at) / 0.030, (p.z - BROW[1]) / 0.016))
            d.z += get(name, side) * MM * w
    return d


def add_face_shapes(obj, dark_uv):
    low, up = open_mouth(obj, dark_uv)
    mw, inv = obj.matrix_world, obj.matrix_world.inverted()
    base = [mw @ v.co for v in obj.data.vertices]
    obj.shape_key_add(name="Basis", from_mix=False)
    for name, spec in SHAPES.items():
        key = obj.shape_key_add(name=name, from_mix=False)
        key.value = 0.0  # exported as the default weight
        for i, p in enumerate(base):
            if p.z > 1.40 and p.y < -0.04 and abs(p.x) < 0.08:
                key.data[i].co = inv @ (p + offset(p, spec, i in low, i in up))
    print(f"FACE shapes={len(SHAPES)} lip_vertices={len(low)}+{len(up)}")
