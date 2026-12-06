"""Geometry helpers for hero characters (Blender Python + numpy). Deterministic, no randomness except explicit rng args."""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree


# ------------------------------------------------------------------ mesh from arrays
def mesh_from_arrays(name, verts, faces, loop_uvs, material=None, smooth=True):
    """verts (N,3), faces list of index tuples, loop_uvs (L,2) in face-loop order."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in verts], [], [tuple(int(i) for i in f) for f in faces])
    uv = me.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", np.asarray(loop_uvs, np.float32).ravel())
    me.update()
    if material is not None:
        me.materials.append(material)
    me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def grid_faces(R, C, wrap, flip=False):
    """quad grid; returns faces and per-loop (col, row) integer corner indices (unwrapped)."""
    nseg = C if wrap else C - 1
    faces, cr = [], []
    for i in range(R - 1):
        for j in range(nseg):
            j2 = (j + 1) % C
            a, b, c, d = i * C + j, i * C + j2, (i + 1) * C + j2, (i + 1) * C + j
            if flip:
                faces.append((a, b, c, d))
                cr += [(j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1)]
            else:
                faces.append((a, d, c, b))
                cr += [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]
    return faces, cr, nseg


def grid_mesh(name, P, wrap, uv_rect, material=None, flip=False, smooth=True):
    """P (R,C,3) points; rows go top->bottom. Default winding gives outward normals for rings built CCW from the top."""
    R, C = P.shape[:2]
    faces, cr, nseg = grid_faces(R, C, wrap, flip)
    u0, v0, u1, v1 = uv_rect
    uv = np.array([(u0 + (c / nseg) * (u1 - u0), v1 - (r / (R - 1)) * (v1 - v0)) for c, r in cr], np.float32)
    return mesh_from_arrays(name, P.reshape(-1, 3), faces, uv, material, smooth)


def join_objects(name, objs, material=None):
    """Join mesh objects (same collection) into one; returns the new object. Vertex groups merge by name."""
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    objs[0].name = name
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    out = bpy.context.view_layer.objects.active
    out.name = out.data.name = name
    return out


# ------------------------------------------------------------------ bodies
def vertex_np(obj):
    n = len(obj.data.vertices)
    a = np.empty(n * 3, np.float32)
    obj.data.vertices.foreach_get("co", a)
    return a.reshape(n, 3)


def dominant_bones(obj):
    """list of dominant group name per vertex ('' if none)."""
    names = {g.index: g.name for g in obj.vertex_groups}
    out = []
    for v in obj.data.vertices:
        best, bw = "", 0.0
        for g in v.groups:
            if g.weight > bw:
                best, bw = names[g.group], g.weight
        out.append(best)
    return out


class Envelope:
    """Polar radius envelope of a point set about a vertical axis at (0, yc). theta 0 = front (-y), +90deg = +x."""

    NB = 72

    def __init__(self, pts, yc, z_levels, band=0.018, window=5, passes=3):
        self.yc = yc
        self.zs = np.asarray(z_levels, np.float32)
        d = pts[:, :2] - np.array([0.0, yc], np.float32)
        ang = np.arctan2(d[:, 0], -d[:, 1])
        rad = np.hypot(d[:, 0], d[:, 1])
        env = np.zeros((len(self.zs), self.NB), np.float32)
        for k, z in enumerate(self.zs):
            m = np.abs(pts[:, 2] - z) < band
            e = np.zeros(self.NB, np.float32)
            if m.any():
                b = (((ang[m] + math.pi) / (2 * math.pi)) * self.NB).astype(int) % self.NB
                np.maximum.at(e, b, rad[m])
            if (e > 0).sum() < 3:
                e[:] = env[k - 1] if k else 0.1
            else:  # fill empties by circular interpolation
                idx = np.nonzero(e > 0)[0]
                xs = np.arange(self.NB)
                e = np.interp(xs, np.concatenate([idx - self.NB, idx, idx + self.NB]),
                              np.concatenate([e[idx]] * 3))
            ew = e.copy()
            for s in range(-window, window + 1):  # circular max filter
                ew = np.maximum(ew, np.roll(e, s))
            for _ in range(passes):
                ew = 0.25 * np.roll(ew, 1) + 0.5 * ew + 0.25 * np.roll(ew, -1)
            env[k] = ew
        for _ in range(2):  # smooth along z
            env[1:-1] = 0.25 * env[:-2] + 0.5 * env[1:-1] + 0.25 * env[2:]
        self.env = env

    def r(self, theta, z):
        """theta, z broadcastable arrays."""
        theta, z = np.broadcast_arrays(np.asarray(theta, np.float32), np.asarray(z, np.float32))
        fb = ((theta + math.pi) / (2 * math.pi)) * self.NB - 0.5
        b0 = np.floor(fb).astype(int)
        t = fb - b0
        b0 %= self.NB
        b1 = (b0 + 1) % self.NB
        fz = np.interp(z, self.zs, np.arange(len(self.zs)))
        k0 = np.clip(np.floor(fz).astype(int), 0, len(self.zs) - 1)
        k1 = np.clip(k0 + 1, 0, len(self.zs) - 1)
        tz = fz - k0
        e0 = self.env[k0, b0] * (1 - t) + self.env[k0, b1] * t
        e1 = self.env[k1, b0] * (1 - t) + self.env[k1, b1] * t
        return e0 * (1 - tz) + e1 * tz

    def point(self, theta, z, r):
        return np.stack([r * np.sin(theta), self.yc - r * np.cos(theta), z + 0 * r], -1)


def sstep(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ weights
def weights_dict(obj):
    names = {g.index: g.name for g in obj.vertex_groups}
    return [{names[g.group]: g.weight for g in v.groups} for v in obj.data.vertices]


def apply_weights(obj, per_vert, limit=4):
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    groups = {}
    for i, w in enumerate(per_vert):
        items = sorted(((n, x) for n, x in w.items() if x > 1e-4), key=lambda t: (-t[1], t[0]))[:limit]
        s = sum(x for _, x in items)
        if s <= 0:
            continue
        for n, x in items:
            if n not in groups:
                groups[n] = obj.vertex_groups.new(name=n)
            groups[n].add([i], x / s, "REPLACE")


class Transfer:
    """Nearest-vertex weight transfer from a skinned reference mesh."""

    def __init__(self, ref_obj, mask=None, remap=None):
        pts = vertex_np(ref_obj)
        wd = weights_dict(ref_obj)
        self.kd = KDTree(len(pts))
        self.ids = []
        for i, p in enumerate(pts):
            if mask is not None and not mask[i]:
                continue
            self.kd.insert(Vector(p), len(self.ids))
            self.ids.append(i)
        self.kd.balance()
        self.w = wd
        self.remap = remap or {}

    def get(self, p):
        _, k, _ = self.kd.find(Vector(p))
        w = {}
        for n, x in self.w[self.ids[k]].items():
            n = self.remap.get(n, n)
            w[n] = w.get(n, 0.0) + x
        return w


# ------------------------------------------------------------------ misc
def lathe(profile, seg, centre, scale=1.0, axis_tilt=0.0):
    """profile [(r, z)] -> (R,C,3) ring grid about vertical axis at centre, optional tilt about x."""
    rows = []
    for r, z in profile:
        row = []
        for s in range(seg):
            a = 2 * math.pi * s / seg
            row.append((math.sin(a) * r * scale, -math.cos(a) * r * scale, z * scale))
        rows.append(row)
    P = np.array(rows, np.float32)
    if axis_tilt:
        c, s = math.cos(axis_tilt), math.sin(axis_tilt)
        y, z = P[..., 1].copy(), P[..., 2].copy()
        P[..., 1], P[..., 2] = y * c - z * s, y * s + z * c
    return P + np.array(centre, np.float32)


def tri_count(obj):
    me = obj.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)


def multi_grid_mesh(name, grids, material=None, smooth=True):
    """grids: list of dict(P (R,C,3), wrap, rect, flip). Single mesh, verts/faces in list order (deterministic indices)."""
    verts, faces, uvs = [], [], []
    off = 0
    for g in grids:
        P = g["P"]
        R, C = P.shape[:2]
        f, cr, nseg = grid_faces(R, C, g.get("wrap", False), g.get("flip", False))
        u0, v0, u1, v1 = g["rect"]
        uvs += [(u0 + (c / nseg) * (u1 - u0), v1 - (r / (R - 1)) * (v1 - v0)) for c, r in cr]
        faces += [tuple(i + off for i in ff) for ff in f]
        verts.append(P.reshape(-1, 3))
        off += R * C
    return mesh_from_arrays(name, np.concatenate(verts), faces, np.array(uvs, np.float32), material, smooth)
