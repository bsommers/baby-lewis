#!/usr/bin/env python3
"""Documentation gate: relative links and images resolve, #anchors exist, Mermaid blocks are well-formed,
every SVG parses, every PNG has valid magic bytes. Standard library only.
Usage: python3 tools/docs/check_links.py [files...]   (default: README.md, ARCHITECTURE.md, docs/*.md, assets/library/INDEX.md, skills)
Exit 1 on any problem."""
import pathlib, re, sys, xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[2]
DEFAULT = ["README.md", "ARCHITECTURE.md", "docs/*.md", "assets/library/INDEX.md", ".claude/skills/*/SKILL.md"]
MERMAID = {"flowchart", "graph", "sequenceDiagram", "stateDiagram-v2", "stateDiagram", "classDiagram", "erDiagram", "gantt", "pie", "journey", "mindmap", "timeline"}
LINK = re.compile(r"!?\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
SRC = re.compile(r'<img[^>]*\ssrc="([^"]+)"')
PAIRS = {"[": "]", "(": ")", "{": "}"}


def slug(h):
    h = re.sub(r"`([^`]*)`", r"\1", h.strip().lower())
    h = re.sub(r"[^\w\- ]", "", h, flags=re.UNICODE)
    return h.replace(" ", "-")


def split_blocks(text):
    """Return (prose_with_code_removed, [mermaid blocks], fence_balanced)."""
    prose, mer, inblk, kind, buf = [], [], False, "", []
    for line in text.splitlines():
        if line.lstrip().startswith("```"):
            if inblk:
                if kind == "mermaid":
                    mer.append("\n".join(buf))
                inblk, buf = False, []
            else:
                inblk, kind, buf = True, line.strip()[3:].strip().split()[0] if line.strip()[3:].strip() else "", []
            continue
        if inblk:
            buf.append(line)
        else:
            prose.append(line)
    return "\n".join(prose), mer, not inblk


def anchors(path, cache={}):
    if path not in cache:
        text = path.read_text(encoding="utf-8")
        prose, _, _ = split_blocks(text)
        seen, out = {}, set()
        for line in prose.splitlines():
            m = re.match(r"#{1,6}\s+(.*)", line)
            if m:
                s = slug(m.group(1))
                n = seen.get(s, 0)
                seen[s] = n + 1
                out.add(s if n == 0 else f"{s}-{n}")
        cache[path] = out
    return cache[path]


def check_mermaid(b):
    lines = [l for l in b.splitlines() if l.strip() and not l.strip().startswith("%%")]
    if not lines:
        return "empty mermaid block"
    first = lines[0].split()[0]
    if first not in MERMAID:
        return f"unknown diagram type '{first}'"
    stack = []
    for ch in b:
        if ch in PAIRS:
            stack.append(ch)
        elif ch in PAIRS.values():
            if not stack or PAIRS[stack.pop()] != ch:
                return "unbalanced brackets"
    if stack:
        return "unbalanced brackets"
    if b.count('"') % 2:
        return "odd number of quotes"
    return None


def check_file(f, errs):
    text = f.read_text(encoding="utf-8")
    prose, mer, balanced = split_blocks(text)
    rel = f.relative_to(ROOT)
    if not balanced:
        errs.append(f"{rel}: unclosed code fence")
    for i, b in enumerate(mer, 1):
        e = check_mermaid(b)
        if e:
            errs.append(f"{rel}: mermaid block {i}: {e}")
    prose = re.sub(r"`[^`\n]*`", "", prose)
    for m in list(LINK.finditer(prose)) + list(SRC.finditer(prose)):
        tgt = m.group(1)
        if re.match(r"^[a-z][a-z0-9+.-]*:", tgt) or tgt.startswith("//"):
            continue
        path, _, frag = tgt.partition("#")
        dest = f if not path else (f.parent / path).resolve()
        if not dest.exists():
            errs.append(f"{rel}: broken link {tgt}")
            continue
        if frag and dest.suffix == ".md" and slug(frag) not in anchors(dest):
            errs.append(f"{rel}: missing anchor {tgt}")
        if dest.is_file() and dest.suffix == ".png" and dest.read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
            errs.append(f"{rel}: not a PNG {tgt}")


def check_assets(errs):
    n = 0
    for p in list((ROOT / "assets/brand").rglob("*")) + list((ROOT / "docs/img").rglob("*")):
        if p.suffix == ".svg":
            try:
                ET.parse(p)
                s = p.read_text(encoding="utf-8")
                if "http://" in s.replace("http://www.w3.org/2000/svg", "") or "<image" in s:
                    errs.append(f"{p.relative_to(ROOT)}: external reference in SVG")
            except ET.ParseError as e:
                errs.append(f"{p.relative_to(ROOT)}: bad SVG ({e})")
            n += 1
        elif p.suffix == ".png":
            if p.stat().st_size == 0 or p.read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
                errs.append(f"{p.relative_to(ROOT)}: bad PNG")
            n += 1
    return n


def main():
    files = [pathlib.Path(a).resolve() for a in sys.argv[1:]] or [p.resolve() for pat in DEFAULT for p in sorted(ROOT.glob(pat))]
    errs = []
    for f in files:
        check_file(f, errs)
    n = check_assets(errs)
    print(f"checked {len(files)} markdown files, {n} brand/diagram images")
    for e in errs:
        print("ERROR", e)
    print("link check: " + ("FAILED" if errs else "OK"))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
