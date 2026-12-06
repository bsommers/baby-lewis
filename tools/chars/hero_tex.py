"""Deterministic procedural textures for hero characters: body atlas (2K), head (2K), hair (1K), eyes (512).

All maps are painted per texel from a UV-space position bake of the actual meshes, so wear (soot/mud at the hem, damp
darkening, elbow wear, shoulder fade, patches) lands where the geometry is. numpy only, seeded value noise, no timestamps.
"""
import os

import bpy
import numpy as np

import texgen as tg

# sub-rects of tile D (fractions of the tile), shared with hero_build
RECT = {
    "cape": (0.0, 0.0, 0.5, 0.25),
    "petticoat": (0.5, 0.0, 1.0, 0.08),
    "button": (0.5, 0.09, 0.56, 0.115),
    "collar": (0.5, 0.125, 0.625, 0.25),
    "linen": (0.625, 0.125, 0.75, 0.25),
    "bonnet": (0.75, 0.125, 0.875, 0.25),
    "ribbon": (0.875, 0.125, 1.0, 0.25),
}
TILE_D = (0.5, 0.5, 1.0, 1.0)
HEX = {"wool": "#1F5C5A", "cape": "#1F5C5A", "tail": "#1F5C5A", "lining": "#8C6A1E", "dress": "#4A4D52",
       "petticoat": "#D9D2C2", "boot": "#1C1A18", "horn": "#2B2A28", "ribbon": "#161616", "bonnet": "#1E1E22",
       "linen": "#E8E4D8", "collar": "#1F5C5A", "stocking": "#34363A"}


def tile_local(u, v, tile):
    return (u - tile[0]) / (tile[2] - tile[0]), (v - tile[1]) / (tile[3] - tile[1])


