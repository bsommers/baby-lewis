#!/usr/bin/env python3
"""OPTIONAL and UNTESTED scaffold: generate a take with Google Lyria through the Gemini API.

Disabled unless you pass --go. Default is a dry run that prints the request without sending it or reading the key.
The key lives in ~/.gemini-api-key.env (mode 600, one line GEMINI_API_KEY=...), parsed not sourced, never put in the repo.
Model ids and the response shape for Lyria are still in preview; confirm with Google's current docs before the first real call,
then fix MODEL and parse_audio() below. Each call costs money (reported about $0.04 to $0.08).
"""
import argparse, base64, json, os, pathlib, stat, sys, urllib.request

root = pathlib.Path(__file__).resolve().parents[2]
KEYFILE = pathlib.Path.home() / ".gemini-api-key.env"
MODEL = "lyria-3-pro-preview"  # UNVERIFIED placeholder

def read_key():
    st = KEYFILE.stat()
    if st.st_mode & 0o077: sys.exit(f"{KEYFILE} must be mode 600")
    for line in KEYFILE.read_text().splitlines():
        if line.startswith("GEMINI_API_KEY="): return line.split("=", 1)[1].strip()
    sys.exit("GEMINI_API_KEY not found")

def parse_audio(resp):
    for cand in resp.get("candidates", []):
        for part in cand.get("content", {}).get("parts", []):
            inline = part.get("inlineData")
            if inline and inline.get("mimeType", "").startswith("audio"): return base64.b64decode(inline["data"]), inline["mimeType"]
    sys.exit("no audio in response; inspect the raw JSON with --raw")

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--cue", required=True); ap.add_argument("--take", type=int, default=1)
    ap.add_argument("--model", default=MODEL); ap.add_argument("--go", action="store_true"); ap.add_argument("--raw", action="store_true")
    a = ap.parse_args()
    data = json.load(open(root / "game/data/audio/cues.json")); c = next((x for x in data["cues"] if x["id"] == a.cue), None)
    if not c: sys.exit("unknown cue")
    prompt = (f"Instrumental only, no vocals. {c['brief']} Mood: {c['mood']}. Tempo about {c['bpm']} BPM, {c['mode']}. "
              f"Instruments: {c['instruments']}. About {c['duration_s']} seconds. Style: {data['style']}.")
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{a.model}:generateContent"
    body = {"contents": [{"parts": [{"text": prompt}]}]}
    if not a.go:
        print("DRY RUN (no key read, nothing sent)\nPOST", url, "\n", json.dumps(body, indent=2)); return
    req = urllib.request.Request(url, json.dumps(body).encode(), {"Content-Type": "application/json", "x-goog-api-key": read_key()})
    resp = json.load(urllib.request.urlopen(req, timeout=300))
    if a.raw: print(json.dumps(resp)[:4000])
    audio, mime = parse_audio(resp)
    ext = "wav" if "wav" in mime else "mp3"
    d = root / "assets/_incoming/audio" / a.cue; d.mkdir(parents=True, exist_ok=True)
    (d / f"lyria_take{a.take}.{ext}").write_bytes(audio); print("saved", d / f"lyria_take{a.take}.{ext}")
main()
