#!/usr/bin/env python3
"""Deterministic brand and diagram generator for Fog & Gaslight.

Writes SVG (hand-built primitives, no external fonts or images) and rasterises PNG with inkscape.
Outputs:
  assets/brand/        logo.svg/png (wordmark lockup), banner.svg/png (1200x360 hero), icon.svg/png (512 square),
                       favicon.svg, favicon-{16,32,48,180,192}.png, favicon.ico, icons/icon-<name>.svg/png (64 + 256 px)
  docs/img/            architecture.svg/png, character-pipeline.svg/png, asset-ladder.svg/png, case-loop.svg/png,
                       library-flow.svg/png
Palette = art/bible/look-bible.md section 3.1 (D1 Grimshaw Wet Gaslight, D3 Pearl Dawn Haze). Teal is Clara's colour.
Usage: python3 tools/docs/render_graphics.py [--no-png]
"""
import pathlib, shutil, subprocess, sys
from xml.sax.saxutils import escape

ROOT = pathlib.Path(__file__).resolve().parents[2]
BRAND = ROOT / "assets" / "brand"
IMG = ROOT / "docs" / "img"

# bible palette
NIGHT = "#1B2430"; DEEP = "#12181F"; FOG = "#6E7F86"; HAZE = "#8DA0A8"; MOON = "#7F95B0"
GAS = "#FFB45A"; GAS_DEEP = "#E08A3A"; TEAL = "#1F5C5A"; TEAL_LIT = "#3FA39C"; BRICK = "#6B3B2E"; SOOT = "#3A2620"
PAPER = "#D8C9A8"; INK = "#14110F"; PEARL = "#C8D0D0"; SULPHUR = "#A89A58"; OX = "#7A1E22"
SERIF = "Georgia, 'Times New Roman', serif"
SANS = "system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif"
MONO = "ui-monospace, 'Cascadia Code', 'Fira Code', Menlo, Consolas, monospace"


def svg(w, h, body, defs="", title=""):
    t = f"<title>{escape(title)}</title>" if title else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img">'
            f'{t}<defs>{defs}</defs>{body}</svg>\n')


def text(x, y, s, size, fill, family=SANS, weight="normal", anchor="start", spacing=0, opacity=1):
    sp = f' letter-spacing="{spacing}"' if spacing else ""
    op = f' fill-opacity="{opacity}"' if opacity != 1 else ""
    return (f'<text x="{x}" y="{y}" font-family="{family}" font-size="{size}" font-weight="{weight}" '
            f'fill="{fill}" text-anchor="{anchor}"{sp}{op}>{escape(s)}</text>')


COMMON_DEFS = f"""
<radialGradient id="halo" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="{GAS}" stop-opacity="0.95"/>
<stop offset="0.35" stop-color="{GAS}" stop-opacity="0.35"/><stop offset="1" stop-color="{GAS}" stop-opacity="0"/></radialGradient>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{DEEP}"/><stop offset="0.6" stop-color="{NIGHT}"/>
<stop offset="1" stop-color="#2B3A45"/></linearGradient>
<linearGradient id="fogA" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{HAZE}" stop-opacity="0"/><stop offset="1" stop-color="{HAZE}" stop-opacity="0.42"/></linearGradient>
<linearGradient id="fogB" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{FOG}" stop-opacity="0"/><stop offset="1" stop-color="{FOG}" stop-opacity="0.55"/></linearGradient>
"""


