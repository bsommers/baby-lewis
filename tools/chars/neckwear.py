"""Neckline trim, collar, shirt front, waistcoat and neckwear for the MPFB characters (build_character.py).

Everything is flat geometry wrapped round the neck or projected onto the coat front, so patterns are
per-face materials (no textures). The figure faces -Y; all heights are relative to the neckline."""
import math

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

SEG = 32
AXIS_Y = -0.035      # neck centre line
FRONT_DZ = -0.022    # neckline height at throat / nape, relative to the neck_01 joint
BACK_DZ = 0.045
NECK_R = 0.13        # the neckline cut only touches faces this close to the neck axis
WHITE = "#e9e4d6"


class Neckline:
    def __init__(self, rig):
        z = rig.data.bones["neck_01"].head_local.z
        self.zf, self.zb = z + FRONT_DZ, z + BACK_DZ
        self.p0 = Vector((0, AXIS_Y - 0.06, self.zf))
        self.n = Vector((0, -(self.zb - self.zf), 0.12)).normalized()

    def near(self, co):
        return math.hypot(co.x, co.y - AXIS_Y) < NECK_R and co.z > self.zf - 0.06

    def above(self, co, margin=0.0):
        return self.near(co) and (co - self.p0).dot(self.n) > -margin

    def z_at(self, theta, r):
        """Neckline height at azimuth theta (0 = front) and radius r."""
        t = max(0.0, min(1.0, (-math.cos(theta) * r + 0.06) / 0.12))
        return self.zf + (self.zb - self.zf) * t

    def trim(self, coat):
        """Cut the coat cleanly along the neckline plane (run after decimation)."""
        bm = bmesh.new()
        bm.from_mesh(coat.data)
        faces = [f for f in bm.faces if self.near(f.calc_center_median())]
        geom = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=self.p0, plane_no=self.n, clear_outer=True)
        bm.to_mesh(coat.data)
        bm.free()


def snapshot(obj):
    """(BVH, per-vertex (co, weights)) of a mesh as it is now."""
    names = {g.index: g.name for g in obj.vertex_groups}
    verts = [v.co.copy() for v in obj.data.vertices]
    weights = [{names[g.group]: g.weight for g in v.groups} for v in obj.data.vertices]
    return BVHTree.FromPolygons(verts, [list(p.vertices) for p in obj.data.polygons]), list(zip(verts, weights))


