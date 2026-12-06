"""Hero-character branch of build_character.py (Clara). Called as hero_build.build(bc, ctx) from main().

Geometry plan (all metres, Y-up on export, feet at z=0 in Blender Z-up):
  Head (face + neck top + teeth/tongue, shape keys) | Body (neck, hands, visible skin) | Under (decimated torso/arms/legs, dress colour / stockings)
  Redingote = body-derived bodice+sleeves shell, Tails = 4 separate swept panels (+ lining), Cape = swept pelerine,
  Skirt = swept cone with flounce + Petticoat, Boots (body-derived), Bonnet (swept dome + brim) + Ribbons, Collar, Buttons,
  Hair (cap shell + bun + loose strands), Eyes.
"""
import json
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import hero_geo as hg
import hero_tex as ht

D2R = math.pi / 180.0

# atlas tile rects (u0, v0, u1, v1) in the 2048 body atlas
TILE_A = (0.0, 0.0, 0.5, 0.5)    # body skin + under layer (body UV)
TILE_B = (0.5, 0.0, 1.0, 0.5)    # redingote bodice/sleeves + boots (body UV)
TILE_C = (0.0, 0.5, 0.5, 1.0)    # skirt
TILE_D = (0.5, 0.5, 1.0, 1.0)    # tails, lining, cape, petticoat, bonnet, ribbons, collars, buttons


def sub(tile, r):
    """sub-rect r (fractions of tile) -> atlas rect"""
    u0, v0, u1, v1 = tile
    return (u0 + r[0] * (u1 - u0), v0 + r[1] * (v1 - v0), u0 + r[2] * (u1 - u0), v0 + r[3] * (v1 - v0))


MAT = {"skin": 0, "stocking": 1, "wool": 2, "cape": 3, "tail": 4, "lining": 5, "dress": 6, "petticoat": 7,
       "boot": 8, "horn": 9, "ribbon": 10, "bonnet": 11, "linen": 12, "pin": 13, "collar": 14}

ARM_BONES = {"upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"}
TORSO_BONES = {"pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r"}
SLEEVE_BONES = {"upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"}
FOOT_BONES = {"foot_l", "foot_r", "ball_l", "ball_r"}


def log(*a):
    print("[hero_build]", *a, flush=True)


def load_garment(DATA, recipe, kind):
    for item in recipe.get("clothing", []):
        g = json.load(open(os.path.join(DATA, "garments", item["garment"] + ".json")))
        if g["kind"] == kind:
            return g, item["colour"]
    return None, None


# ------------------------------------------------------------------ face keys
UNIT_DIR = "expression/units/caucasian"

VISEMES = {  # Oculus 15 set; weights over MPFB expression units
    "viseme_sil": {"mouth-compression": 0.10},
    "viseme_PP": {"mouth-compression": 0.85},
    "viseme_FF": {"mouth-upward-retraction": 0.55, "mouth-open": 0.12, "mouth-retraction": 0.25},
    "viseme_TH": {"mouth-open": 0.22, "mouth-parling": 0.35},
    "viseme_DD": {"mouth-open": 0.25, "mouth-parling": 0.30},
    "viseme_kk": {"mouth-open": 0.32, "mouth-part-later": 0.25},
    "viseme_CH": {"mouth-pursing": 0.45, "mouth-protusion": 0.40, "mouth-open": 0.16},
    "viseme_SS": {"mouth-corner-puller": 0.40, "mouth-open": 0.10, "mouth-parling": 0.45},
    "viseme_nn": {"mouth-open": 0.16, "mouth-parling": 0.22},
    "viseme_RR": {"mouth-pursing": 0.35, "mouth-open": 0.20, "mouth-protusion": 0.20},
    "viseme_aa": {"mouth-open": 1.00},
    "viseme_E": {"mouth-open": 0.45, "mouth-corner-puller": 0.55},
    "viseme_ih": {"mouth-open": 0.35, "mouth-corner-puller": 0.30},
    "viseme_oh": {"mouth-open": 0.60, "mouth-pursing": 0.60, "mouth-protusion": 0.35},
    "viseme_ou": {"mouth-open": 0.25, "mouth-pursing": 1.00, "mouth-protusion": 0.50},
}
# (unit weights, optional side asymmetry {"mouth-corner-puller": ("R", 0.25)})
EXPRESSIONS = {
    "expr_smile_warm": {"mouth-corner-puller": 0.95, "mouth-elevation": 0.25, "eye-LSIDE-closure": 0.18, "eye-RSIDE-closure": 0.18},
    "expr_smile_wry": {"mouth-corner-puller": 0.7, "eyebrows-RSIDE-up": 0.8, "_side": {"mouth-corner-puller": ("R", 0.2)}},
    "expr_curious": {"eyebrows-LSIDE-up": 0.55, "eyebrows-RSIDE-up": 0.55, "eye-LSIDE-opened-up": 0.35, "eye-RSIDE-opened-up": 0.35},
    "expr_sceptical": {"eye-LSIDE-slit": 0.55, "eyebrows-RSIDE-up": 0.85, "eyebrows-LSIDE-down": 0.45, "mouth-compression": 0.25},
    "expr_shocked": {"eyebrows-LSIDE-up": 1.0, "eyebrows-RSIDE-up": 1.0, "eye-LSIDE-opened-up": 1.0, "eye-RSIDE-opened-up": 1.0, "mouth-open": 0.7},
    "expr_determined": {"eyebrows-LSIDE-down": 0.9, "eyebrows-RSIDE-down": 0.9, "mouth-compression": 0.55, "eye-LSIDE-slit": 0.2, "eye-RSIDE-slit": 0.2},
    "expr_angry": {"eyebrows-LSIDE-down": 1.0, "eyebrows-RSIDE-down": 1.0, "mouth-compression": 0.45, "nose-LSIDE-dilatation": 0.8, "nose-RSIDE-dilatation": 0.8, "eye-LSIDE-slit": 0.3, "eye-RSIDE-slit": 0.3},
    "expr_worried": {"eyebrows-LSIDE-inner-up": 1.0, "eyebrows-RSIDE-inner-up": 1.0, "mouth-depression": 0.45, "mouth-compression": 0.2},
    "blink_l": {"eye-LSIDE-closure": 1.0},
    "blink_r": {"eye-RSIDE-closure": 1.0},
}


def unit_path(name):
    import bl_ext.user_default.mpfb as M
    return os.path.join(os.path.dirname(M.__file__), "data", "targets", UNIT_DIR, name + ".target.gz")


UNIT_NAMES = sorted({u for d in list(VISEMES.values()) + list(EXPRESSIONS.values()) for u in d if not u.startswith("_")})


def expand_unit(name, side_of):
    """'eye-LSIDE-closure' -> real file name given the 'left'/'right' semantic of the character (+x = character left)."""
    return name.replace("LSIDE", side_of["L"]).replace("RSIDE", side_of["R"])