def mesh_tris(obj):
    """per-loop-triangle arrays: uv (T,3,2), pos (T,3,3), nrm (T,3,3)"""
    me = obj.data
    me.calc_loop_triangles()
    uv = me.uv_layers["UVMap"].data
    nv = len(me.vertices)
    co = np.empty(nv * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    nr = np.empty(nv * 3, np.float32)
    me.vertex_normals.foreach_get("vector", nr)
    nr = nr.reshape(-1, 3)
    T = len(me.loop_triangles)
    uvs = np.zeros((T, 3, 2), np.float32)
    ps = np.zeros((T, 3, 3), np.float32)
    ns = np.zeros((T, 3, 3), np.float32)
    for t, tri in enumerate(me.loop_triangles):
        for k in range(3):
            uvs[t, k] = uv[tri.loops[k]].uv
            ps[t, k] = co[tri.vertices[k]]
            ns[t, k] = nr[tri.vertices[k]]
    return uvs, ps, ns


def weave(px, py, period=4.0, amp=1.0):
    """cloth grain in [0,1]: anisotropic value noise (thread direction hint) -- a literal twill pattern aliases at 1.5 mm/texel"""
    p = np.stack([np.asarray(px, np.float32), np.asarray(py, np.float32), np.zeros(len(px), np.float32)], 1)
    a = tg.vnoise(p * np.array([1.0, 0.35, 0.0], np.float32), 0.9 * 4.0 / period, 77)
    b = tg.vnoise(p * np.array([0.4, 1.0, 0.0], np.float32), 0.9 * 4.0 / period, 78)
    return 0.55 * a + 0.45 * b


def srgb(h):
    return tg.hexrgb(h)


def paint_body(atlas, ctx, seed):
    S = atlas.size
    m = atlas.cov
    ys, xs = np.nonzero(m)
    P = atlas.pos[ys, xs]
    N = atlas.nrm[ys, xs]
    mat = atlas.mat[ys, xs].astype(int)
    u = (xs + 0.5) / S
    v = (ys + 0.5) / S
    n = len(xs)
    lm, bh = ctx["lm"], ctx["bh"]
    MAT = ctx["MAT"]
    inv = {val: key for key, val in MAT.items()}
    col = np.zeros((n, 3), np.float32)
    rough = np.full(n, 0.8, np.float32)
    height = np.zeros(n, np.float32)
    skin = np.zeros(n, np.float32)
    z = P[:, 2]
    pw = np.stack([xs, ys], 1).astype(np.float32)
    n3 = tg.fbm(P * 1.0, 6.0, 3, seed + 11)   # low-frequency mottling
    n_hi = tg.vnoise(np.stack([xs, ys, np.zeros(n)], 1).astype(np.float32), 0.7, seed + 5)
    base = {}
    for name, h in HEX.items():
        base[name] = srgb(h)
    # tile D region -> material (texel location decides)
    D = ctx["tiles"]["D"]
    in_d = (u >= D[0]) & (v >= D[1])
    tu, tv = tile_local(u, v, D)
    reg = np.full(n, -1)
    reg_names = ["tail", "lining", "cape", "petticoat", "collar", "linen", "bonnet", "ribbon", "horn"]
    def inrect(r):
        return in_d & (tu >= r[0]) & (tu < r[2]) & (tv >= r[1]) & (tv < r[3])
    mat_name = np.array([inv.get(int(x), "wool") for x in mat], dtype=object)
    sel = in_d & (tv >= 0.5)
    mat_name[sel] = "tail"
    mat_name[in_d & (tv >= 0.25) & (tv < 0.5)] = "lining"
    for nm in ("cape", "petticoat", "collar", "linen", "bonnet", "ribbon"):
        mat_name[inrect(RECT[nm])] = nm
    mat_name[inrect(RECT["button"])] = "horn"
    B = ctx["tiles"]["B"]
    in_b = (u >= B[0]) & (u < B[2]) & (v < B[3])
    boot = in_b & (z < ctx["boots_h"] + 0.02) & (mat == MAT["boot"])
    mat_name[boot] = "boot"
    # under layer: legs stocking, torso/arms dress
    leg = (mat == MAT["dress"]) & (z < 0.86) & (np.abs(P[:, 0]) < 0.30) & ~in_d & (v >= 0.0) & (u < 0.5) & (v < 0.5)
    mat_name[leg] = "stocking"
    sk = (mat == MAT["skin"]) & (u < 0.5) & (v < 0.5)
    mat_name[sk] = "skin"
    twill = weave(xs, ys, 6.0)
    for nm in sorted(set(mat_name.tolist())):
        i = mat_name == nm
        if nm == "skin":
            continue
        c = base.get(nm, base["wool"])
        col[i] = c
    # weave modulation per fabric
    cloth = np.isin(mat_name, ["wool", "cape", "tail", "dress", "petticoat", "collar", "stocking", "bonnet", "linen"])
    amp = np.where(np.isin(mat_name, ["dress", "stocking"]), 0.035, 0.05)
    col[cloth] *= (1 - amp[cloth, None] + amp[cloth, None] * 2 * twill[cloth, None] * 0.9)
    col *= (0.93 + 0.14 * n3[:, None])
    height[cloth] = twill[cloth]
    rough[:] = 0.85
    rough[np.isin(mat_name, ["lining", "ribbon"])] = 0.45
    rough[np.isin(mat_name, ["boot"])] = 0.5
    rough[mat_name == "horn"] = 0.35
    rough[mat_name == "linen"] = 0.9
    # --- wear -------------------------------------------------------------------------------
    nz = tg.fbm(P, 14.0, 3, seed + 31)
    nz2 = tg.fbm(P, 40.0, 2, seed + 41)
    wool_like = np.isin(mat_name, ["wool", "cape", "tail", "collar"])
    # damp darkening low on the coat/dress + soot
    damp = tg.smooth(0.78 - z + (nz - 0.5) * 0.16, 0.0, 0.30)
    col *= np.where(np.isin(mat_name, ["wool", "tail", "dress", "petticoat", "boot", "stocking"]), 1 - 0.22 * damp, 1.0)[:, None]
    rough = np.where(np.isin(mat_name, ["wool", "tail", "dress"]), rough - 0.10 * damp, rough)
    soot = tg.smooth(0.62 - z + (nz2 - 0.5) * 0.12, 0.0, 0.42)
    col = np.where(np.isin(mat_name, ["tail", "lining"])[:, None], col * (1 - 0.30 * soot[:, None]), col)
    # mud tide on the dress / petticoat hem (lower 15 cm)
    mud = tg.smooth(0.30 - z + (nz - 0.5) * 0.10, 0.0, 0.16)
    mudc = srgb("#4A3B2C")
    for nm, k_ in (("dress", 0.75), ("petticoat", 0.65), ("stocking", 0.4)):
        i = (mat_name == nm)
        col[i] = col[i] * (1 - k_ * mud[i, None]) + mudc * 0.8 * (k_ * mud[i, None])
    # braid on the dress hem
    hem_z = 0.19 + 0.0 * z
    braid = np.abs(z - 0.205) < 0.006
    i = (mat_name == "dress") & braid
    col[i] = srgb("#141414") * (0.8 + 0.4 * twill[i, None])
    rough[i] = 0.45
    # elbow wear + shoulder fade on wool
    wear_c = srgb("#2A6E69")
    el = np.zeros(n, np.float32)
    for b in ("lowerarm_l", "lowerarm_r"):
        d = np.linalg.norm(P - bh[b], axis=1)
        el = np.maximum(el, tg.smooth(0.065 - d, 0.0, 0.05))
    sh = np.zeros(n, np.float32)
    for b in ("upperarm_l", "upperarm_r"):
        d = np.linalg.norm(P - bh[b] - np.array([0, 0, 0.03]), axis=1)
        sh = np.maximum(sh, tg.smooth(0.10 - d, 0.0, 0.08))
    sh *= tg.smooth(N[:, 2], 0.2, 0.8)  # up-facing
    sm = np.isin(mat_name, ["wool", "cape"])
    pill = (tg.vnoise(P, 160.0, seed + 91) > 0.62).astype(np.float32)
    w1 = (el * (0.55 + 0.45 * nz) + sh * 0.35 * (0.6 + 0.4 * nz))
    col[sm] = col[sm] * (1 - np.clip(w1[sm, None], 0, 0.85)) + wear_c * np.clip(w1[sm, None], 0, 0.85)
    col[sm] *= (1 + 0.10 * (el[sm] * pill[sm])[:, None])
    rough[sm] += 0.08 * el[sm]
    # cape edge wear + braid trim at the cape hem
    i = (mat_name == "cape")
    cv = (tv - RECT["cape"][1]) / (RECT["cape"][3] - RECT["cape"][1])
    edge = i & (cv < 0.06)
    col[edge] = srgb("#161616") * (0.8 + 0.4 * twill[edge, None])
    rough[edge] = 0.4
    i2 = i & (cv >= 0.06) & (cv < 0.12)
    col[i2] = col[i2] * 0.85 + wear_c * 0.15
    # darned patch on the left front tail (u 0.0-0.25 of tile = fl panel)
    patch = (mat_name == "tail") & (tu > 0.05) & (tu < 0.17) & (tv > 0.60) & (tv < 0.72)
    col[patch] = col[patch] * 1.10 + 0.012
    twill_cross = weave(ys, xs, 5.0)
    col[patch] *= (0.9 + 0.2 * twill_cross[patch, None])
    # lining sheen / mild fade
    i = mat_name == "lining"
    col[i] *= (0.9 + 0.2 * (0.5 + 0.5 * np.sin(2 * np.pi * (xs[i] + ys[i]) / 9.0)))[:, None]
    # boots: scuffed toes, lace line, welt
    i = mat_name == "boot"
    scuff = tg.fbm(P, 90.0, 2, seed + 71)
    col[i] = col[i] * (0.8 + 0.7 * scuff[i, None]) + 0.03 * (scuff[i, None] > 0.62)
    col[i & (z < 0.015)] = srgb("#0E0D0C")
    # --- skin (hands, neck) ---------------------------------------------------------------------
    tone = srgb(ctx["recipe"]["skin"]["tone"])
    skm = mat_name == "skin"
    col[skm] = tone * (0.94 + 0.12 * tg.fbm(P[skm] * 1.0, 24.0, 3, seed + 7))[:, None]
    # warm knuckles / nails, ink-stained right fingertips
    ink = srgb("#1B2238")
    for b in ("index_03_r", "middle_03_r", "thumb_03_r"):
        d = np.linalg.norm(P - bt[b] if False else P - ctx["bt"][b], axis=1)
        a = tg.smooth(0.016 - d, 0.0, 0.012) * (0.6 + 0.4 * nz2)
        a = np.where(skm, a, 0.0)
        col = col * (1 - a[:, None]) + ink * a[:, None]
    rough[skm] = 0.55
    skin[skm] = 1.0
    # --- outputs --------------------------------------------------------------------------------
    hh = np.zeros((S, S), np.float32)
    hh[ys, xs] = height
    strength = np.zeros((S, S), np.float32)
    nrm_img = tg.normal_from_height(hh, 0.5)
    nrm_img[~m] = (0.5, 0.5, 1.0)
    alb = np.zeros((S, S, 3), np.float32)
    alb[ys, xs] = np.clip(col, 0, 1)
    r_img = np.full((S, S), 0.8, np.float32)
    r_img[ys, xs] = np.clip(rough, 0.05, 1)
    sk_img = np.zeros((S, S), np.float32)
    sk_img[ys, xs] = skin
    return alb, nrm_img, r_img, sk_img


def paint_head(atlas, ctx, seed):
    S = atlas.size
    m = atlas.cov
    ys, xs = np.nonzero(m)
    P = atlas.pos[ys, xs]
    n = len(xs)
    lm = ctx["lm"]
    tone = srgb(ctx["recipe"]["skin"]["tone"])
    el = np.array(lm["helper-l-eye"])
    er = np.array(lm["helper-r-eye"])
    ez = float(el[2])
    ex = abs(float(el[0]))
    mz = float((lm["helper-upper-teeth"][2] + lm["helper-lower-teeth"][2]) / 2 + 0.0035)
    front = P[:, 1] < (ctx["skull"]["cy"] - 0.01)
    x, z = P[:, 0], P[:, 2]
    nz = tg.fbm(P, 30.0, 3, seed + 3)
    col = np.tile(tone, (n, 1)) * (0.95 + 0.10 * nz[:, None])
    rough = np.full(n, 0.55, np.float32)
    h = tg.vnoise(P, 520.0, seed + 5) * 0.6 + tg.vnoise(P, 1100.0, seed + 6) * 0.4  # pores
    # cheek blush
    blush = srgb("#E7B79A") * 0.95
    for sx in (1, -1):
        d = np.hypot((x - sx * ex * 1.42) / 0.030, (z - (ez + mz) * 0.5 + 0.003) / 0.026)
        a = np.exp(-d * d) * 0.40 * front
        col = col * (1 - a[:, None]) + blush * a[:, None] * 0.98
    # forehead / nose warmth, shadow in the eye sockets
    nose = np.hypot((x) / 0.012, (z - (ez + mz) * 0.5 - 0.004) / 0.020)
    col = col * (1 - 0.10 * np.exp(-nose * nose)[:, None]) + srgb("#D79B86") * 0.10 * np.exp(-nose * nose)[:, None]
    for sx in (1, -1):
        d = np.hypot((x - sx * ex) / 0.020, (z - (ez + 0.004)) / 0.016)
        a = 0.18 * np.exp(-d * d) * front
        col = col * (1 - a[:, None]) + srgb("#9B6E67") * a[:, None]
    # freckles across the nose and cheeks
    fr = (tg.vnoise(P, 780.0, seed + 12) > 0.80) & (np.abs(x) < 0.040) & (z > mz + 0.006) & (z < ez + 0.0) & front
    fa = fr.astype(np.float32) * 0.30 * (0.5 + 0.5 * tg.vnoise(P, 90.0, seed + 13))
    col = col * (1 - fa[:, None]) + srgb("#A66D4C") * fa[:, None]
    # eyebrows (chestnut #4B2E1F), right brow slightly higher arch (her tell)
    brow = srgb("#4B2E1F")
    for sx in (1, -1):
        x0, x1 = ex - 0.019, ex + 0.027
        s = (np.abs(x) - x0) / (x1 - x0)
        zc = ez + 0.0235 + (0.0075 if sx < 0 else 0.0055) * np.sin(np.pi * np.clip(s, 0, 1)) - 0.004 * np.clip(s, 0, 1) ** 2 + (0.002 if sx < 0 else 0)
        th = 0.0042 * (1.0 - 0.55 * np.clip(s, 0, 1) ** 2) + 0.0006
        a = tg.smooth(th - np.abs(z - zc), -0.0006, 0.0020) * (np.sign(x) == sx) * (s > -0.02) * (s < 1.02) * front
        a = a * (0.72 + 0.28 * tg.vnoise(P * np.array([1.0, 1.0, 0.25], np.float32), 700.0, seed + 15))
        col = col * (1 - 0.92 * a[:, None]) + brow * 0.92 * a[:, None]
    # eyelid line / lashes
    for sx in (1, -1):
        cx = sx * ex
        d = np.hypot((x - cx) / 0.0160, (z - ez) / 0.0098)
        up = (z >= ez - 0.0005)
        ring = np.exp(-((d - 1.0) / 0.20) ** 2) * front
        a = ring * np.where(up, 0.85, 0.30)
        col = col * (1 - a[:, None]) + srgb("#2A1A14") * a[:, None]
        lid = np.exp(-((np.hypot((x - cx) / 0.0185, (z - ez - 0.0085) / 0.0095) - 1.0) / 0.35) ** 2) * front * 0.12
        col = col * (1 - lid[:, None]) + srgb("#A57868") * lid[:, None]
    # lips
    lc = srgb("#B3615E")
    d_up = np.hypot(x / 0.0215, np.where(z > mz, (z - mz - 0.0003) / 0.0066, 5.0))
    d_lo = np.hypot(x / 0.0200, np.where(z <= mz, (z - mz - 0.0003) / 0.0085, 5.0))
    lips = np.maximum(tg.smooth(1.0 - d_up, -0.08, 0.20), tg.smooth(1.0 - d_lo, -0.08, 0.20)) * front
    col = col * (1 - 0.82 * lips[:, None]) + lc * 0.82 * lips[:, None]
    line = tg.smooth(0.0010 - np.abs(z - mz - 0.0003), -0.0004, 0.0014) * (np.abs(x) < 0.0205) * front
    col = col * (1 - 0.6 * line[:, None]) + srgb("#5A2B2A") * 0.6 * line[:, None]
    rough = np.where(lips > 0.4, 0.38, rough)
    # faint ink smudge on the right cheekbone
    d = np.hypot((x + ex * 1.55) / 0.011, (z - ez + 0.012) / 0.007)
    a = 0.20 * np.exp(-d * d) * front
    col = col * (1 - a[:, None]) + srgb("#2B3550") * a[:, None]
    # ears/neck slightly redder
    rear = (np.abs(x) > ex * 2.3)
    col = np.where(rear[:, None], col * 0.97 + srgb("#C98E7C") * 0.03, col)
    # mouth patch (teeth/tongue UV corner)
    corner = (atlas.uv[ys, xs, 0] > 0.955) & (atlas.uv[ys, xs, 1] > 0.955)
    alb = np.zeros((S, S, 3), np.float32)
    alb[ys, xs] = np.clip(col, 0, 1)
    alb[-int(S * 0.05):, -int(S * 0.05):] = 1.0
    hh = np.zeros((S, S), np.float32)
    hh[ys, xs] = h
    nrm = tg.normal_from_height(hh, 0.9)
    nrm[~m] = (0.5, 0.5, 1.0)
    r = np.full((S, S), 0.55, np.float32)
    r[ys, xs] = rough
    # the mouth-patch corner is image-top-right in v-up terms; keep it clean
    return alb, nrm, r


def paint_hair(S, seed):
    ys, xs = np.mgrid[0:S, 0:S]
    u = (xs + 0.5) / S
    v = 1.0 - (ys + 0.5) / S  # v up
    p = np.stack([u.ravel() * 220.0, v.ravel() * 5.0, np.zeros(S * S)], 1).astype(np.float32)
    streak = tg.vnoise(p, 1.0, seed + 1).reshape(S, S)
    p2 = np.stack([u.ravel() * 60.0, v.ravel() * 2.0, np.zeros(S * S)], 1).astype(np.float32)
    band = tg.vnoise(p2, 1.0, seed + 2).reshape(S, S)
    p3 = np.stack([u.ravel() * 600.0, v.ravel() * 14.0, np.zeros(S * S)], 1).astype(np.float32)
    fibre = tg.vnoise(p3, 1.0, seed + 3).reshape(S, S)
    dark, mid, hi = tg.hexrgb("#33200F"), tg.hexrgb("#5A3720"), tg.hexrgb("#7E4F2C")
    t = np.clip(0.55 * streak + 0.30 * band + 0.15 * fibre, 0, 1)
    col = np.where(t[..., None] < 0.5, dark + (mid - dark) * (t[..., None] / 0.5), mid + (hi - mid) * ((t[..., None] - 0.5) / 0.5) * 0.9)
    col *= (0.88 + 0.24 * fibre[..., None])
    part = (u < 0.006) | (u > 0.994)
    col[part] = tg.hexrgb("#3A2418")
    shift = np.clip(0.5 + (streak - 0.5) * 0.9, 0, 1)
    return col.astype(np.float32), shift.astype(np.float32)


def paint_eye(S, seed):
    ys, xs = np.mgrid[0:S, 0:S]
    x = (xs + 0.5) / S - 0.5
    y = 0.5 - (ys + 0.5) / S  # v up
    rho = np.hypot(x, y)
    ang = np.arctan2(y, x)
    sclera = tg.hexrgb("#E9E4DA")
    veins = tg.vnoise(np.stack([ang.ravel() * 6.0, rho.ravel() * 14.0, np.zeros(S * S)], 1).astype(np.float32), 1.0, seed + 5).reshape(S, S)
    col = np.tile(sclera, (S, S, 1))
    col = col * (1 - 0.10 * tg.smooth(rho, 0.16, 0.5)[..., None]) + tg.hexrgb("#C9807A") * (0.07 * veins * tg.smooth(rho, 0.2, 0.5))[..., None]
    iris_r = 0.130
    ir = rho / iris_r
    streak = tg.vnoise(np.stack([ang.ravel() * 5.0, rho.ravel() * 40.0, np.zeros(S * S)], 1).astype(np.float32), 1.0, seed + 6).reshape(S, S)
    hazel = tg.hexrgb("#6B7F4A")
    amber = tg.hexrgb("#A06A2A")
    dark = tg.hexrgb("#2F3B24")
    ic = hazel * (0.85 + 0.3 * streak[..., None])
    ic = ic * (1 - tg.smooth(0.62 - ir, 0.0, 0.5)[..., None]) + amber * tg.smooth(0.62 - ir, 0.0, 0.5)[..., None] * (0.7 + 0.5 * streak[..., None])
    ic = ic * (1 - 0.65 * tg.smooth(ir, 0.82, 1.0)[..., None]) + dark * 0.65 * tg.smooth(ir, 0.82, 1.0)[..., None]
    inside = (ir < 1.0)
    pupil = ir < 0.38
    col = np.where(inside[..., None], ic, col)
    col = np.where(pupil[..., None], tg.hexrgb("#06070A"), col)
    edge = tg.smooth(ir, 0.96, 1.04)
    col = np.where((ir >= 0.96)[..., None] & (ir < 1.05)[..., None], col * (1 - 0.5 * (1 - edge))[..., None], col)
    # catchlight mask: large soft upper-left, small lower-right
    c1 = np.hypot((x + 0.045) / 0.032, (y - 0.050) / 0.026)
    c2 = np.hypot((x - 0.040) / 0.013, (y + 0.040) / 0.011)
    mask = np.clip(tg.smooth(1.0 - c1, 0.0, 0.5) + 0.55 * tg.smooth(1.0 - c2, 0.0, 0.5), 0, 1)
    return col.astype(np.float32), mask.astype(np.float32)


def bake_all(ctx, mats):
    tex = ctx["tex_dir"]
    hero = ctx["hero"]
    sizes = hero.get("textures", {"body": 2048, "head": 2048, "hair": 1024})
    seed = ctx["seed"]
    parts = ctx["parts"]
    files = []
    # body atlas raster
    MAT = ctx["MAT"]
    A = tg.Atlas(sizes["body"])
    idmap = {"Body": "skin", "Under": "dress", "Redingote": "wool", "Boots": "boot", "Tails": "tail", "TailsLining": "lining",
             "Skirt": "dress", "Petticoat": "petticoat", "Cape": "cape", "Trim": "collar", "Bonnet": "bonnet", "Ribbons": "ribbon"}
    for name, (obj, kind) in sorted(parts.items()):
        if name not in idmap:
            continue
        uvs, ps, ns = mesh_tris(obj)
        A.raster(uvs, ps, ns, MAT[idmap[name]])
    A.dilate(6)
    alb, nrm, rgh, skm = paint_body(A, ctx, seed)
    write = lambda nm, arr: (tg.write_png(os.path.join(tex, nm), arr), files.append(nm))  # noqa: E731
    write("clara_body_albedo.png", tg.to_image(alb))
    write("clara_body_normal.png", tg.to_image(nrm))
    write("clara_body_rough.png", tg.to_image(rgh))
    write("clara_body_skinmask.png", tg.to_image(skm))
    # head
    Hh = tg.Atlas(sizes["head"])
    uvs, ps, ns = mesh_tris(parts["Head"][0])
    Hh.raster(uvs, ps, ns, 1)
    Hh.dilate(8)
    alb, nrm, rgh = paint_head(Hh, ctx, seed)
    write("clara_head_albedo.png", tg.to_image(alb))
    write("clara_head_normal.png", tg.to_image(nrm))
    write("clara_head_rough.png", tg.to_image(rgh))
    # hair, eyes
    col, shift = paint_hair(sizes["hair"], seed)
    write("clara_hair_albedo.png", tg.to_image(col))
    write("clara_hair_shift.png", tg.to_image(shift))
    col, mask = paint_eye(512, seed)
    write("clara_eye_albedo.png", tg.to_image(col))
    write("clara_eye_catch.png", tg.to_image(mask))
    game_root = os.path.abspath(os.path.join(tex, "..", "..", ".."))
    for nm in files:
        write_tex_import(os.path.join(tex, nm), game_root, lossless=nm.startswith(("clara_head_albedo", "clara_eye", "clara_hair_shift", "clara_body_skinmask")))
    return files


# ------------------------------------------------------------------ Godot import sidecars
import hashlib

_TEX_IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"
path="res://.godot/imported/{name}-{md5}.ctex"
metadata={{"vram_texture": {vram}}}

[deps]

source_file="{res}"
dest_files=["res://.godot/imported/{name}-{md5}.ctex"]

[params]

compress/mode={mode}
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={nm}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""


def write_tex_import(png_path, game_root, lossless):
    rel = os.path.relpath(png_path, game_root).replace(os.sep, "/")
    res = "res://" + rel
    name = os.path.basename(png_path)
    md5 = hashlib.md5(res.encode()).hexdigest()
    is_n = "normal" in name
    txt = _TEX_IMPORT.format(name=name, md5=md5, res=res, mode=0 if lossless else 2, nm=1 if is_n and not lossless else 0,
                             vram="false" if lossless else "true")
    with open(png_path + ".import", "w") as f:
        f.write(txt)


_GLB_IMPORT = """[remap]

importer="scene"
importer_version=1
type="PackedScene"
path="res://.godot/imported/{name}-{md5}.scn"

[deps]

source_file="{res}"
dest_files=["res://.godot/imported/{name}-{md5}.scn"]

[params]

nodes/root_type=""
nodes/root_name=""
nodes/root_script=null
mesh_library/use_node_names_as_mesh_names=false
array_mesh/deduplicate_surfaces=true
nodes/apply_root_scale=true
nodes/root_scale=1.0
nodes/import_as_skeleton_bones=false
nodes/use_name_suffixes=true
nodes/use_node_type_suffixes=true
meshes/ensure_tangents=true
meshes/generate_lods=false
meshes/create_shadow_meshes=true
meshes/light_baking=1
meshes/lightmap_texel_size=0.2
meshes/force_disable_compression=false
skins/use_named_skins=true
animation/import=true
animation/fps=30
animation/trimming=false
animation/remove_immutable_tracks=true
animation/import_rest_as_RESET=false
import_script/path=""
materials/extract=0
materials/extract_format=0
materials/extract_path=""
_subresources={{
"nodes": {{
"PATH:Armature/Skeleton3D": {{
"retarget/bone_map": Resource("res://data/characters/mpfb_game_engine.bonemap.tres")
}}
}}
}}
gltf/naming_version=2
gltf/embedded_image_handling=1
gltf/texture_map_mode=1
"""


def write_glb_import(glb_path, game_root):
    rel = os.path.relpath(glb_path, game_root).replace(os.sep, "/")
    res = "res://" + rel
    name = os.path.basename(glb_path)
    md5 = hashlib.md5(res.encode()).hexdigest()
    if not os.path.exists(glb_path + ".import"):
        with open(glb_path + ".import", "w") as f:
            f.write(_GLB_IMPORT.format(name=name, md5=md5, res=res))
