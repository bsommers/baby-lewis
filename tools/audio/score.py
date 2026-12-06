#!/usr/bin/env python3
"""Seeded generative score: writes a MIDI file from a mode and motif, renders to OGG with timidity + ffmpeg.
Deterministic: same cue, seed and tension give the same MIDI bytes. Standard library only.
Usage: score.py --cue soho_night_explore --seed 7 --tension 0.2 --bars 32 --out build/audio"""
import argparse, json, pathlib, random, struct, subprocess, sys

root = pathlib.Path(__file__).resolve().parents[2]
MODES = {"dorian": [0, 2, 3, 5, 7, 9, 10], "aeolian": [0, 2, 3, 5, 7, 8, 10], "phrygian": [0, 1, 3, 5, 7, 8, 10],
         "minor": [0, 2, 3, 5, 7, 8, 10], "major": [0, 2, 4, 5, 7, 9, 11], "lydian": [0, 2, 4, 6, 7, 9, 11]}
ROOTS = {"C": 60, "D": 62, "E": 64, "F": 65, "G": 67, "A": 69, "B": 71}

def vlq(n):
    b = [n & 0x7F]; n >>= 7
    while n: b.append(0x80 | (n & 0x7F)); n >>= 7
    return bytes(reversed(b))

def track(events, ch, program):
    ev = vlq(0) + bytes([0xC0 | ch, program]); t = 0
    for tick, kind, note, vel in sorted(events, key=lambda e: (e[0], e[1] != "off")):
        ev += vlq(tick - t) + bytes([(0x90 if kind == "on" else 0x80) | ch, note, vel]); t = tick
    ev += vlq(0) + b"\xff\x2f\x00"
    return b"MTrk" + struct.pack(">I", len(ev)) + ev

def compose(cue, seed, tension, bars):
    rnd = random.Random(f"{cue['id']}:{seed}")
    root_name, mode_name = cue["mode"].split()[0], cue["mode"].split()[1]
    scale = MODES.get(mode_name, MODES["aeolian"]); base = ROOTS[root_name[0]]
    ppq = 480; bar = ppq * 4; deg = lambda d, o=0: base + scale[d % 7] + 12 * (d // 7 + o)
    motif = [rnd.choice([0, 1, 2, 4, 5]) for _ in range(4)]
    lead, pad, bass = [], [], []
    prog = [0, 5, 3, 4] if tension < 0.5 else [0, 1, 0, 6]
    for b in range(bars):
        t0 = b * bar; chord = prog[b % 4]
        for i in (0, 2, 4):  # sustained pad triad
            n = deg(chord + i, -1); pad += [(t0, "on", n, 50), (t0 + bar - 20, "off", n, 0)]
        bn = deg(chord, -2); bass += [(t0, "on", bn, 60), (t0 + bar - 40, "off", bn, 0)]
        if rnd.random() < 0.75 - tension * 0.3:  # sparse motif phrases
            pos = 0
            for m in motif:
                dur = rnd.choice([ppq, ppq * 2]); n = deg(chord + m, 0)
                if pos + dur > bar: break
                lead += [(t0 + pos, "on", n, 70 + rnd.randint(0, 15)), (t0 + pos + dur - 30, "off", n, 0)]; pos += dur + rnd.choice([0, ppq // 2])
    tracks = [track(pad, 0, 52), track(bass, 1, 42), track(lead, 2, 40)]  # choir, cello, violin (GM)
    head = b"MThd" + struct.pack(">IHHH", 6, 1, len(tracks) + 1, ppq)
    tempo = int(60_000_000 / cue["bpm"])
    t0trk = vlq(0) + b"\xff\x51\x03" + tempo.to_bytes(3, "big") + vlq(0) + b"\xff\x2f\x00"
    return head + b"MTrk" + struct.pack(">I", len(t0trk)) + t0trk + b"".join(tracks)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--cue", required=True); ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--tension", type=float, default=0.2); ap.add_argument("--bars", type=int, default=32); ap.add_argument("--out", default="build/audio")
    a = ap.parse_args()
    cue = next((c for c in json.load(open(root / "game/data/audio/cues.json"))["cues"] if c["id"] == a.cue), None)
    if not cue: sys.exit("unknown cue")
    out = pathlib.Path(a.out); out.mkdir(parents=True, exist_ok=True)
    mid = out / f"{a.cue}_s{a.seed}.mid"; mid.write_bytes(compose(cue, a.seed, a.tension, a.bars))
    wav = mid.with_suffix(".wav"); ogg = mid.with_suffix(".ogg")
    subprocess.run(["timidity", str(mid), "-Ow", "-o", str(wav)], check=True, capture_output=True)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5", str(ogg)], check=True)
    wav.unlink(); print(mid, ogg)
main()
