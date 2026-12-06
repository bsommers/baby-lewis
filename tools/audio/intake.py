#!/usr/bin/env python3
"""Normalise a downloaded take, convert to OGG, check loop seam, write provenance.

Usage: intake.py --cue soho_night_explore --in take1.wav [--in take2.wav] --source flow|lyria|score|cc0
       [--model "Lyria 3.5"] [--prompt-file p.txt] [--terms-file terms.txt] [--take-id 1] [--out assets/audio]
Needs ffmpeg and ffprobe. Standard library only."""
import argparse, array, datetime, hashlib, json, pathlib, subprocess, sys

root = pathlib.Path(__file__).resolve().parents[2]

def sh(cmd):
    r = subprocess.run(cmd, capture_output=True)
    if r.returncode: sys.exit(f"command failed: {' '.join(cmd)}\n{r.stderr.decode()[-600:]}")
    return r.stdout

def rms_db(path, start, dur):
    raw = sh(["ffmpeg", "-v", "error", "-ss", str(start), "-t", str(dur), "-i", str(path), "-ac", "1", "-ar", "22050", "-f", "s16le", "-"])
    a = array.array("h"); a.frombytes(raw[: len(raw) // 2 * 2])
    if not a: return -120.0
    import math
    return 20 * math.log10(max(1e-9, (sum(x * x for x in a) / len(a)) ** 0.5 / 32768))

def sha(p): return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cue", required=True); ap.add_argument("--in", dest="inp", action="append", required=True)
    ap.add_argument("--source", required=True, choices=["flow", "lyria", "score", "cc0", "other"])
    ap.add_argument("--model", default=""); ap.add_argument("--prompt-file"); ap.add_argument("--terms-file")
    ap.add_argument("--out", default=str(root / "assets/audio")); ap.add_argument("--seam-db", type=float, default=6.0)
    a = ap.parse_args()
    cues = {c["id"]: c for c in json.load(open(root / "game/data/audio/cues.json"))["cues"]}
    if a.cue not in cues: sys.exit(f"unknown cue {a.cue}; known: {', '.join(cues)}")
    cue = cues[a.cue]; lufs = json.load(open(root / "game/data/audio/cues.json"))["loudness_lufs"]
    outdir = pathlib.Path(a.out) / a.cue; outdir.mkdir(parents=True, exist_ok=True)
    prompt = pathlib.Path(a.prompt_file).read_text() if a.prompt_file else ""
    terms = pathlib.Path(a.terms_file).read_text() if a.terms_file else ""
    prov_path = pathlib.Path(a.out) / "provenance.json"
    prov = json.load(open(prov_path)) if prov_path.exists() else {"schema": "audio-provenance/v1", "items": []}
    for i, src in enumerate(a.inp, 1):
        src = pathlib.Path(src); dst = outdir / f"{src.stem}.ogg"
        sh(["ffmpeg", "-y", "-v", "error", "-i", str(src), "-af",
            f"silenceremove=start_periods=1:start_threshold=-55dB,loudnorm=I={lufs}:TP=-1.5:LRA=11",
            "-ar", "48000", "-c:a", "libvorbis", "-q:a", "6", str(dst)])
        dur = float(sh(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(dst)]).decode().strip())
        seam = None
        if cue["loop"] and dur > 2:
            head, tail = rms_db(dst, 0, 0.25), rms_db(dst, max(0, dur - 0.25), 0.25)
            seam = round(abs(head - tail), 1)
        rec = {"cue": a.cue, "file": str(dst.relative_to(pathlib.Path(a.out).parent) if pathlib.Path(a.out).parent in dst.parents else dst),
               "source": a.source, "model": a.model, "ai_generated": a.source in ("flow", "lyria"),
               "input_sha256": sha(src), "output_sha256": sha(dst), "duration_s": round(dur, 2), "target_lufs": lufs,
               "loop_seam_db": seam, "loop_seam_ok": (seam is None) or seam <= a.seam_db,
               "prompt": prompt, "terms_snapshot": terms[:4000], "date": datetime.date.today().isoformat()}
        prov["items"] = [x for x in prov["items"] if x["file"] != rec["file"]] + [rec]
        flag = "" if rec["loop_seam_ok"] else "  WARNING: loop seam differs by %.1f dB, trim or pick another take" % seam
        print(f"{src.name} -> {dst} ({rec['duration_s']} s, seam {seam}){flag}")
    prov_path.write_text(json.dumps(prov, indent=2) + "\n")
main()
