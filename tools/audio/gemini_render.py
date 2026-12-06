"""Renders the sample lines with Gemini text-to-speech, for comparison with Piper.

The API key comes from GEMINI_API_KEY, or else from the macOS keychain item
"loqui-gemini" (add it with: security add-generic-password -a "$USER" -s loqui-gemini -w).

Run from tools/audio:  .venv/bin/python gemini_render.py [--model ID] [--voices Kore,Charon]
"""

import argparse
import html
import os
import subprocess
import time
from pathlib import Path

import numpy as np
import soundfile as sf
from google import genai
from google.genai import types

from latin_ipa import text_ipa

HERE = Path(__file__).parent
OUT = HERE / "out" / "samples"
STYLES = ["classical", "ecclesiastical"]

GUIDE = {
    "classical": (
        "You are a Latin teacher recording pronunciation examples for learners. "
        "Read the Latin below aloud in restored Classical pronunciation, as a Roman of Cicero's time would: "
        "c and g are always hard (Cicerō = KI-ke-roh), v sounds like English w, ae like the 'ai' in aisle, "
        "oe like 'oy', au like 'ow', and every consonant is pronounced, doubled consonants held longer. "
        "Vowels marked with a macron (ā ē ī ō ū) are long: hold them about twice as long as short vowels. "
        "Put the stress where Latin puts it: on the second-to-last syllable if it is long, otherwise on the one before. "
        "Speak clearly and a little slowly, with natural rhythm, and do not anglicize. "
        "Say only the Latin, nothing else."
    ),
    "ecclesiastical": (
        "You are a Latin teacher recording pronunciation examples for learners. "
        "Read the Latin below aloud in Ecclesiastical (Church) pronunciation, the Italianate Latin used in the Roman liturgy: "
        "c before e, i, ae, oe is 'ch' as in church, g before them is soft as in gem, sc before them is 'sh', "
        "ae and oe sound like e, v is English v, ti before a vowel is 'tsee' (nātiō = NAH-tsee-oh), gn is 'ny'. "
        "Put the stress where Latin puts it: on the second-to-last syllable if it is long, otherwise on the one before. "
        "Speak clearly and a little slowly, with natural rhythm. "
        "Say only the Latin, nothing else."
    ),
}


def api_key() -> str:
    key = os.environ.get("GEMINI_API_KEY")
    if key:
        return key
    r = subprocess.run(["security", "find-generic-password", "-s", "loqui-gemini", "-w"], capture_output=True, text=True)
    if r.returncode != 0 or not r.stdout.strip():
        raise SystemExit("No Gemini API key: set GEMINI_API_KEY or add the keychain item 'loqui-gemini'.")
    return r.stdout.strip()


def pick_model(client: genai.Client, wanted: str | None) -> str:
    names = [m.name.removeprefix("models/") for m in client.models.list() if "tts" in m.name]
    if wanted:
        return wanted
    print("TTS models available:", ", ".join(names))
    for pref in ("flash-tts", "pro-tts", "tts"):
        found = sorted(n for n in names if pref in n)
        if found:
            return found[-1]
    raise SystemExit("No TTS model found for this key.")


def speak(client, model: str, voice: str, style: str, latin: str) -> np.ndarray:
    prompt = f"{GUIDE[style]}\n\nLatin: {latin}"
    config = types.GenerateContentConfig(
        response_modalities=["AUDIO"],
        speech_config=types.SpeechConfig(
            voice_config=types.VoiceConfig(prebuilt_voice_config=types.PrebuiltVoiceConfig(voice_name=voice))),
    )
    for attempt in range(5):
        try:
            resp = client.models.generate_content(model=model, contents=prompt, config=config)
            pcm = resp.candidates[0].content.parts[0].inline_data.data
            return np.frombuffer(pcm, dtype="<i2").astype(np.float32) / 32768
        except Exception as e:   # rate limits and transient errors
            wait = 4 * 2 ** attempt
            print(f"  retry in {wait}s: {str(e)[:120]}")
            time.sleep(wait)
    raise RuntimeError(f"Gemini failed for {latin!r}")


def write_index(lines: list[str]) -> None:
    labels = {"apple": "Apple Alice (current)", "piper-paola": "Paola · before", "piper-paced": "Paola · paced"}
    for f in sorted(OUT.glob("00-classical-gemini-*.m4a")):
        v = f.stem.removeprefix("00-classical-")
        labels[v] = "Gemini · " + v.split("-", 1)[1].title()
    voices = [v for v in labels if (OUT / f"00-classical-{v}.m4a").exists()]
    rows = []
    for style in STYLES:
        rows.append(f"<tr><th colspan='{len(voices) + 1}' class='style'>{style.title()}</th></tr>")
        for k, line in enumerate(lines):
            cells = "".join(f"<td><audio controls preload='none' src='{k:02d}-{style}-{v}.m4a'></audio></td>" for v in voices)
            rows.append(f"<tr><td><b>{html.escape(line)}</b><br><code>{html.escape(text_ipa(line, style))}</code></td>{cells}</tr>")
    head = "".join(f"<th>{labels[v]}</th>" for v in voices)
    (OUT / "index.html").write_text(f"""<!DOCTYPE html><meta charset="utf-8"><title>Loqui voice comparison</title>
<style>body{{font:15px -apple-system,sans-serif;margin:24px}}table{{border-collapse:collapse}}td,th{{padding:6px 10px;border-bottom:1px solid #ddd;text-align:left;vertical-align:middle}}
.style{{font-size:20px;padding-top:24px}}code{{color:#a32f2e}}audio{{width:180px}}</style>
<h1>Loqui voice comparison</h1><p>Same Latin, several voices. Piper reads the IPA shown under each line; Gemini reads the Latin with written pronunciation instructions.</p>
<table><tr><th>Latin</th>{head}</tr>{''.join(rows)}</table>""")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--model")
    ap.add_argument("--voices", default="Kore,Charon")
    args = ap.parse_args()
    client = genai.Client(api_key=api_key())
    model = pick_model(client, args.model)
    print("Using", model)
    lines = [l.strip() for l in (HERE / "samples.txt").read_text().splitlines() if l.strip()]
    OUT.mkdir(parents=True, exist_ok=True)
    for voice in args.voices.split(","):
        for style in STYLES:
            for k, line in enumerate(lines):
                m4a = OUT / f"{k:02d}-{style}-gemini-{voice.lower()}.m4a"
                if m4a.exists():
                    continue
                audio = speak(client, model, voice, style, line)
                audio = np.concatenate([np.zeros(3600), audio, np.zeros(6000)])
                wav = m4a.with_suffix(".wav")
                sf.write(wav, audio, 24000)
                subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(wav), "-c:a", "aac", "-b:a", "64k", str(m4a)], check=True)
                wav.unlink()
                print(" ", m4a.name)
    write_index(lines)
    print(OUT / "index.html")


if __name__ == "__main__":
    main()
