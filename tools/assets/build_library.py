#!/usr/bin/env python3
"""Build the asset library index: assets/library/manifest.json (machine) and INDEX.md (human).

A tracking copy of everything developed in this repo. It REFERENCES files (path, size, sha256); it never copies
binaries. Deterministic: sorted, no timestamps, same tree gives byte-identical output.

  python3 tools/assets/build_library.py            write manifest.json and INDEX.md
  python3 tools/assets/build_library.py --check    exit 1 if the files on disk differ from a fresh build
                                                   (git_tracked is ignored unless --strict, because a commit flips it)
Entry fields: id, type, path, status (concept|approved|built|planned), source, credits, review_score, git_tracked,
sha256, size_bytes, notes. Virtual entries (audio cues, catalogue props) use path "file#id" and hash their JSON.
Score and credit data come from art/reviews/2026-12-06-mood-frames-round1.md and spec/16. Unknown = null, never guessed.
"""
import argparse, collections, hashlib, json, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIB = ROOT / "assets" / "library"
STATUSES = ("concept", "approved", "built", "planned")
REVIEW = ROOT / "art" / "reviews" / "2026-12-06-mood-frames-round1.md"
SKIP_SUFFIX = (".uid", ".import")
COLLAPSE = ("tools/swarm-tracker/",)        # vendored dashboard: one entry for the whole directory
SELF = ("assets/library/",)                  # never index the index

# (regex on path, type, status, source/tool). First match wins.
RULES = [
    (r"^art/reviews/shots/moods/.*\.png$", "mood-frame", None, "meshy_text_to_image (nano-banana)"),
    (r"^art/reviews/shots/agy-test/", "concept-image", "concept", "agy (Gemini image)"),
    (r"^art/concepts/agy/.*\.json$", "concept-meta", "concept", "agy"),
    (r"^art/concepts/agy/", "concept-image", "concept", "agy (Gemini image)"),
    (r"^art/reviews/shots/w1f/", "lookdev-shot", "built", "tools/shot.sh (Godot)"),
    (r"^art/reviews/clara-reel-r1/", "reel-frame", "built", "tools/chars/clara_reel.sh"),
    (r"^art/reviews/.*\.md$", "review", "built", "Claude review against art/reviews/README.md rubric"),
    (r"^art/prompts/characters/", "prompt-character", "planned", "hand-authored JSON (Meshy chain not run)"),
    (r"^art/prompts/look/", "prompt-look", "built", "hand-authored JSON"),
    (r"^art/prompts/props/", "prompt-prop", "planned", "hand-authored JSON"),
    (r"^art/bible/look-bible\.md$", "bible", "approved", "Claude (look-bible); owner approved D1+D3"),
    (r"^art/bible/", "bible", "concept", "Claude (character/district bible)"),
    (r"^art/audio/prompts/", "audio-prompt", "built", "tools/audio/make_flow_prompts.py"),
    (r"^game/assets/characters/clips/.*\.glb$", "animation-clip", "built", "tools/chars/extract_clips.py (CC0 Quaternius UAL)"),
    (r"^game/assets/characters/.*\.build\.json$", "build-record", "built", "tools/chars/build_character.py / hero_build.py"),
    (r"^game/assets/characters/.*\.glb$", "character-glb", "built", "tools/chars (Blender + MPFB2, procedural)"),
    (r"^game/assets/characters/.*\.png$", "texture", "built", "tools/chars/hero_tex.py (procedural)"),
    (r"^game/assets/characters/LICENSES\.md$", "licence-record", "built", "hand-written"),
    (r"^game/assets/props/catalog\.json$", "catalogue", "planned", "hand-authored props/v1"),
    (r"^game/data/characters/garments/", "garment-recipe", "built", "hand-authored JSON"),
    (r"^game/data/characters/.*\.bonemap\.tres$", "bonemap", "built", "game/scripts/characters/bone_maps.gd"),
    (r"^game/data/characters/character\.schema\.json$", "schema", "built", "hand-authored"),
    (r"^game/data/characters/", "character-recipe", "built", "hand-authored character/v1"),
    (r"^game/data/audio/", "audio-manifest", "built", "hand-authored audio/v1"),
    (r"^game/data/cases/", "case-data", "built", "hand-authored mystery/v1"),
    (r"^game/data/dialog/", "dialog-data", "built", "hand-authored dialog/v1"),
    (r"^game/data/look/", "look-preset", "built", "hand-authored look/v1"),
    (r"^game/vfx/", "vfx", "built", "Godot shaders, materials and defs"),
    (r"^game/tests/", "test", "built", "headless Godot tests"),
    (r"^game/(scripts|autoload)/", "game-code", "built", "GDScript"),
    (r"^game/scenes/", "scene", "built", "Godot scene"),
    (r"^game/", "game-config", "built", "Godot project"),
    (r"^tools/", "tool", "built", "tooling script"),
    (r"^assets/brand/", "brand-graphic", "built", "tools/docs/render_graphics.py"),
    (r"^docs/img/", "diagram", "built", "tools/docs/render_graphics.py"),
    (r"^docs/", "doc", "built", "documentation"),
    (r"^spec/", "spec", "concept", "design spec (draft)"),
    (r"^\.claude/", "agent-config", "built", "Claude Code config"),
    (r"^[^/]+$", "doc", "built", "documentation"),
]
RULES = [(re.compile(a), b, c, d) for a, b, c, d in RULES]


