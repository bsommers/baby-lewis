#!/usr/bin/env python3
"""Generate one image through the Antigravity CLI (`agy`) image generator (Nano Banana family) and copy it into the repo.

Usage: agy_image.py --prompt "..." --out art/concepts/foo.jpg [--tries 4]
Findings (2026-12-06): headless `agy -p` returns before the image subagent finishes; the file lands in
~/.gemini/antigravity-cli/brain/<conversation_id>/ as .jpg. This wrapper starts the run, then re-attaches to the
conversation until the file appears. Model seen: gemini-3.1-flash-image (Nano Banana 2); a first attempt hit HTTP 503 capacity.
Uses the owner's Google plan quota, one image per call. Records a provenance sidecar (<out>.json)."""
import argparse, datetime, glob, json, os, pathlib, shutil, subprocess, sys, time

BRAIN = pathlib.Path.home() / ".gemini/antigravity-cli/brain"

def run(cmd, timeout):
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    return r.stdout + r.stderr

def newest(conv):
    files = [f for ext in ("jpg", "jpeg", "png", "webp") for f in glob.glob(str(BRAIN / conv / f"*.{ext}"))]
    return max(files, key=os.path.getmtime) if files else None

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--prompt", required=True); ap.add_argument("--out", required=True)
    ap.add_argument("--tries", type=int, default=4); ap.add_argument("--aspect", default="16:9")
    a = ap.parse_args()
    ask = (f"Use your image generator to create exactly one image, aspect ratio {a.aspect}: {a.prompt}\n"
           "Wait for the image to finish, then reply with the saved file path or the full error text.")
    first = run(["agy", "-p", ask, "--output-format", "json"], 600)
    try: conv = json.loads(first[first.index("{"):])["conversation_id"]
    except Exception: sys.exit("could not start an agy conversation:\n" + first[-800:])
    img = newest(conv); n = 0
    while not img and n < a.tries:
        n += 1; time.sleep(5)
        run(["agy", "--conversation", conv, "-p", "Wait for the image-generator subagent to finish, then report the saved file path or the error text."], 600)
        img = newest(conv)
    if not img: sys.exit(f"no image after {a.tries} follow-ups; conversation {conv} (check for 503 capacity and retry later)")
    out = pathlib.Path(a.out); out.parent.mkdir(parents=True, exist_ok=True)
    if out.suffix.lower() != pathlib.Path(img).suffix.lower(): out = out.with_suffix(pathlib.Path(img).suffix)
    shutil.copy(img, out)
    out.with_suffix(out.suffix + ".json").write_text(json.dumps({"tool": "agy", "model_hint": "gemini-3.1-flash-image (Nano Banana 2), unconfirmed per call",
        "prompt": a.prompt, "aspect": a.aspect, "conversation": conv, "date": datetime.date.today().isoformat(), "ai_generated": True}, indent=2) + "\n")
    print(out)
main()