def lamp(cx, base, h, glow=True):
    """Gas lamp post silhouette with bracket-free square lantern. h = total height in px."""
    u = h / 100.0
    top = base - h
    parts = []
    if glow:
        parts.append(f'<circle cx="{cx}" cy="{top + 8*u:.1f}" r="{34*u:.1f}" fill="url(#halo)"/>')
    # post
    parts.append(f'<rect x="{cx-2.2*u:.1f}" y="{top+16*u:.1f}" width="{4.4*u:.1f}" height="{84*u:.1f}" fill="{DEEP}"/>')
    parts.append(f'<path d="M{cx-7*u:.1f} {base:.1f} L{cx-3.4*u:.1f} {base-14*u:.1f} L{cx+3.4*u:.1f} {base-14*u:.1f} L{cx+7*u:.1f} {base:.1f} Z" fill="{DEEP}"/>')
    parts.append(f'<rect x="{cx-5*u:.1f}" y="{top+34*u:.1f}" width="{10*u:.1f}" height="{2.6*u:.1f}" fill="{DEEP}"/>')  # ladder bar
    # lantern: cap, glass, base
    parts.append(f'<path d="M{cx-7.5*u:.1f} {top+3*u:.1f} L{cx:.1f} {top-4*u:.1f} L{cx+7.5*u:.1f} {top+3*u:.1f} Z" fill="{DEEP}"/>')
    parts.append(f'<rect x="{cx-5.5*u:.1f}" y="{top+3*u:.1f}" width="{11*u:.1f}" height="{13*u:.1f}" fill="{GAS}"/>')
    parts.append(f'<rect x="{cx-5.5*u:.1f}" y="{top+3*u:.1f}" width="{11*u:.1f}" height="{13*u:.1f}" fill="none" stroke="{DEEP}" stroke-width="{1.4*u:.1f}"/>')
    parts.append(f'<line x1="{cx:.1f}" y1="{top+3*u:.1f}" x2="{cx:.1f}" y2="{top+16*u:.1f}" stroke="{DEEP}" stroke-width="{1.2*u:.1f}"/>')
    parts.append(f'<rect x="{cx-6.5*u:.1f}" y="{top+16*u:.1f}" width="{13*u:.1f}" height="{2.4*u:.1f}" fill="{DEEP}"/>')
    return "".join(parts)


def skyline(w, y, color, seed, amp, opacity=1.0):
    """Deterministic roofline of chimneys and gables as one path."""
    pts = [(0, y)]
    x = 0
    s = seed
    while x < w:
        s = (s * 1103515245 + 12345) & 0x7FFFFFFF
        step = 26 + (s % 38)
        s = (s * 1103515245 + 12345) & 0x7FFFFFFF
        hh = (s % 100) / 100.0 * amp
        pts += [(x, y - hh), (x + step, y - hh)]
        x += step
        if (s >> 4) % 3 == 0:  # chimney stack
            pts += [(x - 10, y - hh), (x - 10, y - hh - 12), (x - 5, y - hh - 12), (x - 5, y - hh)]
    pts += [(w, y), (w, y + 400), (0, y + 400)]
    d = "M" + " L".join(f"{a:.0f} {b:.0f}" for a, b in pts) + " Z"
    return f'<path d="{d}" fill="{color}" fill-opacity="{opacity}"/>'


def scene(w, h, lamp_x, lamp_h, seed=7):
    """Night street panel: sky, three haze planes, soot roofline, lamp, wet-sett sheen."""
    b = [f'<rect width="{w}" height="{h}" fill="url(#sky)"/>']
    b.append(skyline(w, h * 0.62, "#2C3B4A", seed, h * 0.14, 0.7))
    b.append(f'<rect y="{h*0.42}" width="{w}" height="{h*0.4}" fill="url(#fogA)"/>')
    b.append(skyline(w, h * 0.74, SOOT, seed + 3, h * 0.12, 0.95))
    b.append(f'<rect y="{h*0.55}" width="{w}" height="{h*0.35}" fill="url(#fogB)"/>')
    b.append(f'<rect y="{h*0.84}" width="{w}" height="{h*0.16}" fill="{DEEP}"/>')
    b.append(f'<ellipse cx="{lamp_x}" cy="{h*0.9}" rx="{lamp_h*0.4}" ry="{h*0.035}" fill="{GAS}" fill-opacity="0.28"/>')
    b.append(lamp(lamp_x, h * 0.87, lamp_h))
    return "".join(b)


# ----------------------------------------------------------------- brand
def make_icon():
    s = 512
    body = (f'<rect width="{s}" height="{s}" rx="96" fill="url(#sky)"/>'
            + skyline(s, 330, "#2C3B4A", 11, 70, 0.8)
            + f'<rect y="200" width="{s}" height="190" fill="url(#fogA)"/>'
            + skyline(s, 400, SOOT, 5, 60)
            + f'<rect y="290" width="{s}" height="170" fill="url(#fogB)"/>'
            + f'<path d="M0 430 H512 V512 H0 Z" fill="{DEEP}"/>'
            + f'<ellipse cx="256" cy="448" rx="150" ry="14" fill="{GAS}" fill-opacity="0.3"/>'
            + lamp(256, 440, 340)
            + f'<path d="M96 468 Q256 424 416 468" fill="none" stroke="{TEAL_LIT}" stroke-width="14" stroke-linecap="round"/>')
    clip = '<clipPath id="rr"><rect width="512" height="512" rx="96"/></clipPath>'
    return svg(s, s, f'<g clip-path="url(#rr)">{body}</g>', COMMON_DEFS + clip, "Fog & Gaslight icon")