def real_unit_names():
    out = set()
    for d in list(VISEMES.values()) + list(EXPRESSIONS.values()):
        for u in d:
            if u.startswith("_"):
                continue
            if "SIDE" in u:
                out.add(u.replace("LSIDE", "left").replace("RSIDE", "left"))
                out.add(u.replace("LSIDE", "right").replace("RSIDE", "right"))
            else:
                out.add(u)
    return sorted(out)


def add_unit_keys(body, TargetService):
    for u in real_unit_names():
        TargetService.load_target(body, unit_path(u), weight=0.0, name="u_" + u)


def enlarge_eyes(body, lm_raw, body_idx, pct):
    """scripted shape: scale the eye-opening vertices about the eye centre (full inside 14 mm, smooth falloff to 34 mm)."""
    s = pct / 100.0
    me = body.data
    n = 0
    for side in ("l", "r"):
        c = Vector(lm_raw["helper-%s-eye" % side])
        for i in body_idx:
            v = me.vertices[i]
            d = v.co - c
            dist = math.hypot(d.x, d.z)
            if dist > 0.034 or v.co.y > c.y + 0.004:
                continue
            f = 1.0 - hg.sstep(dist, 0.014, 0.034)
            v.co.x += d.x * s * float(f)
            v.co.z += d.z * s * float(f)
            n += 1
    log("eyes enlarged by %g%% (%d vertices moved)" % (pct, n))


def bake_face_keys(head, side_of_xsign):
    """Replace the raw unit shape keys on `head` by the named viseme/expression keys (combined deltas)."""
    me = head.data
    kb = me.shape_keys.key_blocks
    n = len(me.vertices)
    base = np.empty(n * 3, np.float32)
    kb[0].data.foreach_get("co", base)
    base = base.reshape(-1, 3)
    deltas = {}
    xs = base[:, 0]
    for k in kb[1:]:
        a = np.empty(n * 3, np.float32)
        k.data.foreach_get("co", a)
        deltas[k.name[2:]] = a.reshape(-1, 3) - base
    # laterality: which x side does each left/right unit move?
    side_of = {}
    for lr in ("left", "right"):
        d = deltas.get("eye-%s-closure" % lr)
        m = np.linalg.norm(d, axis=1) > 1e-6
        side_of[lr] = "+x" if xs[m].mean() > 0 else "-x"
    # character left = +x. unit "left" works on +x?
    if side_of["left"] == "+x":
        sides = {"L": "left", "R": "right"}
    else:
        sides = {"L": "right", "R": "left"}
    log("unit laterality", side_of, "->", sides)
    for k in list(kb)[1:]:
        head.shape_key_remove(k)
    out_names = []
    for name, spec in list(VISEMES.items()) + list(EXPRESSIONS.items()):
        d = np.zeros_like(base)
        asym = spec.get("_side", {})
        for u, w in spec.items():
            if u.startswith("_"):
                continue
            un = expand_unit(u, sides)
            dl = deltas[un] * w
            if u in asym:
                side, other = asym[u]
                keep = (xs < 0) if side == "R" else (xs > 0)  # R = character right = -x
                f = np.where(keep, 1.0, other)[:, None]
                dl = dl * f
            d += dl
        sk = head.shape_key_add(name=name, from_mix=False)
        sk.data.foreach_set("co", (base + d).ravel())
        sk.value = 0.0
        out_names.append(name)
    return out_names


# ------------------------------------------------------------------ helpers
def ell_r(theta, rx, ry):
    return rx * ry / np.sqrt((ry * np.sin(theta)) ** 2 + (rx * np.cos(theta)) ** 2)


def offset_normals(obj, d, clamp_floor=False):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * d
        if clamp_floor and v.co.z < 0.0:
            v.co.z = 0.0
    bm.to_mesh(obj.data)
    bm.free()


def remap_uv(obj, rect, ukey=None):
    """map the object's existing UV (0..1) into atlas rect."""
    uv = obj.data.uv_layers["UVMap"].data
    n = len(uv)
    a = np.empty(n * 2, np.float32)
    uv.foreach_get("uv", a)
    a = a.reshape(-1, 2)
    a[:, 0] = rect[0] + a[:, 0] * (rect[2] - rect[0])
    a[:, 1] = rect[1] + a[:, 1] * (rect[3] - rect[1])
    uv.foreach_set("uv", a.ravel())


