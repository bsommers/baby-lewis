"""Deterministic texture helpers for hero characters (numpy only; runs inside Blender's Python).

- hash-based value noise (3D positions or 2D uv), fbm
- triangle rasteriser: bakes per-vertex attributes (position, normal, material id, aux) into UV-space buffers
- 8-bit PNG writer (zlib level 6, no timestamps => byte-identical output)
"""
import struct
import zlib

import numpy as np


# ------------------------------------------------------------------ noise
def _hash3(ix, iy, iz, seed):
    h = (ix.astype(np.uint32) * np.uint32(73856093)) ^ (iy.astype(np.uint32) * np.uint32(19349663)) \
        ^ (iz.astype(np.uint32) * np.uint32(83492791)) ^ np.uint32(seed * 2654435761 % 4294967296)
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h = h ^ (h >> np.uint32(16))
    return (h & np.uint32(0xFFFFFF)).astype(np.float32) / np.float32(0xFFFFFF)


def vnoise(p, freq, seed=0):
    """value noise in [0,1] at points p (N,3) (use z=0 for 2D)."""
    q = p.astype(np.float32) * np.float32(freq)
    f = np.floor(q)
    t = q - f
    t = t * t * (3 - 2 * t)
    i = f.astype(np.int64)
    out = np.zeros(len(p), np.float32)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[:, 0] if dx else 1 - t[:, 0]) * (t[:, 1] if dy else 1 - t[:, 1]) * (t[:, 2] if dz else 1 - t[:, 2])
                out += w * _hash3(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return out


def fbm(p, freq, octaves=4, seed=0):
    amp, tot, out = 1.0, 0.0, np.zeros(len(p), np.float32)
    for o in range(octaves):
        out += amp * vnoise(p, freq * (2 ** o), seed + o * 17)
        tot += amp
        amp *= 0.5
    return out / tot


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ colour
def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


# ------------------------------------------------------------------ rasteriser
class Atlas:
    """UV-space buffers. attrs: pos(3) nrm(3) mat(1) aux(4). uv in [0,1], v up (image row 0 = v 1)."""

    def __init__(self, size):
        self.size = size
        self.cov = np.zeros((size, size), bool)
        self.pos = np.zeros((size, size, 3), np.float32)
        self.nrm = np.zeros((size, size, 3), np.float32)
        self.mat = np.zeros((size, size), np.int16)
        self.aux = np.zeros((size, size, 4), np.float32)
        self.uv = np.zeros((size, size, 2), np.float32)

    def raster(self, tris_uv, tris_pos, tris_nrm, mat_id, tris_aux=None):
        """tris_uv (T,3,2), tris_pos (T,3,3), tris_nrm (T,3,3), tris_aux (T,3,4) optional."""
        S = self.size
        px = tris_uv * S  # pixel coords, y up
        for t in range(len(px)):
            a, b, c = px[t]
            x0 = max(int(np.floor(min(a[0], b[0], c[0]))) - 1, 0)
            x1 = min(int(np.ceil(max(a[0], b[0], c[0]))) + 1, S - 1)
            y0 = max(int(np.floor(min(a[1], b[1], c[1]))) - 1, 0)
            y1 = min(int(np.ceil(max(a[1], b[1], c[1]))) + 1, S - 1)
            if x1 < x0 or y1 < y0:
                continue
            xs = np.arange(x0, x1 + 1, dtype=np.float32) + 0.5
            ys = np.arange(y0, y1 + 1, dtype=np.float32) + 0.5
            X, Y = np.meshgrid(xs, ys)
            d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(d) < 1e-9:
                continue
            l0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / d
            l1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / d
            l2 = 1 - l0 - l1
            e = -0.02
            m = (l0 >= e) & (l1 >= e) & (l2 >= e)
            if not m.any():
                continue
            iy, ix = np.nonzero(m)
            L = np.stack([l0[m], l1[m], l2[m]], 1).astype(np.float32)
            gy, gx = iy + y0, ix + x0
            self.pos[gy, gx] = L @ tris_pos[t]
            self.nrm[gy, gx] = L @ tris_nrm[t]
            self.mat[gy, gx] = mat_id
            if tris_aux is not None:
                self.aux[gy, gx] = L @ tris_aux[t]
            self.uv[gy, gx] = np.stack([(gx + 0.5) / S, (gy + 0.5) / S], 1)
            self.cov[gy, gx] = True

    def dilate(self, iters=6):
        for _ in range(iters):
            miss = ~self.cov
            if not miss.any():
                break
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                src_cov = np.roll(self.cov, (dy, dx), (0, 1))
                take = miss & src_cov
                if take.any():
                    for arr in (self.pos, self.nrm, self.aux, self.uv):
                        arr[take] = np.roll(arr, (dy, dx), (0, 1))[take]
                    self.mat[take] = np.roll(self.mat, (dy, dx), (0, 1))[take]
                    self.cov |= take
                    miss = ~self.cov


def to_image(rgb):
    """float (H,W,C) with y-up rows -> uint8 with row 0 = top."""
    return (np.clip(rgb[::-1], 0, 1) * 255.0 + 0.5).astype(np.uint8)


def write_png(path, arr):
    """arr uint8 (H,W) or (H,W,3|4)."""
    arr = np.ascontiguousarray(arr)
    h, w = arr.shape[:2]
    ch = 1 if arr.ndim == 2 else arr.shape[2]
    ctype = {1: 0, 3: 2, 4: 6}[ch]
    raw = b"".join(b"\x00" + arr[y].tobytes() for y in range(h))

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ctype, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def normal_from_height(h, strength):
    """tangent-space normal map (OpenGL/Godot convention: +Y up in image) from a height field (y-up rows)."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    n = np.stack([-gx * strength, -gy * strength, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5