def make_favicon():
    s = 64
    body = (f'<rect width="64" height="64" rx="12" fill="{NIGHT}"/>'
            f'<circle cx="32" cy="22" r="22" fill="url(#halo)"/>'
            f'<rect x="29.5" y="18" width="5" height="40" fill="{DEEP}"/>'
            f'<rect x="24" y="10" width="16" height="16" fill="{GAS}" stroke="{DEEP}" stroke-width="3"/>'
            f'<path d="M20 12 L32 3 L44 12 Z" fill="{DEEP}"/>'
            f'<path d="M10 56 Q32 48 54 56" fill="none" stroke="{TEAL_LIT}" stroke-width="4" stroke-linecap="round"/>')
    return svg(s, s, body, COMMON_DEFS, "Fog & Gaslight favicon")


def make_banner():
    w, h = 1200, 360
    body = scene(w, h, 150, 250, seed=9)
    body += f'<rect width="{w}" height="{h}" fill="{DEEP}" fill-opacity="0.18"/>'
    body += text(300, 172, "FOG & GASLIGHT", 84, PAPER, SERIF, "bold", spacing=6)
    body += f'<rect x="304" y="196" width="240" height="6" rx="3" fill="{TEAL_LIT}"/>'
    body += f'<rect x="556" y="196" width="60" height="6" rx="3" fill="{GAS}"/>'
    body += text(304, 240, "A lady-detective action mystery. London, 1854.", 30, PEARL, SERIF)
    body += text(304, 282, "Godot 4.7  |  procedural-first assets  |  Case 1: The Water Is Clean", 20, HAZE, MONO)
    body += text(304, 314, "Clara Vane  |  Mrs Okafor  |  Inspector Hale  |  Finn  |  Slade", 18, FOG, MONO)
    return svg(w, h, body, COMMON_DEFS, "Fog & Gaslight hero banner")


def make_logo():
    w, h = 720, 220
    body = f'<rect width="{w}" height="{h}" rx="24" fill="{NIGHT}"/>'
    body += f'<g transform="translate(20 10) scale(0.4)">{make_icon_group()}</g>'
    body += text(250, 108, "FOG &", 66, PAPER, SERIF, "bold", spacing=5)
    body += text(250, 172, "GASLIGHT", 66, GAS, SERIF, "bold", spacing=5)
    body += f'<rect x="252" y="188" width="260" height="6" rx="3" fill="{TEAL_LIT}"/>'
    return svg(w, h, body, COMMON_DEFS, "Fog & Gaslight logo")


def make_icon_group():
    inner = make_icon()
    start = inner.index("<g clip-path")
    end = inner.rindex("</g>") + 4
    return inner[start:end].replace('id="rr"', 'id="rr"')


# ---- category icons (64x64, stroke 3, one palette) ----
def cat_icon(name, shapes):
    body = (f'<rect width="64" height="64" rx="14" fill="{NIGHT}" stroke="{GAS_DEEP}" stroke-width="2"/>'
            f'<g fill="none" stroke="{PAPER}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">{shapes}</g>')
    return svg(64, 64, body, "", f"{name} icon")