def sha256_file(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def sha256_text(s):
    return hashlib.sha256(s.encode("utf-8")).hexdigest()


def git_lines(*args):
    r = subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True, text=True)
    return r.stdout.splitlines() if r.returncode == 0 else None


def parse_scores():
    """Mood-frame scores per frame number: {'01': {'r1': 78, 'r2': None, 'v1': 'PASS'}, ...}"""
    out = {}
    if not REVIEW.exists():
        return out
    for line in REVIEW.read_text(encoding="utf-8").splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) == 4 and re.fullmatch(r"\d\d", cells[0]) and cells[2].isdigit():     # round 1 table
            out.setdefault(cells[0], {}).update(r1=int(cells[2]), v1=cells[3])
        elif len(cells) == 5 and re.fullmatch(r"\d\d", cells[0]):                          # round 2 table
            m = re.search(r"(\d+)", cells[3])
            out.setdefault(cells[0], {}).update(r2=int(m.group(1)) if m else None, v2=cells[4])
    return out


def classify(rel):
    for rx, typ, status, source in RULES:
        if rx.search(rel):
            return typ, status, source
    return "other", "built", "unclassified"


def entry(rel, typ, status, source, tracked, sha, size, credits=None, score=None, notes=""):
    assert status in STATUSES, (rel, status)
    return {"id": f"{typ}:{rel}", "type": typ, "path": rel, "status": status, "source": source, "credits": credits,
            "review_score": score, "git_tracked": tracked, "sha256": sha, "size_bytes": size, "notes": notes}


