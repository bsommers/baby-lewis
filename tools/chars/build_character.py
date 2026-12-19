"""character/v1 recipe -> rigged GLB (Blender 4.2+ with the MPFB extension).

  blender -b -P tools/chars/build_character.py -- --recipe game/data/characters/crowd_man_01.json \
          --out game/assets/characters/crowd_man_01.glb [--blend-out /path/x.blend]

Environment (project-local MPFB install, see tools/chars/README.md):
  BLENDER_USER_CONFIG / BLENDER_USER_SCRIPTS / BLENDER_USER_EXTENSIONS point at the MPFB install.
Deterministic: all randomness comes from random.Random(recipe.seed); no timestamps are written.
"""
import argparse, json, math, os, random, sys

import bpy, bmesh
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import menswear  # noqa: E402
import neckwear  # noqa: E402
import schema_validate  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
DATA = os.path.join(REPO, "game", "data", "characters")

FINGER_PREFIXES = ("index_", "middle_", "pinky_", "ring_", "thumb_")
COAT_BONES = {"pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r",
              "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "thigh_l", "thigh_r"}
TRUNK_BONES = {"pelvis", "spine_01", "spine_02"}
LEG_BONES = {"pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r"}
FOOT_BONES = {"calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"}
JITTER_TARGETS = ["nose-scale-horiz", "nose-scale-depth", "chin-height", "chin-width",
                  "mouth-scale-horiz", "head-fat", "forehead-scale-vert"]


def log(*a):
    print("[build_character]", *a, flush=True)


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--recipe", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--blend-out", default="")
    return p.parse_args(argv)