def smooth_boots(boots, gk):
    """round off the toe separation: Laplacian smoothing of the vertices below the ankle, flat sole."""
    bm = bmesh.new()
    bm.from_mesh(boots.data)
    zt = gk.get("smooth_below_m", 0.11)
    verts = [v for v in bm.verts if v.co.z < zt]
    bmesh.ops.smooth_vert(bm, verts=verts, factor=0.6, mirror_clip_x=False, mirror_clip_y=False, mirror_clip_z=False,
                          clip_dist=0.0, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for _ in range(gk.get("smooth_iters", 12)):
        bmesh.ops.smooth_vert(bm, verts=verts, factor=0.5, mirror_clip_x=False, mirror_clip_y=False, mirror_clip_z=False,
                              clip_dist=0.0, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for v in bm.verts:
        if v.co.z < 0.014:
            v.co.z = max(0.0, v.co.z - 0.004)
    bm.to_mesh(boots.data)
    bm.free()


def set_mat(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def angdiff(a, b):
    d = (a - b + math.pi) % (2 * math.pi) - math.pi
    return np.abs(d)


def strip_mesh(name, path, widths, normal_hint, uv_rect, mat, cols=3):
    """ribbon along `path` (N,3) with width per point; cross direction from normal_hint x tangent. returns object"""
    path = np.asarray(path, np.float32)
    N = len(path)
    P = np.zeros((N, cols, 3), np.float32)
    for i in range(N):
        t = path[min(i + 1, N - 1)] - path[max(i - 1, 0)]
        t /= np.linalg.norm(t) + 1e-9
        s = np.cross(t, normal_hint)
        s /= np.linalg.norm(s) + 1e-9
        for j in range(cols):
            P[i, j] = path[i] + s * widths[i] * (j / (cols - 1) - 0.5)
    return hg.grid_mesh(name, P, False, uv_rect, mat, flip=False, smooth=True)


def both_sides(name, ob, mat, shift=0.0):
    """return a flipped duplicate of ob (inside surface) joined with ob."""
    dup = ob.copy()
    dup.data = ob.data.copy()
    bpy.context.collection.objects.link(dup)
    bm = bmesh.new()
    bm.from_mesh(dup.data)
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    if shift:
        bm.normal_update()
        for v in bm.verts:
            v.co -= v.normal * shift * -1.0
    bm.to_mesh(dup.data)
    bm.free()
    return hg.join_objects(name, [ob, dup])


def new_bone(eb, name, head, tail, parent, connect=False):
    b = eb.new(name)
    b.head, b.tail = tuple(float(x) for x in head), tuple(float(x) for x in tail)
    b.parent = parent
    b.use_connect = connect
    b.use_deform = True
    return b


# ------------------------------------------------------------------ main
def build(bc, C):
    recipe, rng, args, body, rig = C["recipe"], C["rng"], C["args"], C["body"], C["rig"]
    DATA = C["DATA"]
    H = recipe["body"]["height_m"]
    hero = recipe["hero"]
    out_dir = os.path.dirname(os.path.abspath(args.out))
    tex_dir = os.path.join(out_dir, hero.get("tex_dir", "clara"))
    os.makedirs(tex_dir, exist_ok=True)
    seed = recipe["seed"]
    helper = C["helper_idx"]
    body.name = body.data.name = "BodyScan"

    # ---- scale to height, feet at z=0 -----------------------------------------------------------
    zs = [body.data.vertices[i].co.z for i in helper["body"]]
    k = H / (max(zs) - min(zs))
    zmin = min(zs)
    body.data.transform(Matrix.Translation((0, 0, -zmin)), shape_keys=True)
    body.data.transform(Matrix.Scale(k, 4), shape_keys=True)
    bc.activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in rig.data.edit_bones:
        eb.head = (eb.head - Vector((0, 0, zmin))) * k
        eb.tail = (eb.tail - Vector((0, 0, zmin))) * k
    bpy.ops.object.mode_set(mode="OBJECT")
    lm = {n: (Vector(p) - Vector((0, 0, zmin))) * k for n, p in C["lm"].items()}
    log("height scale %.4f (raw body z %.4f..%.4f) eye raw z %.4f" % (k, zmin, max(zs), C["lm"]["helper-l-eye"].z))
    bh = {b.name: np.array(b.head_local) for b in rig.data.bones}
    bt = {b.name: np.array(b.tail_local) for b in rig.data.bones}
    deform_names = {bn.name for bn in rig.data.bones if bn.use_deform}
    bc.clean_and_limit(body, deform_names)

    mats = {n: bc.make_material(n, c, r) for n, c, r in [
        ("mat_body", "#808080", 0.8), ("mat_head", recipe["skin"]["tone"], 0.55), ("mat_mouth", "#C06060", 0.4),
        ("mat_hair", recipe["hair"]["colour"], 0.5), ("mat_eye", "#FFFFFF", 0.1)]}

    # ---- split the scanned mesh ------------------------------------------------------------------
    dom = hg.dominant_bones(body)
    me = body.data
    P0 = hg.vertex_np(body)
    cls = []
    for p in me.polygons:
        vs = p.vertices
        if all(v in helper["body"] for v in vs):
            cls.append(0)
        elif all(v in helper["teeth"] for v in vs):
            cls.append(1)
        elif all(v in helper["tongue"] for v in vs):
            cls.append(2)
        else:
            cls.append(-1)
    fcen = [P0[list(p.vertices)].mean(0) for p in me.polygons]
    face_dom = []
    for p in me.polygons:
        cnt = {}
        for v in p.vertices:
            cnt[dom[v]] = cnt.get(dom[v], 0) + 1
        face_dom.append(max(sorted(cnt), key=lambda n: (cnt[n], n)))
    z_cut = float(bh["head"][2]) - 0.025

    def make_part(name, keep, keep_keys=False):
        ob = body.copy()
        ob.data = body.data.copy()
        ob.name = ob.data.name = name
        bpy.context.collection.objects.link(ob)
        for m in list(ob.modifiers):
            ob.modifiers.remove(m)
        if not keep_keys and ob.data.shape_keys:
            for kb in list(ob.data.shape_keys.key_blocks)[::-1]:
                ob.shape_key_remove(kb)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bm.faces.ensure_lookup_table()
        lay = bm.faces.layers.int.new("cls")
        for f in bm.faces:
            f[lay] = cls[f.index]
        kill = [f for f in bm.faces if not keep(f.index)]
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(ob.data)
        bm.free()
        return ob

    skin_dom = {"neck_01", "head", "hand_l", "hand_r"} | {n for n in bh if n.startswith(("index_", "middle_", "pinky_", "ring_", "thumb_"))}
    head = make_part("Head", lambda i: (cls[i] == 0 and fcen[i][2] > z_cut) or cls[i] in (1, 2), True)
    skin = make_part("Body", lambda i: cls[i] == 0 and fcen[i][2] <= z_cut and face_dom[i] in skin_dom)
    under = make_part("Under", lambda i: cls[i] == 0 and fcen[i][2] <= z_cut and face_dom[i] not in skin_dom and not (face_dom[i] in (FOOT_BONES | {"calf_l", "calf_r"}) and fcen[i][2] < hero.get("boot_height_m", 0.17) + 0.02))
    ref = make_part("BodyRef", lambda i: cls[i] == 0 and fcen[i][2] <= z_cut)
    boots_h = hero.get("boot_height_m", 0.17)
    boots = make_part("Boots", lambda i: cls[i] == 0 and fcen[i][2] < boots_h and face_dom[i] in (FOOT_BONES | {"calf_l", "calf_r"}))
    redg = make_part("Redingote", lambda i: cls[i] == 0 and (
        (face_dom[i] in TORSO_BONES and 1.0 <= fcen[i][2] <= 1.372) or face_dom[i] in SLEEVE_BONES))
    pcls = head.data.attributes["cls"].data
    hmat = np.array([pcls[i].value for i in range(len(head.data.polygons))])
    for i, poly in enumerate(head.data.polygons):
        poly.material_index = 1 if hmat[i] in (1, 2) else 0
    head.data.materials.clear()
    head.data.materials.append(mats["mat_head"])
    head.data.materials.append(mats["mat_mouth"])
    for o in (head, skin, under, ref, boots, redg):
        if "cls" in o.data.attributes:
            o.data.attributes.remove(o.data.attributes["cls"])
    log("split tris head %d body %d under %d redingote %d boots %d" % tuple(hg.tri_count(o) for o in (head, skin, under, redg, boots)))

    ref_pts = hg.vertex_np(ref)
    ref_dom = hg.dominant_bones(ref)
    arm_like = np.array([d in ARM_BONES or d.startswith(("index_", "middle_", "pinky_", "ring_", "thumb_")) for d in ref_dom])
    low_arm = np.array([d in ("lowerarm_l", "lowerarm_r") or d.startswith(("hand_", "index_", "middle_", "pinky_", "ring_", "thumb_")) for d in ref_dom])
    neck_m = np.array([d == "neck_01" for d in ref_dom])
    yc = -0.02
    zl_hips = np.linspace(0.08, 1.12, 27)
    env_h = hg.Envelope(ref_pts[~arm_like], yc, zl_hips, band=0.02, window=5)
    zl_cape = np.linspace(1.0, 1.42, 15)
    cape_mask = (~low_arm) & ~((np.array([d in ("upperarm_l", "upperarm_r") for d in ref_dom])) & (np.abs(ref_pts[:, 0]) > 0.30))
    env_c = hg.Envelope(ref_pts[cape_mask], yc, zl_cape, band=0.02, window=4)
    env_n = hg.Envelope(ref_pts[neck_m], yc, np.array([1.32, 1.36, 1.40, 1.44]), band=0.02, window=1, passes=2)
    # narrowest torso z (waist) for the log
    wz = [(float(np.ptp(ref_pts[(~arm_like) & (np.abs(ref_pts[:, 2] - z) < 0.012), 0])), z) for z in np.linspace(0.95, 1.12, 18)]
    log("waist (min torso width) z = %.3f" % min(wz)[1])

    tr_lower = hg.Transfer(ref, remap={"thigh_l": "pelvis", "thigh_r": "pelvis", "calf_l": "pelvis", "calf_r": "pelvis"})
    up_mask = [(not (d in ARM_BONES) and p[2] > 1.0) or d in ("upperarm_l", "upperarm_r") for d, p in zip(ref_dom, ref_pts)]
    tr_up = hg.Transfer(ref, mask=up_mask, remap={"upperarm_l": "clavicle_l", "upperarm_r": "clavicle_r"})

    parts = {}  # name -> (object, kind)
    # ---- redingote body shell --------------------------------------------------------------------
    gr, col_r = load_garment(DATA, recipe, "redingote")
    gp, col_p = load_garment(DATA, recipe, "pelerine")
    gd, col_d = load_garment(DATA, recipe, "dress")
    gb, col_b = load_garment(DATA, recipe, "bonnet")
    gk, col_k = load_garment(DATA, recipe, "boots")
    offset_normals(redg, gr["bodice_offset_m"])
    offset_normals(boots, gk["offset_m"], clamp_floor=True)
    smooth_boots(boots, gk)
    offset_normals(under, 0.002)
    remap_uv(skin, TILE_A)
    remap_uv(under, TILE_A)
    remap_uv(redg, TILE_B)
    remap_uv(boots, TILE_B)
    for o in (skin, under, redg, boots):
        set_mat(o, mats["mat_body"])
    parts.update({"Body": (skin, "skin"), "Under": (under, "under"), "Redingote": (redg, "wool"), "Boots": (boots, "boot")})

    zw = gd["waist_z"]
    ztop = gr["tails"]["z_top"]

    # ---- tails (4 panels) -------------------------------------------------------------------------
    T = gr["tails"]
    rows, cols = T["rows"], T["cols"]
    fg, sl, vt = T["front_gap_deg"], T["slit_deg"], T["vent_deg"]
    tt = np.linspace(0, 1, rows)

    def tail_hem(theta):
        f = (1 + np.cos(theta)) / 2
        return T["hem_back_z"] * (1 - f) + T["hem_front_z"] * f

    def tail_r(theta, z, t):
        flare = T["flare_side_m"] * (1 - np.cos(theta) ** 2 * 0) + (T["flare_back_m"] - T["flare_side_m"]) * (1 + np.cos(theta - math.pi)) / 2 * 0
        flare = T["flare_side_m"] + (T["flare_back_m"] - T["flare_side_m"]) * np.clip(-np.cos(theta), 0, 1)
        return env_h.r(theta, z) + T["clearance_m"] + flare * np.power(t, 1.25)

    panels = {"fl": (1, 0), "bl": (1, 1), "br": (-1, 1), "fr": (-1, 0)}
    panel_pts, panel_lin, panel_centre = {}, {}, {}
    for pi, tag in enumerate(["fl", "fr", "bl", "br"]):
        sgn, back = panels[tag]
        P = np.zeros((rows, cols, 3), np.float32)
        PL = np.zeros_like(P)
        for i, t in enumerate(tt):
            g_f = (fg[0] + (fg[1] - fg[0]) * t ** 1.4) * D2R
            g_s = (sl[0] + (sl[1] - sl[0]) * t) * D2R
            g_v = (vt[0] + (vt[1] - vt[0]) * t) * D2R
            if not back:
                a, b = g_f, 90 * D2R - g_s
            else:
                a, b = 90 * D2R + g_s, 180 * D2R - g_v
            th = (np.linspace(a, b, cols) * sgn)[::(1 if sgn > 0 else -1)]
            zhem = tail_hem(th)
            z = ztop + (zhem - ztop) * t
            r = tail_r(th, z, t)
            P[i] = env_h.point(th, z, r)
            PL[i] = env_h.point(th, z, r - T["lining_gap_m"])
        panel_pts[tag] = P
        panel_lin[tag] = PL
        panel_centre[tag] = (sgn * ((a + b) / 2))  # last row values fine for centre angle
    tails_obj = hg.multi_grid_mesh("Tails", [{"P": panel_pts[t], "wrap": False, "rect": sub(TILE_D, (0.25 * i, 0.5, 0.25 * (i + 1), 1.0))}
                                             for i, t in enumerate(["fl", "fr", "bl", "br"])], mats["mat_body"])
    lining_obj = hg.multi_grid_mesh("TailsLining", [{"P": panel_lin[t], "wrap": False, "flip": True, "rect": sub(TILE_D, (0.25 * i, 0.25, 0.25 * (i + 1), 0.5))}
                                                    for i, t in enumerate(["fl", "fr", "bl", "br"])], mats["mat_body"])
    parts["Tails"] = (tails_obj, "tail")
    parts["TailsLining"] = (lining_obj, "lining")

    # ---- skirt + petticoat ------------------------------------------------------------------------
    S = gd["skirt"]
    ncol = S["segments"]
    th = np.linspace(-math.pi, math.pi, ncol, endpoint=False)
    th = (th + math.pi * 0) % (2 * math.pi)
    th = np.where(th > math.pi, th - 2 * math.pi, th)
    th = np.sort(th)
    hem0 = S["hem_z"]
    fl_z = S["flounce_z"]
    zrows = list(np.linspace(zw, fl_z + 0.05, 13)) + [fl_z + 0.02, fl_z + 0.008, fl_z - 0.004, fl_z - 0.03, (fl_z + hem0) / 2, hem0]
    rw = env_h.r(th, zw) + 0.012
    rh = ell_r(th, S["hem_rx_m"], S["hem_ry_m"])

    def skirt_r(thv, z):
        s = np.clip((zw - z) / (zw - hem0), 0, 1)
        base = rw * (1 - s ** S["bell"]) + rh * (s ** S["bell"])
        r = np.maximum(base, env_h.r(thv, z) + 0.014)
        step = hg.sstep(fl_z - z, -0.004, 0.012) * 0.011
        wave = S["ruffle_amp_m"] * np.sin(S["ruffle_waves"] * thv) * hg.sstep(fl_z - z, 0.0, fl_z - hem0)
        return r + step + wave

    R = len(zrows)
    P = np.zeros((R, ncol, 3), np.float32)
    for i, z0 in enumerate(zrows):
        z = np.full(ncol, z0, np.float32)
        if i == R - 1:
            z = z + S["hem_wave_m"] * np.sin(S["ruffle_waves"] * th + 0.8)
        P[i] = env_h.point(th, z, skirt_r(th, z))
    skirt = hg.grid_mesh("Skirt", P, True, sub(TILE_C, (0, 0, 1, 1)), mats["mat_body"])
    parts["Skirt"] = (skirt, "dress")
    pz = list(np.linspace(zw - 0.06, S["petticoat"]["hem_z"] + 0.06, 10)) + [S["petticoat"]["hem_z"] + 0.02, S["petticoat"]["hem_z"]]
    Pp = np.zeros((len(pz), ncol, 3), np.float32)
    for i, z0 in enumerate(pz):
        z = np.full(ncol, z0, np.float32)
        if i == len(pz) - 1:
            z = z + 0.006 * np.sin(2 * S["ruffle_waves"] * th)
        r = skirt_r(th, np.maximum(z, hem0 + 0.01)) * S["petticoat"]["scale"] - 0.004
        Pp[i] = env_h.point(th, z, r)
    petti = hg.grid_mesh("Petticoat", Pp, True, sub(TILE_D, ht.RECT["petticoat"]), mats["mat_body"])
    parts["Petticoat"] = (petti, "petticoat")

    # ---- pelerine -----------------------------------------------------------------------------
    PC = gp["cape"]
    ncc = PC["segments"]
    thc = np.sort(np.where(np.linspace(-math.pi, math.pi, ncc, endpoint=False) > math.pi, 0, np.linspace(-math.pi, math.pi, ncc, endpoint=False)))
    f01 = (1 + np.cos(thc)) / 2
    side = np.abs(np.sin(thc))
    hem_c = PC["hem_back_z"] * (1 - f01) + PC["hem_front_z"] * f01 + (PC["hem_side_z"] - PC["hem_back_z"]) * side * (1 - 0.5 * f01) * 0
    hem_c = np.where(side > 0.5, PC["hem_side_z"], hem_c)
    hem_c = hg.sstep(side, 0.25, 0.9) * (PC["hem_side_z"] - hem_c) + hem_c
    hem_c = hem_c + PC["scallop_amp_m"] * np.sin(PC["scallops"] * thc)
    rows_c = PC["rows"]
    Pc = np.zeros((rows_c, ncc, 3), np.float32)
    for i in range(rows_c):
        t = i / (rows_c - 1)
        z = PC["z_top"] + (hem_c - PC["z_top"]) * t
        r = env_c.r(thc, z) + PC["clearance_m"] + PC["flare_m"] * t ** 1.6
        if i == 0:
            r = np.minimum(r, env_n.r(thc, 1.36) + 0.02)  # collar line hugs the neck
        Pc[i] = env_c.point(thc, z, r)
    cape = hg.grid_mesh("Cape", Pc, True, sub(TILE_D, ht.RECT["cape"]), mats["mat_body"])
    parts["Cape"] = (cape, "cape")

    # ---- collars + buttons -----------------------------------------------------------------------
    zc = [1.33, 1.355, 1.385]
    thn = np.linspace(-math.pi, math.pi, 40, endpoint=False)
    thn = np.sort(thn)
    Pcol = np.stack([env_n.point(thn, z, env_n.r(thn, z) + gr["collar"]["clearance_m"] + (0.006 if j == 2 else 0)) for j, z in enumerate([1.335, 1.36, 1.39])])
    collar = hg.grid_mesh("Collar", Pcol, True, sub(TILE_D, ht.RECT["collar"]), mats["mat_body"])
    Plin = np.stack([env_n.point(thn, z, env_n.r(thn, z) + 0.006 + (0.004 if j == 2 else 0)) for j, z in enumerate([1.365, 1.385, 1.41])])
    linen = hg.grid_mesh("LinenCollar", Plin, True, sub(TILE_D, ht.RECT["linen"]), mats["mat_body"])
    # buttons: front centreline of the redingote
    rp = hg.vertex_np(redg)
    btn = []
    B = gr["buttons"]
    for j in range(B["count"]):
        zb = B["z_top"] + (B["z_bottom"] - B["z_top"]) * j / (B["count"] - 1)
        m = (np.abs(rp[:, 0]) < 0.012) & (np.abs(rp[:, 2] - zb) < 0.012) & (rp[:, 1] < yc)
        y0 = float(rp[m, 1].min()) if m.any() else -0.12
        prof = [(0.0, 0.0045), (0.0035, 0.0043), (0.0065, 0.0028), (0.0078, 0.0005), (0.0078, 0.0)]
        seg = 10
        Pb = np.zeros((len(prof), seg, 3), np.float32)
        for a_i, (rr, dd) in enumerate(prof):
            for s in range(seg):
                a = 2 * math.pi * s / seg
                Pb[a_i, s] = (rr * math.cos(a), y0 - dd + 0.0006, zb + rr * math.sin(a))
        btn.append(hg.grid_mesh("btn%d" % j, Pb, True, sub(TILE_D, ht.RECT["button"]), mats["mat_body"], flip=True))
    buttons = hg.join_objects("Buttons", btn)
    trim = hg.join_objects("Trim", [collar, linen, buttons])
    parts["Trim"] = (trim, "trim")

    # ---- head accessories -------------------------------------------------------------------------
    hv = hg.vertex_np(head)
    top = hv[hv[:, 2] > 1.52]
    skull = {"cx": 0.0, "cy": float((top[:, 1].min() + top[:, 1].max()) / 2), "hx": float(np.abs(top[:, 0]).max()),
             "hy": float((top[:, 1].max() - top[:, 1].min()) / 2), "ztop": float(hv[:, 2].max()), "eyez": float(lm["helper-l-eye"].z)}
    log("skull", {a: round(b, 4) for a, b in skull.items()})
    hair_obj = build_hair(bc, C, head, hv, skull, mats, rng, hero)
    bonnet, ribbons, ribbon_info = build_bonnet(gb, skull, mats, lm)
    parts["Bonnet"] = (bonnet, "bonnet")
    parts["Ribbons"] = (ribbons, "ribbon")
    parts["Hair"] = (hair_obj, "hair")
    eyes = build_eyes(lm, C, mats, k, zmin)
    parts["Eyes"] = (eyes, "eye")
    parts["Head"] = (head, "head")

    # ---- budgets / decimate the hidden under layer ----------------------------------------------
    budget = recipe["budgets"]["tris"]
    others = sum(hg.tri_count(o) for n, (o, kd) in parts.items() if n != "Under")
    tgt = max(2500, int((budget - others) * 0.97))
    bc.decimate_to(under, tgt)
    log("under tris -> %d (others %d)" % (hg.tri_count(under), others))
    bpy.data.objects.remove(ref)

    # ---- bones -------------------------------------------------------------------------------------
    springs = {}
    bc.activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    # tails: 3-bone chain per panel
    for tag in ["fl", "fr", "bl", "br"]:
        sgn, back = panels[tag]
        a_c = (45 * D2R if not back else 135 * D2R) * sgn
        zh = float(tail_hem(a_c))
        pts = []
        for j in range(4):
            tj = j / 3
            z = ztop + (zh - ztop) * tj
            pts.append(env_h.point(a_c, z, tail_r(a_c, z, tj) * 0.96 - 0.01))
        prev = eb["pelvis"]
        for j in range(3):
            b = new_bone(eb, "coat_tail_%s_%02d" % (tag, j + 1), pts[j], pts[j + 1], prev, connect=(j > 0))
            prev = b
    # skirt ring: single bones
    nsk = gd["skirt"]["ring_bones"]
    for i in range(nsk):
        a = 2 * math.pi * i / nsk
        a = a if a <= math.pi else a - 2 * math.pi
        hd = env_h.point(a, 0.97, float(env_h.r(a, 0.97)) * 0.9)
        tl = env_h.point(a, 0.16, float(skirt_r(np.array([a]), np.array([0.16]))[0]) * 0.93)
        new_bone(eb, "skirt_%02d" % (i + 1), hd, tl, eb["pelvis"])
    # ribbon tails
    for tag, info in ribbon_info.items():
        prev = eb["head"]
        for j in range(2):
            b = new_bone(eb, "ribbon_%s_%02d" % (tag, j + 1), info["pts"][j], info["pts"][j + 1], prev, connect=(j > 0))
            prev = b
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.data.objects.remove(body)
    bpy.context.view_layer.update()
    bone_pos = {b.name: (np.array(b.head_local), np.array(b.tail_local)) for b in rig.data.bones}

    # ---- weights ----------------------------------------------------------------------------------
    def per_vertex(obj, fn):
        pv = hg.vertex_np(obj)
        return [fn(p) for p in pv]

    # tails
    pv = hg.vertex_np(tails_obj)
    per = []
    npan = rows * cols
    for idx, p in enumerate(pv):
        tag = ["fl", "fr", "bl", "br"][idx // npan]
        i_row = (idx % npan) // cols
        t = tt[i_row]
        w = tr_lower.get(p)
        sc = 1.0 - hg.sstep(t, 0.0, 0.28) * 0.97
        w = {n: x * sc for n, x in w.items()}
        ch = 1.0 - sc
        cs = [max(0.0, 1 - abs(t - c) / (1 / 3.0)) for c in (1 / 6.0, 0.5, 5 / 6.0)]
        tot = sum(cs) or 1.0
        for j in range(3):
            w["coat_tail_%s_%02d" % (tag, j + 1)] = ch * cs[j] / tot
        per.append(w)
    hg.apply_weights(tails_obj, per)
    # lining uses the same weights (same grid order)
    hg.apply_weights(lining_obj, per)
    # skirt / petticoat
    nbn = nsk

    def skirt_w(p):
        w = tr_lower.get(p)
        z = p[2]
        a = math.atan2(p[0], -(p[1] - yc))
        h = float(hg.sstep((zw - z) / (zw - 0.60), 0.0, 1.0))
        w = {n: x * (1 - h) for n, x in w.items()}
        bs = []
        for i in range(nbn):
            ai = 2 * math.pi * i / nbn
            d = float(angdiff(a, ai))
            bs.append(max(0.0, 1 - d / (2 * math.pi / nbn)))
        tot = sum(bs) or 1.0
        for i in range(nbn):
            w["skirt_%02d" % (i + 1)] = h * bs[i] / tot
        return w

    hg.apply_weights(skirt, per_vertex(skirt, skirt_w))
    hg.apply_weights(petti, per_vertex(petti, skirt_w))
    # cape: light, torso only
    def cape_w(p):
        w = tr_up.get(p)
        return w

    hg.apply_weights(cape, per_vertex(cape, cape_w))
    tr_redg = hg.Transfer(redg)
    hg.apply_weights(trim, [dict(tr_up.get(p)) if p[1] > yc - 0.2 else tr_up.get(p) for p in hg.vertex_np(trim)])
    # head-attached
    for n, o in (("Hair", hair_obj), ("Eyes", eyes), ("Bonnet", bonnet)):
        hg.apply_weights(o, [{"head": 1.0}] * len(o.data.vertices))
    # ribbons: anchored ends follow the head, hanging tails follow the chain
    rv = hg.vertex_np(ribbons)
    per = []
    for idx, p in enumerate(rv):
        w = {"head": 1.0}
        for tag, info in ribbon_info.items():
            lo, hi = info["vrange"]
            if lo <= idx < hi:
                j = idx - lo
                row = info["row_of"][j]
                f = row
                if f <= 0:
                    w = {"head": 1.0}
                else:
                    c1, c2 = max(0.0, 1 - abs(f - 0.33) / 0.5), max(0.0, 1 - abs(f - 1.0) / 0.5)
                    s = c1 + c2 or 1.0
                    hh = 1.0 - hg.sstep(f, 0.0, 0.25)
                    w = {"head": hh, "ribbon_%s_01" % tag: (1 - hh) * c1 / s, "ribbon_%s_02" % tag: (1 - hh) * c2 / s}
        per.append(w)
    hg.apply_weights(ribbons, per)
    # head, body, under, redingote, boots: already weighted by inheritance; limit to deform names
    for o in (head, skin, under, redg, boots):
        bc.clean_and_limit(o, deform_names | {b.name for b in rig.data.bones})
    # buttons weights come from trim transfer (above)

    # ---- face shape keys ------------------------------------------------------------------------
    key_names = bake_face_keys(head, None)

    # ---- UVs for head / hair / eyes ----------------------------------------------------------------
    head_uv = prepare_head_uv(head)
    # ---- textures -----------------------------------------------------------------------------------
    ctx = {"lm": lm, "bh": bh, "bt": bt, "skull": skull, "seed": seed, "hero": hero, "recipe": recipe,
           "tex_dir": tex_dir, "parts": parts, "MAT": MAT, "head_uv": head_uv, "boots_h": boots_h,
           "tiles": {"A": TILE_A, "B": TILE_B, "C": TILE_C, "D": TILE_D}}
    tex_files = ht.bake_all(ctx, mats)

    # ---- finalise & export ------------------------------------------------------------------------
    allobj = [(n, o) for n, (o, kd) in parts.items()]
    for n, o in allobj:
        smooth = True
        o.data.polygons.foreach_set("use_smooth", [smooth] * len(o.data.polygons))
        o.data.update()
        bc.add_armature_mod(o, rig)
        o.matrix_parent_inverse = rig.matrix_world.inverted()
    if len(rig.data.bones) > recipe["budgets"]["bones"]:
        log("BONE BUDGET EXCEEDED", len(rig.data.bones))
        raise SystemExit(3)
    report = {
        "id": recipe["id"], "seed": recipe["seed"], "height_m": H,
        "tris": {n: hg.tri_count(o) for n, o in allobj},
        "bones": len(rig.data.bones),
        "chains": {"tails": ["coat_tail_%s" % t for t in ("fl", "fr", "bl", "br")], "skirt": ["skirt_%02d" % (i + 1) for i in range(nsk)],
                   "ribbons": ["ribbon_%s" % t for t in ribbon_info]},
        "shape_keys": key_names, "textures": tex_files,
    }
    report["tris_total"] = sum(report["tris"].values())
    log("report", json.dumps(report))
    if report["tris_total"] > budget:
        log("TRI BUDGET EXCEEDED")
        raise SystemExit(3)
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(args.out), export_format="GLB", use_selection=False,
        export_skins=True, export_animations=False, export_yup=True, export_apply=False,
        export_image_format="NONE", export_cameras=False, export_lights=False, export_morph=True,
        export_morph_normal=False, export_extras=False, export_def_bones=False, export_all_influences=False,
        will_save_settings=False)
    json.dump(report, open(os.path.splitext(args.out)[0] + ".build.json", "w"), indent=1, sort_keys=True)
    ht.write_glb_import(os.path.abspath(args.out), os.path.abspath(os.path.join(out_dir, "..", "..")))
    if args.blend_out:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.blend_out), compress=False)
    log("wrote", args.out)


# ------------------------------------------------------------------ head accessories
HAIRLINE = [(0, 0.052), (40, 0.046), (70, 0.026), (95, -0.004), (125, -0.045), (180, -0.095)]  # metres above the eye centre


def hairline_z(az_deg, eyez):
    xs = [a for a, _ in HAIRLINE]
    ys = [z for _, z in HAIRLINE]
    return eyez + float(np.interp(abs(az_deg), xs, ys))


def nearest_push(p, pts, dist):
    d = pts - p
    i = int(np.argmin((d * d).sum(1)))
    n = p - pts[i]
    L = np.linalg.norm(n)
    if L < dist:
        p = pts[i] + (n / (L + 1e-9)) * dist
    return p


def build_hair(bc, C, head, hv, skull, mats, rng, hero):
    cy, hy, ztop = skull["cy"], skull["hy"], skull["ztop"]
    # --- scalp shell: faces of the head above the hairline
    ob = head.copy()
    ob.data = head.data.copy()
    ob.name = ob.data.name = "HairShell"
    bpy.context.collection.objects.link(ob)
    for m in list(ob.modifiers):
        ob.modifiers.remove(m)
    if ob.data.shape_keys:
        for kb in list(ob.data.shape_keys.key_blocks)[::-1]:
            ob.shape_key_remove(kb)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        az = math.degrees(math.atan2(c.x, -(c.y - cy)))
        if f.material_index != 0 or c.z < hairline_z(az, skull["eyez"]):
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * hero.get("hair_shell_m", 0.0055)
    # polar UV about the crown whorl: u = azimuth (seam at the front = centre parting), v = distance from the whorl
    W = Vector((0.0, cy + 0.45 * hy, ztop + 0.002))
    uvl = bm.loops.layers.uv.verify()
    for f in bm.faces:
        us = []
        for lp in f.loops:
            d = lp.vert.co - W
            az = math.atan2(d.x, d.y)
            u = (az + math.pi) / (2 * math.pi)
            v = math.atan2(math.hypot(d.x, d.y), -d.z) / (math.pi * 0.5 * 1.25)
            lp[uvl].uv = (u, v)
            us.append(u)
        if max(us) - min(us) > 0.5:
            for lp in f.loops:
                if lp[uvl].uv[0] < 0.5:
                    lp[uvl].uv = (lp[uvl].uv[0] + 1.0, lp[uvl].uv[1])
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.clear()
    ob.data.materials.append(mats["mat_hair"])
    # --- low bun at the nape (two interlocked coils) + loose strands
    back = float(hv[(hv[:, 2] > 1.47) & (hv[:, 2] < 1.53)][:, 1].max())
    bun_c = np.array([0.0, back + 0.010, hero.get("bun_z", 1.50)], np.float32)
    grids = []
    for q, (Rm, rm, tilt, sy) in enumerate([(0.030, 0.019, 0.0, 0.8), (0.022, 0.014, 0.9, 0.8)]):
        nm, nn = 28, 10
        Pg = np.zeros((nm + 1, nn, 3), np.float32)
        for i in range(nm + 1):
            a = 2 * math.pi * i / nm
            for j in range(nn):
                b = 2 * math.pi * j / nn
                rr = Rm + rm * math.cos(b)
                x = rr * math.cos(a)
                z = rr * math.sin(a)
                y = rm * math.sin(b) * sy
                if tilt:
                    x, z = x * math.cos(tilt) - z * math.sin(tilt), x * math.sin(tilt) + z * math.cos(tilt)
                Pg[i, j] = bun_c + np.array([x, y + 0.004 * q, z * 0.92])
        grids.append({"P": Pg, "wrap": True, "rect": (0, 0, 1, 1), "flip": True})
    bun = hg.multi_grid_mesh("Bun", [{**g, "P": g["P"][:, :]} for g in grids], mats["mat_hair"])
    # grids wrap along columns (minor ring); rows follow the coil, so strands run around the bun
    strands = []
    anchors = [(+1, 62, 1.585, "temple_l"), (-1, 62, 1.585, "temple_r"), (+1, 150, 1.50, "nape"), (-1, 95, 1.545, "ear_r")]
    for sx, az, z0, tag in anchors:
        a = az * D2R
        base = np.array([sx * math.sin(a) * skull["hx"] * 1.05, cy - math.cos(a) * hy * 1.0, z0], np.float32)
        base = nearest_push(base, hv, 0.0075)
        n = 7
        path = []
        L = 0.085 + 0.02 * rng.random()
        for i in range(n):
            t = i / (n - 1)
            p = base + np.array([sx * 0.006 * math.sin(t * 5.0 + rng.random()), -0.016 * t * (1 if tag != "nape" else -0.6), -L * t])
            path.append(nearest_push(p, hv, 0.0065))
        wid = [0.0085 * (1 - 0.75 * i / (n - 1)) for i in range(n)]
        path = np.array(path, np.float32)
        P = np.zeros((n, 3, 3), np.float32)
        for i in range(n):
            tv = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
            tv /= np.linalg.norm(tv) + 1e-9
            sv = np.cross(tv, np.array([0.0, -1.0, 0.0]))
            sv /= np.linalg.norm(sv) + 1e-9
            for j in range(3):
                P[i, j] = path[i] + sv * wid[i] * (j / 2 - 0.5)
        strands.append({"P": P, "wrap": False, "rect": (0, 0, 1, 1)})
        strands.append({"P": P + np.array([0, 0.0004, 0], np.float32), "wrap": False, "rect": (0, 0, 1, 1), "flip": True})
    st = hg.multi_grid_mesh("Strands", strands, mats["mat_hair"])
    hair = hg.join_objects("Hair", [ob, bun, st])
    return hair


def build_bonnet(gb, skull, mats, lm):
    cy, hx, hy, ztop = skull["cy"], skull["hx"], skull["hy"], skull["ztop"]
    B = gb["dome"]
    nA, nT = B["segments"], B["rows"]
    az = np.linspace(-math.pi, math.pi, nA, endpoint=False)
    az = np.sort(az)
    fr = np.clip(np.cos(az), 0, 1)
    rim_r_x = hx * B["width_scale"] * (1 + B["brim_out"] * fr ** 2)
    rim_r_y = hy * B["depth_scale"] * (1 + B["brim_out"] * fr ** 2)
    z_rim = ztop - B["rim_drop_m"] * (1 - 0.35 * fr) - B["brim_down_m"] * fr ** 2 + B["back_drop_m"] * np.clip(-np.cos(az), 0, 1)
    z_apex = ztop + B["apex_lift_m"]
    cyb = cy + B["shift_back_m"]
    P = np.zeros((nT, nA, 3), np.float32)
    for i in range(nT):
        t = i / (nT - 1)
        ph = t * math.pi / 2
        for j in range(nA):
            rx = rim_r_x[j] * math.sin(ph)
            ry = rim_r_y[j] * math.sin(ph)
            z = z_apex - (z_apex - z_rim[j]) * (1 - math.cos(ph))
            P[i, j] = (rx * math.sin(az[j]), cyb - ry * math.cos(az[j]), z)
    rect = sub(TILE_D, ht.RECT["bonnet"])
    outer = {"P": P, "wrap": True, "rect": rect}
    inner = {"P": P, "wrap": True, "rect": rect, "flip": True}
    # inner shell: shrink toward the dome centre by the thickness
    cen = np.array([0.0, cyb, ztop - 0.03], np.float32)
    Pin = cen + (P - cen) * np.array([1 - 0.035, 1 - 0.035, 1 - 0.02], np.float32)
    inner["P"] = Pin
    bon = hg.multi_grid_mesh("Bonnet", [outer, inner], mats["mat_body"])
    # ribbons
    info, grids = {}, []
    off = 0
    all_hv = np.array([[0, 0, 0]], np.float32)
    for tag, sx in (("l", 1.0), ("r", -1.0)):
        A = np.array([sx * hx * 1.02, cy + 0.012, z_rim[np.argmin(np.abs(az - sx * math.pi / 2))] - 0.008], np.float32)
        Bp = np.array([sx * hx * 0.97, cy - 0.050, 1.525], np.float32)
        Cp = np.array([sx * 0.062, -0.086, 1.462], np.float32)
        K = np.array([sx * 0.010, -0.117, 1.428], np.float32)
        T1 = K + np.array([sx * 0.012, -0.022, -0.075], np.float32)
        T2 = K + np.array([sx * 0.020, -0.050, -0.158], np.float32)
        path = []
        for a, b in ((A, Bp), (Bp, Cp), (Cp, K)):
            for s in (0.0, 0.5):
                path.append(a + (b - a) * s)
        path.append(K)
        n_anchor = len(path)
        for s in (1 / 3, 2 / 3, 1.0):
            path.append(K + (T1 - K) * (s * 1.0) if s <= 1.0 else K)
        for s in (1 / 3, 2 / 3, 1.0):
            path.append(T1 + (T2 - T1) * s)
        path = np.array(path, np.float32)
        n = len(path)
        wid = np.full(n, 0.0175, np.float32)
        wid[-3:] *= np.array([1.0, 0.95, 0.85])
        P3 = np.zeros((n, 3, 3), np.float32)
        for i in range(n):
            tv = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
            tv /= np.linalg.norm(tv) + 1e-9
            nh = np.array([sx, -0.3, 0.0])
            sv = np.cross(tv, nh)
            sv /= np.linalg.norm(sv) + 1e-9
            for j in range(3):
                P3[i, j] = path[i] + sv * wid[i] * (j / 2 - 0.5)
        ridx = np.zeros(n, np.float32)
        for i in range(n_anchor, n):
            ridx[i] = (i - (n_anchor - 1)) / float(n - n_anchor)
        grids.append({"P": P3, "wrap": False, "rect": sub(TILE_D, ht.RECT["ribbon"]), "flip": False})
        grids.append({"P": P3 + np.array([0, 0, 0], np.float32), "wrap": False, "rect": grids[-1]["rect"], "flip": True})
        info[tag] = {"pts": [K, T1, T2], "ridx": ridx, "n": n, "off": off}
        off += 2 * n * 3
    rib = hg.multi_grid_mesh("Ribbons", grids, mats["mat_body"])
    # per-vertex row param + side ranges
    for tag in ("l", "r"):
        inf = info[tag]
        lo = inf["off"]
        hi = lo + 2 * inf["n"] * 3
        rows = []
        for rep in range(2):
            for i in range(inf["n"]):
                rows += [float(inf["ridx"][i])] * 3
        inf["vrange"] = (lo, hi)
        inf["row_of"] = rows
    return bon, rib, info


def build_eyes(lm, C, mats, k, zmin):
    grids = []
    r = 0.0154
    for tag in ("l", "r"):
        c = (Vector(C["lm_eye_" + tag]) - Vector((0, 0, zmin))) * k
        nu, nv = 24, 14
        P = np.zeros((nv + 1, nu, 3), np.float32)
        UV = []
        for i in range(nv + 1):
            a = math.pi * i / nv  # angle from the front pole (-y)
            for j in range(nu):
                ph = 2 * math.pi * j / nu
                d = np.array([math.sin(a) * math.cos(ph), -math.cos(a), math.sin(a) * math.sin(ph)])
                P[i, j] = np.array([c.x, c.y, c.z]) + d * r
        grids.append({"P": P, "wrap": True, "rect": (0, 0, 1, 1), "flip": False})
    eyes = hg.multi_grid_mesh("Eyes", grids, mats["mat_eye"])
    # polar UV about the front pole
    uv = eyes.data.uv_layers["UVMap"].data
    cs = [(Vector(C["lm_eye_" + t]) - Vector((0, 0, zmin))) * k for t in ("l", "r")]
    for poly in eyes.data.polygons:
        side = 0 if poly.vertices[0] < (len(eyes.data.vertices) // 2) else 1
        for li in poly.loop_indices:
            v = eyes.data.vertices[eyes.data.loops[li].vertex_index].co
            d = (v - cs[side]) / r
            a = math.acos(max(-1.0, min(1.0, -d.y)))
            ph = math.atan2(d.z, d.x)
            rho = min(a / (math.pi / 2), 1.0) * 0.5
            uv[li].uv = (0.5 + rho * math.cos(ph), 0.5 + rho * math.sin(ph))
    return eyes


def prepare_head_uv(head):
    """normalise the head's skin UV island to the full 0..1 square; mouth faces get fixed texels. returns bbox."""
    me = head.data
    uvl = me.uv_layers["UVMap"].data
    skin_loops = [li for p in me.polygons if p.material_index == 0 for li in p.loop_indices]
    a = np.array([uvl[li].uv for li in skin_loops], np.float32)
    lo, hi = a.min(0), a.max(0)
    sc = 0.96 / (hi - lo)
    for p in me.polygons:
        for li in p.loop_indices:
            if p.material_index == 0:
                u = (np.array(uvl[li].uv) - lo) * sc + 0.02
                uvl[li].uv = (float(u[0]), float(u[1]))
            else:
                uvl[li].uv = (0.975, 0.975)
    return {"lo": lo.tolist(), "hi": hi.tolist()}
