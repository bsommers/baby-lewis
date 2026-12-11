#!/usr/bin/env python3
"""Write the voice script for the dialogues: one row per spoken line, keyed <dialog>.<node> (the DialogRunner voice key).

  python3 tools/audio/voice_manifest.py [--case case02_chocolate_factory] [--out art/audio/voice]

Outputs <out>/voice-script.json and <out>/voice-script.md, and reports how many lines already have an audio file in
game/assets/audio/voice/<key>.ogg. The stage (game/scripts/dialog/dialog_stage.gd) plays those files when they exist.
"""
import argparse, glob, json, os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CAST = {
    "clara": "Clara Vane, 26. Quick, dry, educated working-class London. Warm under the wit.",
    "wick": "Mr Wick, 60s. Pompous, flustered, over-articulate House servant. Fast when frightened.",
    "garrick": "Tom Garrick, 30s. Cheerful Kentish carter, broad vowels, whistles between phrases.",
    "hannah": "Hannah Penhallow, 30s. Quaker, level and quiet, plain speech (thee, friend), never raised.",
    "crale": "Augustus Crale, 50. Smooth, pleasant, patient. Menace through courtesy; one brittle edge at the end.",
    "hale": "Inspector Hale. Clipped, official, tired.",
    "pharizon": "Dr Pharizon, 48. Dry, tired, decent. Educated, short sentences.",
    "potts": "Lord Potts, 62. Weak, stubborn, kindly. Peer's drawl, breathless.",
    "okafor": "Mrs Okafor. Blunt, funny, London-Caribbean pub landlady.",
}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--case", default="")
    ap.add_argument("--out", default=os.path.join(ROOT, "art", "audio", "voice"))
    a = ap.parse_args()
    rows = []
    for f in sorted(glob.glob(os.path.join(ROOT, "game", "data", "dialog", "*.dialog.json"))):
        d = json.load(open(f))
        if a.case and d.get("case") != a.case:
            continue
        for nid, n in d["nodes"].items():
            if "text" not in n:
                continue
            key = f"{d['id']}.{nid}"
            have = os.path.exists(os.path.join(ROOT, "game", "assets", "audio", "voice", key + ".ogg"))
            rows.append({"key": key, "dialog": d["id"], "speaker": n["speaker"], "text": n["text"],
                         "direction": n.get("anim", ""), "have_audio": have})
    os.makedirs(a.out, exist_ok=True)
    json.dump({"schema": "voice-script/v1", "cast": CAST, "lines": rows}, open(os.path.join(a.out, "voice-script.json"), "w"), indent=2)
    with open(os.path.join(a.out, "voice-script.md"), "w") as m:
        m.write("# Voice script\n\nFiles go to `game/assets/audio/voice/<key>.ogg`.\n\n## Cast\n")
        for k, v in CAST.items():
            m.write(f"- **{k}**: {v}\n")
        cur = ""
        for r in rows:
            if r["dialog"] != cur:
                cur = r["dialog"]
                m.write(f"\n## {cur}\n\n| key | speaker | line | direction | audio |\n|---|---|---|---|---|\n")
            m.write(f"| {r['key']} | {r['speaker']} | {r['text'].replace('|', '/')} | {r['direction']} | {'yes' if r['have_audio'] else 'no'} |\n")
    have = sum(r["have_audio"] for r in rows)
    chars = sum(len(r["text"]) for r in rows)
    print(f"{len(rows)} lines, {chars} characters, {have} with audio")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