def file_entries(files, tracked_set, scores):
    out = []
    collapsed = collections.defaultdict(list)
    for rel in files:
        if rel.endswith(SKIP_SUFFIX) or rel.startswith(SELF):
            continue
        hit = next((c for c in COLLAPSE if rel.startswith(c)), None)
        if hit:
            collapsed[hit].append(rel)
            continue
        p = ROOT / rel
        if not p.is_file():
            continue
        typ, status, source = classify(rel)
        credits = score = None
        notes = ""
        if typ == "mood-frame":
            m = re.match(r"(\d\d)_.*?(_r2)?\.png$", pathlib.Path(rel).name)
            n, r2 = m.group(1), bool(m.group(2))
            s = scores.get(n, {})
            score = s.get("r2") if r2 else s.get("r1")
            verdict = s.get("v2") if r2 else s.get("v1")
            status = "approved" if verdict and verdict.startswith("PASS") else "concept"
            credits = 3
            notes = "round 2 re-roll (approximate score, visual estimate)" if r2 else "round 1" + (
                "; superseded by the _r2 frame" if "r2" in s else "")
            if verdict:
                notes += f"; verdict {verdict}"
        elif typ == "concept-image":
            notes = "agy test image; plan quota, no credits"
            credits = 0
        elif typ in ("character-glb", "texture", "animation-clip", "build-record", "reel-frame"):
            credits = 0
            if typ == "character-glb":
                notes = "review score not recorded in repo" if "clara" in rel else "P1a spike: passes recipe, determinism, import, spring tests"
            if typ == "reel-frame":
                notes = "reel round 1; no numeric score recorded in repo"
        elif typ == "review":
            notes = "scores for mood frames 01-10 (r1) and 02,04,05,10 (r2)" if "mood-frames" in rel else "rubric"
        out.append(entry(rel, typ, status, source, rel in tracked_set, sha256_file(p), p.stat().st_size, credits, score, notes))
    for prefix, rels in sorted(collapsed.items()):
        rels = sorted(rels)
        h = hashlib.sha256()
        size = 0
        for rel in rels:
            h.update(rel.encode() + b"\0" + sha256_file(ROOT / rel).encode() + b"\n")
            size += (ROOT / rel).stat().st_size
        out.append(entry(prefix.rstrip("/"), "tool-group", "built", "vendored swarm tracker dashboard",
                         all(r in tracked_set for r in rels), h.hexdigest(), size, notes=f"{len(rels)} files"))
    return out


def virtual_entries(tracked_set):
    out = []
    cues = ROOT / "game/data/audio/cues.json"
    if cues.exists():
        for c in json.loads(cues.read_text(encoding="utf-8"))["cues"]:
            out.append(entry(f"game/data/audio/cues.json#{c['id']}", "audio-cue", "planned",
                             "Flow Music (Lyria 3.5) by hand, or tools/audio/score.py", tracked_set.__contains__("game/data/audio/cues.json"),
                             sha256_text(json.dumps(c, sort_keys=True)), len(json.dumps(c, sort_keys=True)), 0,
                             notes=f"{c['role']}, ~{c['duration_s']} s, {c['mode']}; no audio file exists yet"))
    cat = ROOT / "game/assets/props/catalog.json"
    if cat.exists():
        for p in json.loads(cat.read_text(encoding="utf-8"))["props"]:
            st = {"planned": "planned", "generated": "built", "imported": "built", "rejected": "concept"}.get(p.get("status"), "planned")
            out.append(entry(f"game/assets/props/catalog.json#{p['id']}", "prop", st, f"{p.get('source')} / {p.get('method')}",
                             "game/assets/props/catalog.json" in tracked_set, sha256_text(json.dumps(p, sort_keys=True)),
                             len(json.dumps(p, sort_keys=True)), None, notes=f"{p.get('class')}, target {p.get('targetTris')} tris"))
    return out


def build():
    tracked = git_lines("ls-files")
    files = git_lines("ls-files", "-co", "--exclude-standard")
    if files is None:
        files = [str(p.relative_to(ROOT)) for p in ROOT.rglob("*") if p.is_file() and ".git" not in p.parts]
    tracked_set = set(tracked or [])
    entries = file_entries(sorted(set(files)), tracked_set, parse_scores()) + virtual_entries(tracked_set)
    entries.sort(key=lambda e: (e["type"], e["path"]))
    ids = [e["id"] for e in entries]
    assert len(ids) == len(set(ids)), "duplicate ids"
    manifest = {"schema": "assets-library/v1", "generator": "tools/assets/build_library.py", "count": len(entries), "entries": entries}
    return manifest, render_index(manifest)


def human(n):
    for u in ("B", "KB", "MB", "GB"):
        if n < 1024 or u == "GB":
            return f"{n:.0f} {u}" if u == "B" else f"{n:.1f} {u}"
        n /= 1024