ICONS = {
    "characters": f'<circle cx="32" cy="24" r="9"/><path d="M14 54 Q14 38 32 38 Q50 38 50 54"/><path d="M22 18 Q32 6 42 18" stroke="{TEAL_LIT}"/>',
    "art": f'<rect x="12" y="14" width="40" height="32" rx="2"/><path d="M12 40 L26 28 L36 36 L44 30 L52 38" stroke="{GAS}"/><circle cx="42" cy="22" r="3"/><path d="M20 54 H44"/>',
    "audio": f'<path d="M24 46 V16 L46 12 V42"/><circle cx="19" cy="46" r="5" stroke="{GAS}"/><circle cx="41" cy="42" r="5" stroke="{GAS}"/>',
    "tools": f'<path d="M40 12 A12 12 0 0 0 30 28 L12 46 Q10 52 16 52 Q20 54 22 50 L38 34 A12 12 0 0 0 52 24 L44 30 L36 26 L34 18 Z" stroke="{PAPER}"/>',
    "story": f'<path d="M10 16 Q22 12 32 18 Q42 12 54 16 V50 Q42 46 32 52 Q22 46 10 50 Z"/><path d="M32 18 V52"/><path d="M16 26 Q22 24 27 27 M16 34 Q22 32 27 35 M37 27 Q42 24 48 26 M37 35 Q42 32 48 34" stroke="{GAS}"/>',
    "assets": f'<path d="M32 10 L52 20 V44 L32 54 L12 44 V20 Z"/><path d="M12 20 L32 30 L52 20 M32 30 V54" stroke="{TEAL_LIT}"/>',
    "docs": f'<path d="M16 8 H38 L50 20 V56 H16 Z"/><path d="M38 8 V20 H50"/><path d="M22 30 H44 M22 38 H44 M22 46 H36" stroke="{GAS}"/>',
}


# ----------------------------------------------------------------- diagram kit
DIAG_DEFS = COMMON_DEFS


