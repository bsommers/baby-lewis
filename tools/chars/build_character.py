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
import schema_validate  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
DATA = os.path.join(REPO, "game", "data", "characters")

FINGER_PREFIXES = ("index_", "middle_", "pinky_", "ring_", "thumb_")
COAT_BONES = {"pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r",
              "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "thigh_l", "thigh_r"}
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

    # coat
    chain_info = []
    if "coat" in garments:
        g, col = garments["coat"]
        hem_z = g["hem_height_frac"] * H
        pred = lambda c, dom: dom in COAT_BONES and c.z >= hem_z  # noqa: E731
        coat = extract_faces(body, "Coat", pred, g["offset_m"], make_material("mat_coat", col, 0.95))
        delete_faces_like(body, pred)
        parts["Coat"] = coat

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

    # triangle budget allocation ------------------------------------
    budget = recipe["budgets"]["tris"]
    used = tri_count(parts["Hat"]) if "Hat" in parts else 0
    avail = budget - used
    share_coat = garments["coat"][0]["tri_share"] if "coat" in garments else 0.0
    share_hair = 0.04 if "Hair" in parts else 0.0
    if "Coat" in parts:
        decimate_to(parts["Coat"], int(avail * share_coat))
    if "Hair" in parts:
        decimate_to(parts["Hair"], int(avail * share_hair))
    other = sum(tri_count(parts[n]) for n in ("Coat", "Hair") if n in parts)
    decimate_to(body, int((budget - used - other) * 0.985))
    for o in [body] + list(parts.values()):
        for m in list(o.modifiers):
            o.modifiers.remove(m)

    # spring chains on the coat hem ----------------------------------
    n_chains = recipe["rig"].get("spring_chains", 0) if "Coat" in parts else 0
    if n_chains:
        coat = parts["Coat"]
        g = garments["coat"][0]
        hem_z = g["hem_height_frac"] * H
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
        smooth = name in ("Body", "Hair")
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