def render_index(m):
    es = m["entries"]
    L = ["# Asset library index", "",
         "Generated by `tools/assets/build_library.py`. Do not edit by hand; run the script. It references files by path, size and sha256 and copies nothing.",
         "Machine view: [manifest.json](manifest.json). Statuses: concept, approved, built, planned. `tracked` is whether git tracks the file. Credits are Meshy credits (0 means free tools; blank means unknown).", ""]
    by_type = collections.defaultdict(list)
    for e in es:
        by_type[e["type"]].append(e)
    L += ["## Summary", "", "| type | entries | concept | approved | built | planned | size |", "|---|---:|---:|---:|---:|---:|---:|"]
    for t in sorted(by_type):
        c = collections.Counter(e["status"] for e in by_type[t])
        phys = sum(e["size_bytes"] for e in by_type[t] if "#" not in e["path"])
        L.append(f"| [{t}](#{t}) | {len(by_type[t])} | {c['concept']} | {c['approved']} | {c['built']} | {c['planned']} | {human(phys)} |")
    tot = sum(e["size_bytes"] for e in es if "#" not in e["path"])
    spent = sum(e["credits"] or 0 for e in es if e["type"] == "mood-frame")
    L += ["", f"Total: {len(es)} entries, {human(tot)} of referenced files. Meshy credits traced to mood frames: {spent} (spec/16 records 42 spent in all, the rest are outside the repo).", ""]
    for t in sorted(by_type):
        L += [f"## {t}", "", "| path | status | source | credits | score | tracked | size | sha256 |", "|---|---|---|---:|---:|:-:|---:|---|"]
        for e in by_type[t]:
            note = f" <br><sub>{e['notes']}</sub>" if e["notes"] else ""
            link = e["path"] if "#" in e["path"] else f"[{e['path']}](../../{e['path']})"
            L.append(f"| {link}{note} | {e['status']} | {e['source']} | {'' if e['credits'] is None else e['credits']} | "
                     f"{'' if e['review_score'] is None else e['review_score']} | {'yes' if e['git_tracked'] else 'no'} | {human(e['size_bytes'])} | `{e['sha256'][:12]}` |")
        L.append("")
    return "\n".join(L) + "\n"


def dump(manifest):
    return json.dumps(manifest, indent=1, sort_keys=True, ensure_ascii=False) + "\n"


def strip_tracked(text):
    return re.sub(r'"git_tracked": (true|false)', '"git_tracked": X', text)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--strict", action="store_true", help="with --check, also compare git_tracked")
    a = ap.parse_args()
    manifest, index = build()
    text = dump(manifest)
    if a.check:
        mp, ip = LIB / "manifest.json", LIB / "INDEX.md"
        if not mp.exists() or not ip.exists():
            print("library files missing; run without --check"); return 1
        disk = mp.read_text(encoding="utf-8")
        a_, b_ = (disk, text) if a.strict else (strip_tracked(disk), strip_tracked(text))
        bad = []
        if a_ != b_:
            old = {e["id"]: e for e in json.loads(disk)["entries"]}
            new = {e["id"]: e for e in manifest["entries"]}
            bad += [f"added {i}" for i in new if i not in old] + [f"removed {i}" for i in old if i not in new]
            bad += [f"changed {i}" for i in new if i in old and strip_tracked(json.dumps(old[i], sort_keys=True)) != strip_tracked(json.dumps(new[i], sort_keys=True))]
        idx_ok = ip.read_text(encoding="utf-8") == index or (not a.strict)
        if bad or not idx_ok:
            print("library out of date:\n  " + "\n  ".join(bad[:40]) + ("\n  ..." if len(bad) > 40 else ""))
            return 1
        print(f"library OK: {manifest['count']} entries")
        return 0
    LIB.mkdir(parents=True, exist_ok=True)
    (LIB / "manifest.json").write_text(text, encoding="utf-8", newline="\n")
    (LIB / "INDEX.md").write_text(index, encoding="utf-8", newline="\n")
    print(f"wrote {manifest['count']} entries to {LIB.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