def box(x, y, w, h, title, lines=(), fill=NIGHT, stroke=GAS_DEEP, tcolor=PAPER, size=17, lsize=13.5):
    b = [f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="10" fill="{fill}" stroke="{stroke}" stroke-width="2"/>']
    b.append(text(x + w / 2, y + 26, title, size, tcolor, SANS, "bold", "middle"))
    for i, ln in enumerate(lines):
        b.append(text(x + w / 2, y + 48 + i * 19, ln, lsize, HAZE, MONO, anchor="middle"))
    return "".join(b)


def arrow(x1, y1, x2, y2, color=GAS, dash=False):
    d = ' stroke-dasharray="6 5"' if dash else ""
    return (f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="2.5"{d} marker-end="url(#ah)"/>')


ARROW_DEF = f'<marker id="ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 Z" fill="{GAS}"/></marker>'


def diagram(w, h, title, body):
    bg = (f'<rect width="{w}" height="{h}" fill="{DEEP}"/>'
          f'<rect x="1" y="1" width="{w-2}" height="{h-2}" rx="14" fill="none" stroke="{FOG}" stroke-opacity="0.5"/>')
    return svg(w, h, bg + text(24, 36, title, 22, GAS, SERIF, "bold") + body, DIAG_DEFS + ARROW_DEF, title)


def make_architecture():
    b = []
    # layer 1 design
    b.append(box(24, 60, 250, 92, "Design inputs", ["spec/ (read-only)", "art/bible, prompts, reviews"]))
    b.append(box(300, 60, 250, 92, "Data contracts (JSON)", ["mystery/v1  dialog/v1", "district/v1  look/v1  props/v1", "character/v1  audio/v1"]))
    b.append(box(576, 60, 250, 92, "Tooling (tools/)", ["chars: Blender+MPFB2", "audio, art, docs, assets"]))
    b.append(arrow(274, 106, 298, 106)); b.append(arrow(550, 106, 574, 106))
    # godot
    b.append(f'<rect x="24" y="186" width="802" height="260" rx="12" fill="{NIGHT}" fill-opacity="0.6" stroke="{TEAL_LIT}" stroke-width="2"/>')
    b.append(text(40, 212, "Godot 4.7 project (game/)", 16, TEAL_LIT, SANS, "bold"))
    b.append(box(300, 226, 250, 68, "Events (signal bus)", ["every module talks here"], stroke=GAS))
    b.append(box(44, 226, 232, 68, "Game", ["state, mode, level"]))
    b.append(box(574, 226, 232, 68, "Settings / Defs", ["quality presets, tables"]))
    b.append(box(44, 330, 180, 76, "Casebook", ["clues, facts,", "composure"]))
    b.append(box(238, 330, 180, 76, "DialogRunner", ["dialog/v1 nodes,", "press, present"]))
    b.append(box(432, 330, 180, 76, "LookManager", ["look/v1, fog,", "wetness"]))
    b.append(box(626, 330, 180, 76, "Scenes + scripts", ["player, camera,", "combat, vfx"]))
    for x, t in zip((134, 328, 522, 716), (340, 395, 455, 510)):
        b.append(arrow(x, 330, t, 297, FOG, True))
    b.append(arrow(425, 152, 425, 224))
    b.append(box(24, 470, 380, 64, "Assets", ["game/assets (GLB, textures)", "assets/library (index)"]))
    b.append(box(446, 470, 380, 64, "Verification", ["run_tests.sh, headless Godot,", "art/reviews rubric"]))
    b.append(arrow(200, 470, 200, 449, FOG, True)); b.append(arrow(636, 470, 636, 449, FOG, True))
    b.append(arrow(700, 152, 700, 184, FOG, True))
    return diagram(850, 580, "Fog & Gaslight: system architecture", "".join(b))


def make_pipeline():
    b = []
    steps = [("character/v1 recipe", ["data/characters/", "<id>.json, seed"]),
             ("validate", ["schema_validate.py", "exit 2 on bad"]),
             ("Blender + MPFB2", ["build_character.py", "hero_build.py"]),
             ("GLB + build.json", ["rigged, springs,", "sha256 stable"]),
             ("Godot import", ["BoneMap to Humanoid", ".glb.import"]),
             ("CharacterLoader", ["spawn, clips,", "springs, materials"])]
    x = 24
    for i, (t, ls) in enumerate(steps):
        b.append(box(x, 70, 150, 90, t, ls, size=14.5, lsize=12))
        if i:
            b.append(arrow(x - 24, 115, x - 2, 115))
        x += 174
    b.append(box(24, 220, 300, 80, "Textures (hero_tex.py)", ["numpy, hash noise, fixed zlib", "byte-identical PNG"], stroke=TEAL_LIT))
    b.append(box(372, 220, 300, 80, "Garments (JSON recipes)", ["coat_frock, redingote_clara,", "pelerine, bonnet, boots"], stroke=TEAL_LIT))
    b.append(box(720, 220, 300, 80, "Clips (CC0 UAL)", ["Idle, Walk, Sprint, Roll,", "Punch via fetch_ual.sh"], stroke=TEAL_LIT))
    b.append(arrow(174, 220, 400, 162, TEAL_LIT, True)); b.append(arrow(522, 220, 440, 162, TEAL_LIT, True)); b.append(arrow(870, 220, 740, 162, TEAL_LIT, True))
    b.append(box(24, 350, 480, 70, "Reel (clara_reel.sh, Xvfb + Godot)", ["poses x lamp / fog / interior setups -> contact sheets"]))
    b.append(box(540, 350, 480, 70, "Review (art/reviews rubric)", ["scored against the look bible; gate 75 for the reel"]))
    b.append(arrow(504, 385, 538, 385))
    b.append(arrow(1000, 160, 1000, 330, FOG, True)); b.append(f'<line x1="1000" y1="330" x2="400" y2="330" stroke="{FOG}" stroke-width="2.5" stroke-dasharray="6 5"/>')
    b.append(arrow(400, 330, 400, 348, FOG, True))
    return diagram(1050, 450, "Procedural character pipeline (rung 1 and 2, zero credits)", "".join(b))


def make_ladder():
    b = []
    rungs = [("1  Pure code", "recipe + seed -> mesh, texture, sound, level", "deterministic, free", TEAL_LIT),
             ("2  CC0 library, parametrised", "MPFB2 humans, UAL clips, CC0 PBR textures", "deterministic given inputs, free", TEAL_LIT),
             ("3  LLM-authored recipe or data", "Claude scripts and cases; Gemini concepts", "recipe deterministic, plan quota", GAS_DEEP),
             ("4  Generator (Meshy and similar)", "organic hero shapes, odd props only", "remote, credits, frozen once made", OX)]
    for i, (t, d, c, col) in enumerate(rungs):
        y = 62 + i * 92
        b.append(f'<rect x="{24 + i*30}" y="{y}" width="{700 - i*30}" height="76" rx="10" fill="{NIGHT}" stroke="{col}" stroke-width="2.5"/>')
        b.append(text(44 + i * 30, y + 30, t, 19, PAPER, SANS, "bold"))
        b.append(text(44 + i * 30, y + 52, d, 14, HAZE, MONO))
        b.append(text(44 + i * 30, y + 68, c, 12.5, col, MONO))
    b.append(text(24, 444, "Pick the first rung that gives acceptable quality; move down only with a recorded reason (spec/16 section 2).", 14, PEARL, SANS))
    return diagram(750, 470, "The asset ladder", "".join(b))


def make_caseloop():
    b = []
    nodes = [("Explore", ["walk, look,", "clue spots shimmer"], 24, 80), ("Examine", ["rotate, zoom,", "mark detail"], 244, 80),
             ("Dialog", ["press, present", "evidence"], 464, 80), ("Casebook", ["clues + facts"], 684, 80),
             ("Deduction board", ["link 2-3 clues", "wrong link = composure"], 684, 230), ("Gate opens", ["new location", "or NPC"], 464, 230),
             ("Brawl / chase", ["counter, dodge,", "lose the runner"], 244, 230), ("Accusation", ["right suspect +", "facts = solved"], 24, 230)]
    for t, ls, x, y in nodes:
        b.append(box(x, y, 190, 84, t, ls))
    b.append(arrow(214, 122, 242, 122)); b.append(arrow(434, 122, 462, 122)); b.append(arrow(654, 122, 682, 122))
    b.append(arrow(779, 164, 779, 228)); b.append(arrow(682, 272, 656, 272)); b.append(arrow(462, 272, 436, 272)); b.append(arrow(242, 272, 216, 272))
    b.append(arrow(119, 230, 119, 168, FOG, True)); b.append(text(130, 200, "next lead: back to explore", 12.5, FOG, MONO))
    b.append(text(24, 360, "Composure replaces game over: at zero the suspect walks out and you take a longer route (spec/06).", 14, PEARL, SANS))
    return diagram(900, 390, "Case loop: think, then act", "".join(b))


def make_libflow():
    b = []
    b.append(box(24, 70, 220, 88, "Sources", ["git-tracked files:", "art, game, tools, docs"]))
    b.append(box(290, 70, 240, 88, "build_library.py", ["scan, classify, sha256", "deterministic, --check"], stroke=TEAL_LIT))
    b.append(box(576, 70, 150, 88, "manifest.json", ["machine view"]))
    b.append(box(576, 190, 150, 88, "INDEX.md", ["human view"]))
    b.append(arrow(244, 114, 288, 114)); b.append(arrow(530, 100, 574, 100)); b.append(arrow(530, 128, 574, 230, GAS))
    b.append(box(24, 190, 506, 88, "Not stored in the library", ["binaries are referenced by path, size and sha256", "never copied; raw downloads stay in assets/_incoming"], fill=DEEP, stroke=FOG))
    return diagram(760, 310, "Asset library flow", "".join(b))


# ----------------------------------------------------------------- output
def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8", newline="\n")


def rasterise(svg_path, png_path, size=None):
    args = ["inkscape", str(svg_path), "--export-type=png", f"--export-filename={png_path}"]
    if size:
        args += [f"--export-width={size}", f"--export-height={size}"]
    r = subprocess.run(args, capture_output=True, text=True)
    if r.returncode != 0 or not png_path.exists():
        raise SystemExit(f"rasterise failed for {svg_path}: {r.stderr[:300]}")


def main():
    png = "--no-png" not in sys.argv
    jobs = [(BRAND / "banner", make_banner(), None), (BRAND / "logo", make_logo(), None), (BRAND / "icon", make_icon(), None),
            (BRAND / "favicon", make_favicon(), None),
            (IMG / "architecture", make_architecture(), None), (IMG / "character-pipeline", make_pipeline(), None),
            (IMG / "asset-ladder", make_ladder(), None), (IMG / "case-loop", make_caseloop(), None),
            (IMG / "library-flow", make_libflow(), None)]
    for name, s in ICONS.items():
        jobs.append((BRAND / "icons" / f"icon-{name}", cat_icon(name, s), 256))
    for base, content, sz in jobs:
        write(base.with_suffix(".svg"), content)
        if png:
            rasterise(base.with_suffix(".svg"), base.with_suffix(".png"), sz)
    if png:
        for n in (16, 32, 48, 180, 192):
            rasterise(BRAND / "favicon.svg", BRAND / f"favicon-{n}.png", n)
        if shutil.which("magick"):
            subprocess.run(["magick", str(BRAND / "favicon-16.png"), str(BRAND / "favicon-32.png"), str(BRAND / "favicon-48.png"), str(BRAND / "favicon.ico")], check=True)
        # square 512 icon is rendered at its native size; a 256 copy for README thumbnails
        rasterise(BRAND / "icon.svg", BRAND / "icon-256.png", 256)
    print(f"wrote {len(jobs)} svg" + (" + png" if png else ""))


if __name__ == "__main__":
    main()