# ---------------------------------------------------------------- helpers
def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(h):
    h = h.lstrip("#")
    return tuple(srgb_to_linear(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (1.0,)


def make_material(name, hexcol, rough=0.85):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_rgba(hexcol)
    bsdf.inputs["Roughness"].default_value = rough
    return m


def age_to_slider(years):
    pts = [(1, 0.0), (11, 0.1875), (25, 0.5), (90, 1.0)]
    for (y0, s0), (y1, s1) in zip(pts, pts[1:]):
        if years <= y1:
            return s0 + (s1 - s0) * (years - y0) / (y1 - y0)
    return 1.0


def smoothstep(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def tri_count(obj):
    me = obj.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)


def activate(obj):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)


def decimate_to(obj, target_tris):
    cur = tri_count(obj)
    for m in list(obj.modifiers):
        obj.modifiers.remove(m)
    if cur <= target_tris:
        return
    mod = obj.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = max(0.02, target_tris / cur)
    mod.use_collapse_triangulate = True
    activate(obj)
    with bpy.context.temp_override(object=obj, active_object=obj):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def add_armature_mod(obj, rig):
    obj.parent = rig
    m = obj.modifiers.new("Armature", "ARMATURE")
    m.object = rig


def vg_weights(obj, v):
    return {obj.vertex_groups[g.group].name: g.weight for g in v.groups}


def set_weights(obj, per_vert):
    """per_vert: list (index-aligned) of {group_name: weight}. Limits to 4 influences and normalises."""
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    groups = {}
    for i, w in enumerate(per_vert):
        items = sorted(((n, x) for n, x in w.items() if x > 1e-4), key=lambda t: (-t[1], t[0]))[:4]
        s = sum(x for _, x in items)
        if s <= 0:
            continue
        for n, x in items:
            if n not in groups:
                groups[n] = obj.vertex_groups.new(name=n)
            groups[n].add([i], x / s, "REPLACE")


def clean_and_limit(obj, keep_names):
    per = []
    for v in obj.data.vertices:
        w = {n: x for n, x in vg_weights(obj, v).items() if n in keep_names}
        per.append(w)
    set_weights(obj, per)


def extract_faces(body, name, predicate, offset, material):
    """Copy of `body` keeping faces for which predicate(face_center, dominant_bone) is true, pushed out along normals."""
    obj = body.copy()
    obj.data = body.data.copy()
    obj.name = obj.data.name = name
    bpy.context.collection.objects.link(obj)
    for m in list(obj.modifiers):
        obj.modifiers.remove(m)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    dl = bm.verts.layers.deform.verify()
    names = {g.index: g.name for g in obj.vertex_groups}
    kill = []
    for f in bm.faces:
        acc = {}
        for v in f.verts:
            for gi, w in v[dl].items():
                acc[names[gi]] = acc.get(names[gi], 0.0) + w
        dom = max(sorted(acc), key=lambda n: acc[n]) if acc else ""
        if not predicate(f.calc_center_median(), dom):
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * offset
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.materials.clear()
    obj.data.materials.append(material)
    return obj


def delete_faces_like(body, predicate):
    bm = bmesh.new()
    bm.from_mesh(body.data)
    dl = bm.verts.layers.deform.verify()
    names = {g.index: g.name for g in body.vertex_groups}
    kill = []
    for f in bm.faces:
        acc = {}
        for v in f.verts:
            for gi, w in v[dl].items():
                acc[names[gi]] = acc.get(names[gi], 0.0) + w
        dom = max(sorted(acc), key=lambda n: acc[n]) if acc else ""
        if predicate(f.calc_center_median(), dom):
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(body.data)
    bm.free()


def group_extent(obj, group, min_w=0.5):
    pts = [v.co.copy() for v in obj.data.vertices if vg_weights(obj, v).get(group, 0.0) > min_w]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def facial_region(style, x, z, front):
    """x: offset from the head's midline in head widths; z: height in the head, 0 chin to 1 crown."""
    side = abs(x) > 0.27 and 0.14 < z < 0.56
    if style == "side_whiskers":
        return side
    if style == "mutton_chops":
        return (abs(x) > 0.20 and 0.10 < z < 0.34) or side
    if style == "moustache":
        return front and abs(x) < 0.18 and 0.22 < z < 0.29
    return (front and z < 0.24) or side  # full_beard


def make_boots(body, rig, predicate, offset, material):
    """A convex shell round each foot (no toes), weighted between foot and toe bones."""
    cut = extract_faces(body, "BootCut", predicate, 0.0, material)
    pts = [v.co.copy() for v in cut.data.vertices]
    bpy.data.objects.remove(cut)
    bm = bmesh.new()
    for side in (1.0, -1.0):
        verts = [bm.verts.new(p) for p in pts if p.x * side > 0]
        out = bmesh.ops.convex_hull(bm, input=verts)
        bmesh.ops.delete(bm, geom=[e for e in out["geom_interior"] if isinstance(e, bmesh.types.BMVert)], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * offset
    me = bpy.data.meshes.new("Boots")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Boots", me)
    bpy.context.collection.objects.link(obj)
    me.materials.append(material)
    per = []
    for v in me.vertices:
        x = "l" if v.co.x * rig.data.bones["foot_l"].head_local.x > 0 else "r"
        ball = rig.data.bones["ball_" + x].head_local.y
        toe = smoothstep((ball - v.co.y) / 0.05)  # the figure faces -Y
        per.append({"foot_" + x: 1.0 - toe, "ball_" + x: toe})
    set_weights(obj, per)
    return obj


def make_ball(name, at, radius, material):
    """A small sphere weighted to the head."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radius, matrix=Matrix.Translation(at))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    me.materials.append(material)
    obj.vertex_groups.new(name="head").add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return obj


def make_skirt(body, g, height, material):
    """A bell from the waist to near the ground. It hangs from the pelvis and leans with the thighs lower down."""
    top = g["waist_frac"] * height
    hem = g["hem_frac"] * height if "hem_frac" in g else g["hem_z"]
    ring = [v.co for v in body.data.vertices if abs(v.co.z - top) < 0.03
            and any(n.startswith(("pelvis", "spine")) and w > 0.3 for n, w in vg_weights(body, v).items())]
    cy = (min(p.y for p in ring) + max(p.y for p in ring)) / 2
    rx0 = max(abs(p.x) for p in ring) + g.get("clearance_m", 0.03)
    ry0 = (max(p.y for p in ring) - min(p.y for p in ring)) / 2 + g.get("clearance_m", 0.03)
    seg, rows = 32, 10
    bm = bmesh.new()
    rings = []
    for j in range(rows + 1):
        t = j / rows
        bell = t ** 0.8
        rx, ry = rx0 + (g["hem_rx_m"] - rx0) * bell, ry0 + (g["hem_ry_m"] - ry0) * bell
        rings.append([bm.verts.new(Vector((
            math.cos(2 * math.pi * s / seg) * rx * (1.0 + 0.035 * t * (s % 2)),
            cy + math.sin(2 * math.pi * s / seg) * ry * (1.0 + 0.035 * t * (s % 2)),
            top + (hem - top) * t))) for s in range(seg)])
    for r0, r1 in zip(rings, rings[1:]):
        for s in range(seg):
            bm.faces.new((r0[s], r1[s], r1[(s + 1) % seg], r0[(s + 1) % seg]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Skirt")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(g["kind"], me)
    bpy.context.collection.objects.link(obj)
    me.materials.append(material)
    per = []
    for v in me.vertices:
        t = g.get("leg_follow", 0.6) * smoothstep((top - v.co.z) / (top - hem))
        left = smoothstep(0.5 + v.co.x / 0.24)
        per.append({"pelvis": 1.0 - t, "thigh_l": t * left, "thigh_r": t * (1.0 - left)})
    set_weights(obj, per)
    return obj


def make_apron(skirt, item, height, top, hem):
    """A waist apron copied from the skirt: a band round the waist and a panel down the front, standing off it."""
    g, col = item
    mat = make_material("mat_apron", col, 0.9)
    ys = [v.co.y for v in skirt.data.vertices]
    cy = (min(ys) + max(ys)) / 2
    drop = g.get("hem_above_m", 0.08)
    off = g.get("offset_m", 0.012)
    panel = extract_faces(
        skirt, "Apron", lambda c, dom: (c.y - cy) < -abs(c.x) * g.get("front_slope", 0.8)
        and c.z < top - 0.055 and c.z > hem + drop, off, mat)
    band = extract_faces(skirt, "WaistBand", lambda c, dom: c.z >= top - 0.055, off * 0.8, mat)
    return {"Apron": panel, "WaistBand": band}


def make_shawl(coat, item, height):
    """A shoulder shawl copied from the bodice: a deep point at the chest, a shallower one at the back, falling over the upper arms."""
    g, col = item
    cap = g.get("shoulder_frac", 0.79) * height
    neck = g.get("neck_frac", 0.835) * height
    ys = [v.co.y for v in coat.data.vertices]
    cy = (min(ys) + max(ys)) / 2

    def hem(p):
        if p.y < cy:  # front: the deep V
            return min(g.get("front_point_frac", 0.60) * height + g.get("front_slope", 1.4) * abs(p.x), cap)
        return min(g.get("point_frac", 0.665) * height + g.get("slope", 0.9) * abs(p.x), cap)

    shawl = extract_faces(
        coat, "Shawl", lambda c, dom: not dom.startswith(("lowerarm", "thigh", "pelvis"))
        and c.z >= hem(c) and (abs(c.x) > 0.09 or c.z < neck),
        g.get("offset_m", 0.014), make_material("mat_shawl", col, 0.95))
    decimate_to(shawl, g.get("tris", 1500))
    smooth_hem(shawl, hem, cap + 0.02)
    return shawl


def smooth_hem(obj, hem_z, below):
    """Moves the open-edge vertices lying below `below` onto the hem curve hem_z(p), so a cut-out edge reads as a clean line."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for v in bm.verts:
        if any(len(e.link_faces) == 1 for e in v.link_edges) and v.co.z < below:
            v.co.z = hem_z(v.co)
    bm.to_mesh(obj.data)
    bm.free()


# ---------------------------------------------------------------- main
def main():
    args = parse_args()
    schema = json.load(open(os.path.join(DATA, "character.schema.json")))
    recipe = json.load(open(args.recipe))
    errs = schema_validate.validate(recipe, schema)
    if errs:
        log("RECIPE INVALID")
        for e in errs:
            log("  ", e)
        sys.exit(2)
    log("recipe ok:", recipe["id"], "seed", recipe["seed"])
    if recipe["rig"]["kind"] != "game_engine":
        log("only rig.kind=game_engine is implemented in this spike")
        sys.exit(2)
    rng = random.Random(recipe["seed"])
    random.seed(recipe["seed"])

    try:
        from bl_ext.user_default.mpfb.services.humanservice import HumanService
        from bl_ext.user_default.mpfb.services.targetservice import TargetService
    except ImportError:
        import addon_utils
        addon_utils.enable("bl_ext.user_default.mpfb", default_set=False)
        from bl_ext.user_default.mpfb.services.humanservice import HumanService
        from bl_ext.user_default.mpfb.services.targetservice import TargetService

    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)

    b = recipe["body"]
    build = b.get("build", {})
    macro = TargetService.get_default_macro_info_dict()
    macro.update(gender=float(b["gender"]), age=age_to_slider(b["age_years"]),
                 muscle=build.get("muscle", 0.5), weight=build.get("weight", 0.5),
                 proportions=build.get("proportions", 0.5))
    # detailed_helpers must stay True: the joint-* vertex groups are what the rig is fitted to
    body = HumanService.create_human(mask_helpers=False, detailed_helpers=True, extra_vertex_groups=False,
                                     macro_detail_dict=macro, scale=0.1)
    # face targets (explicit + seeded jitter), then bake into the mesh
    face = recipe.get("face", {})
    tv = dict(face.get("targets", {}))
    jit = face.get("jitter", 0.0)
    if jit > 0:
        for t in JITTER_TARGETS:  # fixed order => deterministic
            tv[t] = max(-1.0, min(1.0, tv.get(t, 0.0) + rng.uniform(-jit, jit)))
    hero = recipe.get("hero")
    for stem in sorted(tv):
        v = tv[stem]
        if abs(v) < 1e-4:
            continue
        path = TargetService.target_full_path(stem + ("-incr" if v > 0 else "-decr"))
        if not path:
            log("WARNING: unknown face target", stem)
            continue
        TargetService.load_target(body, path, weight=abs(v), name="face_" + stem)
    TargetService.bake_targets(body)
    body.name = body.data.name = "Body"
    if hero:
        import hero_build
        lm_raw = {}
        for n in ("joint-l-eye", "joint-r-eye", "joint-mouth", "helper-l-eye", "helper-r-eye", "helper-upper-teeth", "helper-lower-teeth"):
            gi = body.vertex_groups[n].index
            pts = [v.co.copy() for v in body.data.vertices if any(g.group == gi and g.weight > 0 for g in v.groups)]
            lm_raw[n] = sum(pts, Vector()) / len(pts)
        helper_idx = {}
        for key, names in (("body", ("body",)), ("teeth", ("helper-upper-teeth", "helper-lower-teeth")), ("tongue", ("helper-tongue",))):
            idx = set()
            for n in names:
                gi = body.vertex_groups[n].index
                idx |= {v.index for v in body.data.vertices if any(g.group == gi and g.weight > 0 for g in v.groups)}
            helper_idx[key] = idx
    if hero:
        if face.get("eye_scale_pct"):
            hero_build.enlarge_eyes(body, lm_raw, helper_idx["body"], face["eye_scale_pct"])
        hero_build.add_unit_keys(body, TargetService)

    rig = HumanService.add_builtin_rig(body, "game_engine", import_weights=True)
    rig.name = rig.data.name = "Armature"
    bpy.context.view_layer.update()
    if hero:
        lm_raw["lm_eye_l"] = lm_raw["helper-l-eye"]
        hero_build.build(sys.modules[__name__], {
            "recipe": recipe, "rng": rng, "args": args, "body": body, "rig": rig, "DATA": DATA,
            "helper_idx": helper_idx, "lm": lm_raw,
            "lm_eye_l": lm_raw["helper-l-eye"], "lm_eye_r": lm_raw["helper-r-eye"]})
        return

    eye_pts = []
    if recipe.get("eyes"):
        for n in ("helper-l-eye", "helper-r-eye"):
            gi = body.vertex_groups[n].index
            pts = [v.co.copy() for v in body.data.vertices if any(g.group == gi and g.weight > 0 for g in v.groups)]
            eye_pts.append(sum(pts, Vector()) / len(pts))

    # drop helper geometry (keep only the 'body' group), then non-deform groups
    bm = bmesh.new()
    bm.from_mesh(body.data)
    dl = bm.verts.layers.deform.verify()
    bgi = body.vertex_groups["body"].index
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v[dl].get(bgi, 0.0) <= 0.0], context="VERTS")
    bm.to_mesh(body.data)
    bm.free()

    # optional: merge finger bones into the hands
    if not recipe["rig"].get("fingers", True):
        per = []
        for v in body.data.vertices:
            w = {}
            for n, x in vg_weights(body, v).items():
                if n.startswith(FINGER_PREFIXES):
                    n = "hand_" + n[-1]
                w[n] = w.get(n, 0.0) + x
            per.append(w)
        set_weights(body, per)
        activate(rig)
        bpy.ops.object.mode_set(mode="EDIT")
        for eb in list(rig.data.edit_bones):
            if eb.name.startswith(FINGER_PREFIXES):
                rig.data.edit_bones.remove(eb)
        bpy.ops.object.mode_set(mode="OBJECT")

    # scale to the recipe height (mesh + bones), metres, feet at z=0
    zs = [v.co.z for v in body.data.vertices]
    k = b["height_m"] / (max(zs) - min(zs))
    zmin = min(zs)
    body.data.transform(Matrix.Translation((0, 0, -zmin)))
    body.data.transform(Matrix.Scale(k, 4))
    activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in rig.data.edit_bones:
        eb.head = (eb.head - Vector((0, 0, zmin))) * k
        eb.tail = (eb.tail - Vector((0, 0, zmin))) * k
    bpy.ops.object.mode_set(mode="OBJECT")
    H = b["height_m"]
    log("height scale", round(k, 4), "-> height", H)

    deform_names = {bn.name for bn in rig.data.bones if bn.use_deform}
    clean_and_limit(body, deform_names)

    # garments ------------------------------------------------------
    garments = {}
    for item in recipe.get("clothing", []):
        g = json.load(open(os.path.join(DATA, "garments", item["garment"] + ".json")))
        garments[g["kind"]] = (g, item["colour"])

    mat_skin = make_material("mat_skin", recipe.get("skin", {"tone": "#c8a081"})["tone"], 0.7)
    body.data.materials.clear()
    body.data.materials.append(mat_skin)

    parts = {}
    # hair cap
    hair = recipe.get("hair", {"style": "none"})
    if hair["style"] == "cap":
        lo, hi = group_extent(body, "head")
        hh = hi.z - lo.z
        cy = (lo.y + hi.y) / 2
        zb_front, zb_back = lo.z + 0.80 * hh, lo.z + 0.55 * hh
        parts["Hair"] = extract_faces(
            body, "Hair", lambda c, dom: dom in ("head",) and (c.z > (zb_front if c.y < cy else zb_back)),
            0.006, make_material("mat_hair", hair["colour"], 0.6))

    H = b["height_m"]
    facial = recipe.get("facial_hair", {"style": "none"})
    if facial["style"] != "none":
        lo, hi = group_extent(body, "head")
        hw, hh = hi.x - lo.x, hi.z - lo.z
        cx, cy = (lo.x + hi.x) / 2, (lo.y + hi.y) / 2
        parts["Whiskers"] = extract_faces(
            body, "Whiskers", lambda c, dom: dom == "head" and facial_region(
                facial["style"], (c.x - cx) / hw, (c.z - lo.z) / hh, c.y < cy),
            0.005, make_material("mat_whiskers", facial["colour"], 0.8))

    men = "trousers" in garments  # loose trousers, and coats that stop at the hips (tails hang below)
    if men:
        g, col = garments["trousers"]
        pred = lambda c, dom: dom in LEG_BONES and c.z >= 0.06 * H  # noqa: E731
        mat_tr = make_material("mat_trousers", col, 0.95)
        parts["Trousers"] = menswear.trousers(neckwear.snapshot(body), H, mat_tr, set_weights)
        parts["Seat"] = extract_faces(
            body, "Seat", lambda c, dom: dom in LEG_BONES | TRUNK_BONES and 0.46 * H <= c.z < 0.60 * H,
            g["offset_m"], mat_tr)
        for n in ("Trousers", "Seat"):
            menswear.flatten_front(parts[n], neckwear.snapshot(body), H)
    if "boots" in garments:
        g, col = garments["boots"]
        pred_b = lambda c, dom: dom in FOOT_BONES and c.z < 0.085 * H  # noqa: E731
        parts["Boots"] = make_boots(body, rig, pred_b, g["offset_m"], make_material("mat_boots", col, 0.5))

    if "skirt" in garments:
        g, col = garments["skirt"]
        parts["Skirt"] = make_skirt(body, g, H, make_material("mat_skirt", col, 0.95))
        if "apron" in garments:
            parts.update(make_apron(parts["Skirt"], garments["apron"], H, g["waist_frac"] * H,
                                    g["hem_frac"] * H if "hem_frac" in g else g["hem_z"]))

    # neckline and the untouched figure, for the collar and neckwear
    wear = recipe.get("neckwear") if "coat" in garments else None
    line = neckwear.Neckline(rig) if wear else None
    body_snap = neckwear.snapshot(body) if wear else None

    # coat
    chain_info = []
    if "coat" in garments:
        g, col = garments["coat"]
        hem_z = g["hem_height_frac"] * H
        pred = lambda c, dom: dom in COAT_BONES and c.z >= hem_z  # noqa: E731
        if men:  # the hem applies to the trunk only: sleeves reach below it
            arms = ("clavicle", "upperarm", "lowerarm")
            pred = lambda c, dom: dom in COAT_BONES and (c.z >= hem_z or dom.startswith(arms))  # noqa: E731
        cut, under = pred, pred
        if men:  # cut a little low; trim_hem levels the edge after decimation
            cut = lambda c, dom: pred(c, dom) or (dom in COAT_BONES and c.z >= hem_z - 0.03)  # noqa: E731
        if line:  # the coat takes the neck faces too and is trimmed smooth later; the body keeps a rim under it
            base = cut
            cut = lambda c, dom: base(c, dom) or (dom == "neck_01" and c.z >= hem_z)  # noqa: E731
            under = lambda c, dom: pred(c, dom) and not line.above(c, 0.035)  # noqa: E731
        coat = extract_faces(body, "Coat", cut, g["offset_m"], make_material("mat_coat", col, 0.95))
        delete_faces_like(body, under)
        parts["Coat"] = coat

    # the legs and feet go only now: the coat is cut from the same thigh faces
    if "boots" in garments:  # men keep the soles inside the boots, so the body still stands on the floor
        delete_faces_like(body, (lambda c, dom: pred_b(c, dom) and c.z > 0.022) if men else pred_b)
    if men:
        delete_faces_like(body, lambda c, dom: dom in LEG_BONES and c.z >= 0.06 * H)

    if "skirt" in garments:
        waist = garments["skirt"][0]["waist_frac"] * H
        delete_faces_like(body, lambda c, dom: dom in LEG_BONES | TRUNK_BONES and c.z < waist - 0.02)

    # hat (lathe)
    if "hat" in garments:
        g, col = garments["hat"]
        lo, hi = group_extent(body, "head")
        hw = (hi.x - lo.x)
        sc = hw / 0.155
        base = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2 + 0.0, lo.z + 0.72 * (hi.z - lo.z)))
        bm = bmesh.new()
        prof = g["profile_r_z"]
        seg = g["segments"]
        rings = []
        for r, z in prof:
            ring = []
            if r == 0.0:
                ring = [bm.verts.new(base + Vector((0, 0, z * sc)))]
            else:
                for s in range(seg):
                    a = 2 * math.pi * s / seg
                    ring.append(bm.verts.new(base + Vector((math.cos(a) * r * sc, math.sin(a) * r * sc * 1.12, z * sc))))
            rings.append(ring)
        for r0, r1 in zip(rings, rings[1:]):
            for s in range(seg):
                s2 = (s + 1) % seg
                if len(r0) == 1:
                    bm.faces.new((r0[0], r1[s2], r1[s]))
                elif len(r1) == 1:
                    bm.faces.new((r0[s], r0[s2], r1[0]))
                else:
                    bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new("Hat")
        bm.to_mesh(me)
        bm.free()
        hat = bpy.data.objects.new("Hat", me)
        bpy.context.collection.objects.link(hat)
        hat.data.materials.append(make_material("mat_hat", col, 0.8))
        hv = hat.vertex_groups.new(name="head")
        hv.add(list(range(len(me.vertices))), 1.0, "REPLACE")
        parts["Hat"] = hat

    for i, p in enumerate(eye_pts):
        at = (p - Vector((0, 0, zmin))) * k
        for name, r, fwd, col in (("Eye", 0.0115, 0.0, "#b9b2a8"), ("Iris", 0.0055, 0.0085, "#2a1d14")):
            parts[f"{name}{i}"] = make_ball(f"{name}{i}", at + Vector((0, -fwd, 0)), r, make_material(f"mat_{name}{i}", col, 0.3))

    # triangle budget allocation ------------------------------------
    budget = recipe["budgets"]["tris"]
    used = tri_count(parts["Hat"]) if "Hat" in parts else 0
    avail = budget - used
    share_coat = garments["coat"][0]["tri_share"] if "coat" in garments else 0.0
    share_hair = 0.04 if "Hair" in parts else 0.0
    if "shawl" in garments and "Coat" in parts:  # cut from the full-resolution coat, then thinned and its hem smoothed
        parts["Shawl"] = make_shawl(parts["Coat"], garments["shawl"], H)
    if "Coat" in parts:
        decimate_to(parts["Coat"], int(avail * share_coat))
    if "Hair" in parts:
        decimate_to(parts["Hair"], int(avail * share_hair))
    for n, share in (("Seat", 0.04), ("Boots", 0.10), ("Whiskers", 0.04)):
        if n in parts:
            decimate_to(parts[n], int(avail * share))
    if men and "Coat" in parts:
        hem_coat = garments["coat"][0]["hem_height_frac"] * H
        menswear.trim_hem(parts["Coat"], hem_coat)
        if "tails" in garments:
            g, col = garments["tails"]
            parts["Tails"] = menswear.tails(g, neckwear.snapshot(parts["Coat"]), hem_coat, H,
                                            make_material("mat_tails", col, 0.95), set_weights, smoothstep)
    if wear:
        line.trim(parts["Coat"])
        parts["Neckwear"] = neckwear.build(wear, line, body_snap, neckwear.snapshot(parts["Coat"]),
                                           make_material, set_weights)
    other = sum(tri_count(o) for n, o in parts.items() if n != "Hat")
    decimate_to(body, int((budget - used - other) * 0.985))
    for o in [body] + list(parts.values()):
        for m in list(o.modifiers):
            o.modifiers.remove(m)

    # spring chains on the coat hem ----------------------------------
    n_chains = recipe["rig"].get("spring_chains", 0) if "Coat" in parts else 0
    if n_chains:
        if "Tails" in parts:
            coat, hem_z = parts["Tails"], garments["tails"][0]["hem_frac"] * H
        else:
            coat, hem_z = parts["Coat"], garments["coat"][0]["hem_height_frac"] * H
        pelvis_head = rig.data.bones["pelvis"].head_local
        z_start = 0.50 * H
        cx, cy = pelvis_head.x, pelvis_head.y
        angs = {"fl": (45, 1, -1), "fr": (-45, -1, -1), "bl": (135, 1, 1), "br": (-135, -1, 1)}
        order = ["fl", "fr", "bl", "br"][:n_chains]
        dirs = {}
        for tag in order:
            _, sx, sy = angs[tag]
            dirs[tag] = Vector((sx, sy, 0)).normalized()
        # radial extent at z_start per chain
        centres = {}
        for tag in order:
            d = dirs[tag]
            rmax = 0.1
            for v in coat.data.vertices:
                p = v.co - Vector((cx, cy, v.co.z))
                if abs(v.co.z - z_start) < 0.06 and p.length > 1e-4 and p.normalized().dot(d) > 0.8:
                    rmax = max(rmax, p.dot(d))
            centres[tag] = Vector((cx, cy, 0)) + d * (rmax * 0.92)
        z_end = hem_z - 0.04
        z_mid = (z_start + z_end) / 2
        activate(rig)
        bpy.ops.object.mode_set(mode="EDIT")
        eb = rig.data.edit_bones
        for tag in order:
            c = centres[tag]
            b1 = eb.new(f"coat_hem_{tag}_01")
            b1.head, b1.tail = (c.x, c.y, z_start), (c.x, c.y, z_mid)
            b1.parent = eb["pelvis"]
            b2 = eb.new(f"coat_hem_{tag}_02")
            b2.head, b2.tail = (c.x, c.y, z_mid), (c.x, c.y, z_end)
            b2.parent = b1
            b2.use_connect = True
            for bb in (b1, b2):
                bb.use_deform = True
        bpy.ops.object.mode_set(mode="OBJECT")
        # re-weight the coat hem: blend body weights -> chain weights by height and azimuth
        per = []
        for v in coat.data.vertices:
            w = vg_weights(coat, v)
            t = 0.9 * smoothstep((z_start - v.co.z) / (z_start - hem_z))
            if t > 0:
                p = v.co - Vector((cx, cy, v.co.z))
                ang = p.normalized() if p.length > 1e-5 else Vector((0, 1, 0))
                raw = {tag: max(0.0, ang.dot(dirs[tag])) ** 2 for tag in order}
                tot = sum(raw.values()) or 1.0
                f2 = smoothstep((z_mid - v.co.z) / (z_mid - z_end))  # 0 at upper bone, 1 at lower bone
                w = {n: x * (1 - t) for n, x in w.items()}
                for tag in order:
                    share = raw[tag] / tot * t
                    w[f"coat_hem_{tag}_01"] = share * (1 - f2)
                    w[f"coat_hem_{tag}_02"] = share * f2
            per.append(w)
        set_weights(coat, per)
        chain_info = [f"coat_hem_{t}_{i:02d}" for t in order for i in (1, 2)]

    # finalise meshes -------------------------------------------------
    for name, o in [("Body", body)] + list(parts.items()):
        smooth = name in ("Body", "Hair", "Whiskers", "Trousers", "Seat", "Boots") or name.startswith(("Eye", "Iris"))
        o.data.polygons.foreach_set("use_smooth", [smooth] * len(o.data.polygons))
        o.data.update()
        add_armature_mod(o, rig)
        if o is not body:
            o.matrix_parent_inverse = rig.matrix_world.inverted()
    body.matrix_parent_inverse = rig.matrix_world.inverted()

    report = {
        "id": recipe["id"], "seed": recipe["seed"], "height_m": H,
        "tris": {n: tri_count(o) for n, o in [("Body", body)] + list(parts.items())},
        "bones": len(rig.data.bones), "spring_bones": chain_info,
    }
    report["tris_total"] = sum(report["tris"].values())
    log("report", json.dumps(report))
    if report["tris_total"] > budget or report["bones"] > recipe["budgets"]["bones"]:
        log("BUDGET EXCEEDED")
        sys.exit(3)

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(args.out), export_format="GLB", use_selection=False,
        export_skins=True, export_animations=False, export_yup=True, export_apply=False,
        export_image_format="NONE", export_cameras=False, export_lights=False, export_morph=False,
        export_extras=False, export_def_bones=False, export_all_influences=False, will_save_settings=False)
    json.dump(report, open(os.path.splitext(args.out)[0] + ".build.json", "w"), indent=1, sort_keys=True)
    if args.blend_out:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.blend_out), compress=False)
    log("wrote", args.out)


if __name__ == "__main__":
    main()
