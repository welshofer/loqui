"""Renders the sample lines with Gemini text-to-speech, for comparison with Piper.

The API key comes from GEMINI_API_KEY, or else from the macOS keychain item
"loqui-gemini" (add it with: security add-generic-password -a "$USER" -s loqui-gemini -w).

Run from tools/audio:  .venv/bin/python gemini_render.py [--model ID]
"""

import argparse
import base64
import io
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

# Gemini 3.8 TTS reads `text` verbatim, so delivery goes in speech_metadata.style.
STYLE = {
    "latin-classical": "Classical Latin with restored Roman pronunciation, read clearly and a little slowly, like a language teacher",
    "latin-ecclesiastical": "Ecclesiastical Latin with Italian church pronunciation, read clearly and a little slowly, like a language teacher",
    "respell": "read clearly and a little slowly, like a language teacher",
}

# Variants: (file suffix, voice, input). "latin" sends the macronized Latin;
# "respell" sends the app's Italian respelling, which an Italian voice reads as Latin.
VARIANTS = [
    ("gemini-latin-f", "it-it-advisor-5", "latin"),
    ("gemini-respell-f", "it-it-advisor-5", "respell"),
    ("gemini-respell-m", "it-it-storyteller-1", "respell"),
]


def api_key() -> str:
    key = os.environ.get("GEMINI_API_KEY")
    if key:
        return key
    r = subprocess.run(["security", "find-generic-password", "-s", "loqui-gemini", "-w"], capture_output=True, text=True)
    if r.returncode != 0 or not r.stdout.strip():
        raise SystemExit("No Gemini API key: set GEMINI_API_KEY or add the keychain item 'loqui-gemini'.")
    return r.stdout.strip()


def speak(client, model: str, voice: str, text: str, style: str) -> np.ndarray:
    for attempt in range(6):
        try:
            it = client.interactions.create(
                model=model,
                input=[{"type": "user_input", "content": [{
                    "type": "text", "text": text,
                    "annotations": [{"type": "speech_metadata", "style": style}],
                }]}],
                response_format={"type": "audio"},
                generation_config={"speech_config": [{"voice": voice}]},
                store=False,
            )
            audio, sr = sf.read(io.BytesIO(base64.b64decode(it.output_audio.data)), dtype="float32")
            assert sr == 24000, sr
            return audio
        except Exception as e:   # rate limits and transient errors
            wait = 4 * 2 ** attempt
            print(f"  retry in {wait}s: {str(e)[:160]}", flush=True)
            time.sleep(wait)
    raise RuntimeError(f"Gemini failed for {text!r}")


def write_index(lines: list[str]) -> None:
    labels = {"apple": "Apple Alice (current)", "piper-paola": "Paola · before", "piper-paced": "Paola · paced"}
    labels.update({"gemini-latin-f": "Gemini · Latin text", "gemini-respell-f": "Gemini · respelled (F)",
                   "gemini-respell-m": "Gemini · respelled (M)"})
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
    ap.add_argument("--model", default="gemini-3.8-flash-tts")
    args = ap.parse_args()
    client = genai.Client(api_key=api_key(), http_options={"api_version": "v1beta"})
    lines = [l.strip() for l in (HERE / "samples.txt").read_text().splitlines() if l.strip()]
    OUT.mkdir(parents=True, exist_ok=True)
    for style in STYLES:
        respelled = subprocess.run([str(HERE / ".venv/respell"), style], input="\n".join(lines) + "\n",
                                   capture_output=True, text=True, check=True).stdout.splitlines()
        for suffix, voice, kind in VARIANTS:
            for k, line in enumerate(lines):
                m4a = OUT / f"{k:02d}-{style}-{suffix}.m4a"
                if m4a.exists():
                    continue
                if kind == "latin":
                    audio = speak(client, args.model, voice, line, STYLE[f"latin-{style}"])
                else:
                    audio = speak(client, args.model, voice, respelled[k], STYLE["respell"])
                audio = np.concatenate([np.zeros(3600, dtype=np.float32), audio, np.zeros(6000, dtype=np.float32)])
                wav = m4a.with_suffix(".wav")
                sf.write(wav, audio, 24000)
                subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(wav), "-c:a", "aac", "-b:a", "64k", str(m4a)], check=True)
                wav.unlink()
                print(" ", m4a.name, flush=True)
    write_index(lines)
    print(OUT / "index.html")


if __name__ == "__main__":
    main()