class Builder:
    def __init__(self, line, body_snap, coat_snap, make_material, set_weights):
        self.line, self.make_material, self.set_weights = line, make_material, set_weights
        self.body_bvh, self.coat_bvh = body_snap[0], coat_snap[0]
        self.src = body_snap[1] + coat_snap[1]
        self.kd_body, self.kd_coat = self._kd(body_snap[1]), self._kd(coat_snap[1])
        self.coat_pts, self.body_pts = coat_snap[1], body_snap[1]
        self.bm = bmesh.new()
        self.mats, self.weights, self.colours = [], [], {}

    @staticmethod
    def _kd(pts):
        kd = KDTree(len(pts))
        for i, (co, _) in enumerate(pts):
            kd.insert(co, i)
        kd.balance()
        return kd

    def mat(self, colour, rough=0.7):
        if (colour, rough) not in self.colours:
            self.colours[(colour, rough)] = len(self.mats)
            self.mats.append(self.make_material(f"mat_neck{len(self.mats)}", colour, rough))
        return self.colours[(colour, rough)]

    def vert(self, co, from_body=False):
        kd, pts = (self.kd_body, self.body_pts) if from_body else (self.kd_coat, self.coat_pts)
        self.weights.append(dict(pts[kd.find(co)[1]][1]))
        return self.bm.verts.new(co)

    def grid(self, rows, colour, smooth=True, close=False):
        """rows: list of equal-length vert lists; colour(i, j) -> material index."""
        for i, (a, b) in enumerate(zip(rows, rows[1:])):
            n = len(a)
            for j in range(n if close else n - 1):
                k = (j + 1) % n
                f = self.bm.faces.new((a[j], b[j], b[k], a[k]))
                f.material_index = colour(i, j)
                f.smooth = smooth

    # ---- round the neck -----------------------------------------------------------------
    def radius(self, theta, z):
        d = Vector((math.sin(theta), -math.cos(theta), 0))
        hit = self.body_bvh.ray_cast(Vector((0, AXIS_Y, z)), d, 0.2)
        return hit[3] if hit[0] is not None else 0.07

    def band(self, levels, colour):
        """levels: list of (dz above the neckline, clearance). Radius is taken from the neck just above the line."""
        rows = []
        for dz, clear in levels:
            row = []
            for s in range(SEG):
                th = 2 * math.pi * s / SEG
                z = self.line.z_at(th, 0.065)
                rn = min(self.radius(th, z + 0.022), 0.085)
                r = rn + clear
                if dz <= 0:  # the lowest ring covers the cut edge of the coat
                    r = max(rn + clear, min(self.radius(th, z), rn + 0.03) + 0.02)
                zz = self.line.z_at(th, r) + dz
                row.append(self.vert(Vector((math.sin(th) * r, AXIS_Y - math.cos(th) * r, zz)), from_body=True))
            rows.append(row)
        self.grid(rows, lambda i, j: colour(i, j), close=True)

    # ---- on the chest -------------------------------------------------------------------
    def surface_y(self, x, z):
        best = 0.0
        for bvh in (self.body_bvh, self.coat_bvh):
            hit = bvh.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)), 2.0)
            if hit[0] is not None:
                best = min(best, hit[0].y)
        return best

    def panel(self, shape, nu, nv, colour, lift, bulge=0.0):
        """shape(u, v) -> (x, z); u across, v down, both 0..1. z is relative to the front neckline."""
        rows = []
        for i in range(nv + 1):
            row = []
            for j in range(nu + 1):
                u, v = j / nu, i / nv
                x, z = shape(u, v)
                z += self.line.zf
                # the lowest of the neighbours keeps a wide face from dipping into the cloth between its corners
                y = min(self.surface_y(x + dx, z) for dx in (-0.006, 0.0, 0.006))
                y -= lift + bulge * math.sin(math.pi * u) * math.sin(math.pi * min(1.0, v * 0.9 + 0.05))
                row.append(self.vert(Vector((x, y, z))))
            rows.append(row)
        self.grid(rows, colour)

    def strip(self, profile, colour, lift, nu=4, nv=10, bulge=0.0, cx=0.0):
        """A vertical piece: profile = [(z, half_width, centre_x), ...] from top to bottom."""
        def shape(u, v):
            z = profile[0][0] + (profile[-1][0] - profile[0][0]) * v
            for a, b in zip(profile, profile[1:]):
                if a[0] >= z >= b[0]:
                    t = (a[0] - z) / (a[0] - b[0])
                    hw = a[1] + (b[1] - a[1]) * t
                    mid = a[2] + (b[2] - a[2]) * t
                    break
            else:
                hw, mid = profile[-1][1], profile[-1][2]
            return cx + mid + (2 * u - 1) * hw, z
        self.panel(shape, nu, nv, colour, lift, bulge)

    def stud(self, x, z, r, colour, lift):
        z += self.line.zf
        at = Vector((x, self.surface_y(x, z) - lift, z))
        before = set(self.bm.verts)
        faces = set(self.bm.faces)
        bmesh.ops.create_icosphere(self.bm, subdivisions=1, radius=r)
        new = [v for v in self.bm.verts if v not in before]
        for v in new:
            v.co += at
            self.weights.append(dict(self.coat_pts[self.kd_coat.find(at)[1]][1]))
        for f in self.bm.faces:
            if f not in faces:
                f.material_index = colour

    def finish(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new("Neckwear")
        self.bm.to_mesh(me)
        self.bm.free()
        obj = bpy.data.objects.new("Neckwear", me)
        bpy.context.collection.objects.link(obj)
        for m in self.mats:
            me.materials.append(m)
        self.set_weights(obj, self.weights)
        return obj


def build(spec, line, body_snap, coat_snap, make_material, set_weights):
    """spec: the recipe's "neckwear" object. Returns one object skinned like the cloth under it."""
    b = Builder(line, body_snap, coat_snap, make_material, set_weights)
    style = spec["style"]
    main = b.mat(spec["colour"], 0.55)
    second = b.mat(spec.get("colour2", spec["colour"]), 0.55)
    white = b.mat(WHITE, 0.8)
    solid = lambda m: (lambda i, j: m)  # noqa: E731
    male = style not in ("flat_collar",)

    if male:
        # shirt front in the opening of the waistcoat
        b.strip([(0.006, 0.058, 0), (-0.09, 0.038, 0), (-0.19, 0.008, 0)], solid(white), 0.005, nu=8, nv=14)
        if "waistcoat" in spec:
            vest = b.mat(spec["waistcoat"], 0.65)
            for s in (-1, 1):
                b.strip([(0.0, 0.016, s * 0.072), (-0.09, 0.022, s * 0.058), (-0.19, 0.030, s * 0.035),
                         (-0.34, 0.040, s * 0.040)], solid(vest), 0.006, nu=3, nv=18)
            b.strip([(-0.185, 0.008, 0), (-0.22, 0.022, 0), (-0.34, 0.026, 0)], solid(vest), 0.0055, nu=4, nv=8)
            gold = b.mat("#b8923f", 0.35)
            for z in (-0.22, -0.265, -0.31):
                b.stud(0.0, z, 0.0065, gold, 0.009)
    # linen at the throat (a working man's neckerchief covers it)
    if style != "neckerchief":
        b.band([(-0.012, 0.009), (0.008, 0.008), (0.030, 0.007)], solid(white))

    if style == "four_in_hand":
        b.band([(-0.008, 0.011), (0.012, 0.010)], solid(main))
        stripes = lambda i, j: second if (i + j) % 4 < 1 else main  # noqa: E731
        b.strip([(0.004, 0.022, 0), (-0.034, 0.012, 0)], stripes, 0.014, nu=6, nv=5, bulge=0.005)
        b.strip([(-0.030, 0.012, 0), (-0.185, 0.027, 0), (-0.215, 0.002, 0)], stripes, 0.011, nu=8, nv=26)
    elif style == "ascot":
        b.band([(-0.008, 0.011), (0.017, 0.010)], solid(main))
        for s, lift in ((-1, 0.010), (1, 0.013)):
            b.strip([(-0.006, 0.018, 0), (-0.05, 0.028, s * 0.010), (-0.115, 0.034, s * 0.022),
                     (-0.15, 0.004, s * 0.026)], solid(main if s > 0 else second), lift, nu=5, nv=14, bulge=0.004)
        b.strip([(0.008, 0.026, 0), (-0.030, 0.019, 0)], solid(main), 0.018, nu=5, nv=4, bulge=0.006)
        b.stud(0.0, -0.045, 0.008, b.mat("#d8b45a", 0.25), 0.024)
    elif style == "cravat":
        b.band([(-0.008, 0.012), (0.026, 0.010)], solid(main))
        spots = lambda i, j: second if i % 3 == 1 and j % 3 == 1 else main  # noqa: E731
        b.strip([(0.010, 0.030, 0), (-0.030, 0.062, 0), (-0.085, 0.052, 0), (-0.125, 0.010, 0)],
                spots, 0.012, nu=13, nv=13, bulge=0.030)
        b.stud(0.0, -0.05, 0.010, b.mat("#e8e2cf", 0.15), 0.048)
    elif style == "bow_tie":
        b.band([(-0.008, 0.011), (0.008, 0.010)], solid(main))
        dots = lambda i, j: second if i % 3 == 1 and j % 3 == 1 else main  # noqa: E731
        for s in (-1, 1):
            b.panel(lambda u, v: (s * (0.008 + 0.072 * u), -0.016 + (0.5 - v) * (0.022 + 0.040 * u) - 0.008 * u),
                    11, 8, dots, 0.016, bulge=0.004)
        b.strip([(0.0, 0.012, 0), (-0.032, 0.012, 0)], solid(main), 0.026, nu=3, nv=3, bulge=0.004)
    elif style == "stock":
        # a tall wrapped band, flat fold at the front, white collar points standing above it
        b.band([(-0.012, 0.012), (0.012, 0.011), (0.026, 0.010)], lambda i, j: second if i == 1 and j % 2 else main)
        b.strip([(0.014, 0.045, 0), (-0.022, 0.050, 0), (-0.046, 0.030, 0)], solid(main), 0.014, nu=8, nv=6,
                bulge=0.008)
        for s in (-1, 1):
            b.strip([(0.052, 0.002, s * 0.040), (0.020, 0.016, s * 0.028)], solid(white), 0.010, nu=2, nv=3)
    elif style == "neckerchief":
        spots = lambda i, j: second if i % 3 == 1 and j % 3 == 1 else main  # noqa: E731
        b.band([(-0.012, 0.012), (0.012, 0.011), (0.028, 0.009)], lambda i, j: second if i == 1 and j % 4 == 0 else main)
        b.strip([(-0.002, 0.024, 0), (-0.040, 0.017, 0)], solid(main), 0.022, nu=5, nv=4, bulge=0.010)
        for s, lift in ((-1, 0.012), (1, 0.015)):
            b.strip([(-0.028, 0.012, s * 0.006), (-0.10, 0.038, s * 0.040), (-0.165, 0.003, s * 0.068)],
                    spots, lift, nu=10, nv=16, bulge=0.004)
    elif style == "flat_collar":
        # a woman's white turned-down collar with a brooch
        for s in (-1, 1):
            b.strip([(0.008, 0.030, s * 0.030), (-0.028, 0.040, s * 0.046), (-0.060, 0.010, s * 0.050)],
                    solid(white), 0.008, nu=6, nv=8)
        b.stud(0.0, -0.022, 0.012, main, 0.016)
    return b.finish()
