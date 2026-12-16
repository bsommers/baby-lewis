#!/usr/bin/env python3
"""Local dialogue voices with Kokoro-82M (Apache-2.0, no cloud calls). Needs a venv with kokoro, faster-whisper,
speechbrain and ffmpeg on PATH.

  tts_generate.py audition                     first line of each character -> out/voices/audition/
  tts_generate.py lines [--only k,k] [--force] every line -> game/assets/audio/voice/<key>.ogg + provenance.json

game/data/audio/voices.json gives each character a blend of British stock voices, a speed, a pitch shift and accent
rules that rewrite the British phonemes (Cockney, country, Caribbean). Each take is checked (length, level, whisper
word error rate, accent classifier); a take whisper cannot follow is redone without accent rules.
--whisper is a local faster-whisper model directory, --work a scratch directory outside the repo.
"""
import argparse, datetime, glob, hashlib, json, pathlib, re, subprocess, sys

import numpy as np
import soundfile as sf
import torch

ROOT = pathlib.Path(__file__).resolve().parents[2]
CAST = ROOT / "game/data/audio/voices.json"
VOICE = ROOT / "game/assets/audio/voice"
PROV = ROOT / "game/assets/audio/provenance.json"
AUDITION = ROOT / "out/voices/audition"
TTS_MODEL = "hexgrad/Kokoro-82M"
ACCENT_MODEL = "Jzuluaga/accent-id-commonaccent_ecapa"
LICENCE = "Apache-2.0"
LUFS = -18
MAX_WER = 0.3
VOWEL = "aeiou\u00e6\u0251\u0252\u0254\u0259\u025b\u025c\u026a\u028a\u028cAIOQWY\u1d4a\u02d0"
END = r"(?=[\s,.;:!?\u2026\u2014\u201d\"]|$)"
# misaki British phonemes: A = "ay", I = "eye", Q = "oh", W = "ow".
RULES = {
    "h_drop": [("h", "")],
    "g_drop": [("\u026a\u014b" + END, "\u026an")],
    "th_front": [("\u03b8", "f"), (r"(?<=[^\s\u02c8\u02cc])\u00f0", "v")],
    "th_stop": [("\u03b8", "t"), ("\u00f0", "d")],
    "glottal_t": [("(?<=[" + VOWEL + "n])t(?=[\u0259\u1d4a\u026ai]|" + END[3:], "\u0294")],
    "london_vowels": [("A", "\u00e6\u026a"), ("Q", "\u028c\u028a")],
    "country_vowels": [("I", "\u0251\u026a"), ("A", "\u00e6\u026a")],
    "caribbean_vowels": [("A", "e\u02d0"), ("Q", "o\u02d0")],
}


def accented(phonemes, rules):
    for name in rules:
        for pat, rep in RULES[name]:
            phonemes = re.sub(pat, rep, phonemes)
    return phonemes


def sha(p):
    return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()


def lines():
    out = []
    for f in sorted(glob.glob(str(ROOT / "game/data/dialog/*.dialog.json"))):
        d = json.load(open(f))
        out += [(f"{d['id']}.{n}", v["speaker"], v["text"]) for n, v in d["nodes"].items() if "text" in v]
    return out


# Spellings whisper may legitimately return differently from the script.
ALIASES = {"mr": "mister", "dr": "doctor", "mrs": "missus", "thee": "the", "thy": "the", "41": "fortyone", "six": "6"}


def words(s):
    s = s.lower().replace("-", "").replace("'", "").replace("’", "")
    return [ALIASES.get(w, w) for w in re.findall(r"[a-z0-9]+", s)]


def wer(ref, hyp):
    a, b = words(ref), words(hyp)
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        prev, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            prev, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, prev + (x != y))
    return row[-1] / max(1, len(a))


class Checker:
    def __init__(self, whisper_dir, work):
        from faster_whisper import WhisperModel
        from speechbrain.inference.classifiers import EncoderClassifier
        self.asr = WhisperModel(whisper_dir, device="cpu", compute_type="int8", cpu_threads=16)
        self.accent = EncoderClassifier.from_hparams(source=ACCENT_MODEL, savedir=str(work / "accent"))

    def check(self, path, text, accept):
        audio, sr = sf.read(path, dtype="float32")
        dur = len(audio) / sr
        rms = 20 * np.log10(max(1e-9, float(np.sqrt(np.mean(audio ** 2)))))
        import torchaudio
        wav = torchaudio.functional.resample(torch.from_numpy(audio), sr, 16000)
        segs, _ = self.asr.transcribe(wav.numpy(), language="en", beam_size=5)
        heard = " ".join(s.text.strip() for s in segs)
        wav = wav.unsqueeze(0)
        prob = self.accent.classify_batch(wav)[0].squeeze().exp()
        prob = prob / prob.sum()
        labels = self.accent.hparams.label_encoder.ind2lab
        by = {labels[i]: float(prob[i]) for i in range(len(prob))}
        return {"duration_s": round(dur, 2), "rms_db": round(float(rms), 1), "wer": round(wer(text, heard), 3),
                "heard": heard, "accent_top": max(by, key=by.get), "accent_score": round(sum(by.get(k, 0) for k in accept), 3)}


def ok_audio(r, text):
    n = len(words(text))
    return r["rms_db"] > -40 and 0.12 * n <= r["duration_s"] <= 1.0 * n + 3 and r["wer"] <= MAX_WER


def encode(wav_path, dst, pitch):
    trim = "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05"
    k = 2 ** (pitch / 12)
    shift = f"asetrate={round(24000 * k)},aresample=24000,atempo={1 / k:.4f}," if pitch else ""
    r = subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(wav_path), "-af",
                        f"{shift}{trim},areverse,{trim},areverse,loudnorm=I={LUFS}:TP=-1.5:LRA=11",
                        "-ar", "24000", "-ac", "1", "-c:a", "libvorbis", "-q:a", "4",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", str(dst)], capture_output=True)
    if r.returncode:
        sys.exit(r.stderr.decode()[-600:])


def speak(cast, checker, work, todo, outdir, record):
    from kokoro import KPipeline
    pipe = KPipeline(lang_code="b", repo_id=TTS_MODEL, device="cpu")
    outdir.mkdir(parents=True, exist_ok=True)
    report = {}
    for key, sp, text in todo:
        c = cast[sp]
        voice = sum(w * pipe.load_voice(v) for v, w in c["blend"].items())
        plain = pipe.g2p(text)[0]
        for rules in [c["accent_rules"], []]:
            ps = accented(plain, rules)
            torch.manual_seed(0)
            audio = np.concatenate([x.audio.numpy() for x in pipe.generate_from_tokens(ps, voice=voice, speed=c["speed"])])
            raw, dst = work / f"{key}.wav", outdir / f"{key}.ogg"
            sf.write(raw, audio, 24000)
            encode(raw, dst, c["pitch_semitones"])
            r = checker.check(dst, text, c["accept"])
            if ok_audio(r, text) or not rules:
                break
        report[key] = dict(r, speaker=sp, passed=ok_audio(r, text), accent_rules=rules, phonemes=ps)
        print(key, sp, "ok" if ok_audio(r, text) else "CHECK", r["wer"], r["accent_top"], "rules=" + ",".join(rules), flush=True)
        if record:
            record(key, sp, text, dst, r, rules, ps)
    path = work / f"report-{outdir.name}.json"
    old = json.load(open(path)) if path.exists() else {}
    path.write_text(json.dumps({**old, **report}, indent=2, ensure_ascii=False) + "\n")


def recorder(cast):
    prov = json.load(open(PROV)) if PROV.exists() else {"schema": "audio-provenance/v1", "items": []}

    def record(key, sp, text, dst, r, rules, phonemes):
        c = cast[sp]
        rec = {"cue": key, "file": str(dst.relative_to(ROOT / "game")), "source": "other", "model": TTS_MODEL,
               "licence": LICENCE, "ai_generated": True, "speaker": sp, "voice_description": c["description"],
               "voice_blend": c["blend"], "speed": c["speed"], "pitch_semitones": c["pitch_semitones"],
               "accent_rules": rules, "phonemes": phonemes, "output_sha256": sha(dst), "duration_s": r["duration_s"],
               "target_lufs": LUFS, "prompt": text, "wer": r["wer"], "date": datetime.date.today().isoformat()}
        prov["items"] = sorted([x for x in prov["items"] if x["file"] != rec["file"]] + [rec], key=lambda x: x["file"])
        PROV.write_text(json.dumps(prov, indent=1, ensure_ascii=False) + "\n")
    return record


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["audition", "lines"])
    ap.add_argument("--only", default="")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--whisper", required=True)
    ap.add_argument("--work", required=True)
    a = ap.parse_args()
    cast = json.load(open(CAST))["speakers"]
    work = pathlib.Path(a.work)
    work.mkdir(parents=True, exist_ok=True)
    checker = Checker(a.whisper, work)
    if a.mode == "audition":
        first = {}
        for row in lines():
            first.setdefault(row[1], row)
        speak(cast, checker, work, list(first.values()), AUDITION, None)
    else:
        only = set(filter(None, a.only.split(",")))
        todo = [r for r in lines() if (not only or r[0] in only) and (only or a.force or not (VOICE / f"{r[0]}.ogg").exists())]
        speak(cast, checker, work, todo, VOICE, recorder(cast))


if __name__ == "__main__":
    main()
