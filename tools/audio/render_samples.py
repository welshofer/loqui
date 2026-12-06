"""Renders the sample lines with several voices so they can be compared by ear.

Writes out/samples/<n>-<style>-<voice>.m4a and out/samples/index.html.
Run from tools/audio:  .venv/bin/python render_samples.py
"""

import html
import subprocess
import warnings
from pathlib import Path

import numpy as np
import soundfile as sf

from latin_ipa import for_kokoro, text_ipa

warnings.filterwarnings("ignore")
HERE = Path(__file__).parent
OUT = HERE / "out" / "samples"
OUT.mkdir(parents=True, exist_ok=True)
lines = [l.strip() for l in (HERE / "samples.txt").read_text().splitlines() if l.strip()]
STYLES = ["classical", "ecclesiastical"]


def to_m4a(wav: Path) -> None:
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(wav), "-c:a", "aac", "-b:a", "64k",
                    str(wav.with_suffix(".m4a"))], check=True)
    wav.unlink()


def pad(audio: np.ndarray, sr: int) -> np.ndarray:
    return np.concatenate([np.zeros(int(sr * 0.15)), audio, np.zeros(int(sr * 0.25))])


# Apple: the app's current approach (Italian respelling, macOS Alice voice).
for style in STYLES:
    respelled = subprocess.run([str(HERE / ".venv/respell"), style], input="\n".join(lines) + "\n",
                               capture_output=True, text=True, check=True).stdout.splitlines()
    for k, text in enumerate(respelled):
        aiff = OUT / f"{k:02d}-{style}-apple.aiff"
        subprocess.run(["say", "-v", "Alice", "-r", "165", "-o", str(aiff), text], check=True)
        to_m4a(aiff)

# Piper (it_IT paola, medium), fed IPA directly.
from piper import PiperVoice
from piper.config import SynthesisConfig

paola = PiperVoice.load(str(HERE / "models/it_IT-paola-medium.onnx"))
cfg = SynthesisConfig(length_scale=1.1, noise_scale=0.5, noise_w_scale=0.6)
for style in STYLES:
    for k, line in enumerate(lines):
        ipa = text_ipa(line, style)
        ids = paola.phonemes_to_ids(list(ipa))
        audio = paola.phoneme_ids_to_audio(ids, cfg)
        wav = OUT / f"{k:02d}-{style}-piper-paola.wav"
        sf.write(wav, pad(audio, 22050), 22050)
        to_m4a(wav)

# Piper with controlled pacing (piper_render.py).
from piper_render import Renderer

paced = Renderer(str(HERE / "models/it_IT-paola-medium.onnx"))
for style in STYLES:
    for k, line in enumerate(lines):
        wav = OUT / f"{k:02d}-{style}-piper-paced.wav"
        sf.write(wav, paced.text(line, style), 22050)
        to_m4a(wav)

# Kokoro-82M Italian voices, fed IPA directly (set KOKORO=1 to include).
import os
from kokoro import KPipeline

pipe = KPipeline(lang_code="i", repo_id="hexgrad/Kokoro-82M") if os.environ.get("KOKORO") else None
for voice in (["if_sara", "im_nicola"] if pipe else []):
    for style in STYLES:
        for k, line in enumerate(lines):
            ps = for_kokoro(text_ipa(line, style))
            audio = np.concatenate([r.audio.numpy() for r in pipe.generate_from_tokens(ps, voice=voice, speed=0.9)])
            wav = OUT / f"{k:02d}-{style}-kokoro-{voice.split('_')[1]}.wav"
            sf.write(wav, pad(audio, 24000), 24000)
            to_m4a(wav)

voices = [("apple", "Apple Alice (current)"), ("piper-paola", "Paola · before"),
          ("piper-paced", "Paola · paced")]
rows = []
for style in STYLES:
    rows.append(f"<tr><th colspan='{len(voices) + 1}' class='style'>{style.title()}</th></tr>")
    for k, line in enumerate(lines):
        cells = "".join(f"<td><audio controls preload='none' src='{k:02d}-{style}-{v}.m4a'></audio></td>" for v, _ in voices)
        rows.append(f"<tr><td><b>{html.escape(line)}</b><br><code>{html.escape(text_ipa(line, style))}</code></td>{cells}</tr>")
head = "".join(f"<th>{name}</th>" for _, name in voices)
(OUT / "index.html").write_text(f"""<!DOCTYPE html><meta charset="utf-8"><title>Loqui voice comparison</title>
<style>body{{font:15px -apple-system,sans-serif;margin:24px}}table{{border-collapse:collapse}}td,th{{padding:6px 10px;border-bottom:1px solid #ddd;text-align:left;vertical-align:middle}}
.style{{font-size:20px;padding-top:24px}}code{{color:#a32f2e}}audio{{width:190px}}</style>
<h1>Loqui voice comparison</h1><p>Same Latin: the current Apple voice, Piper Paola as first rendered, and Paola with controlled pacing. Piper reads the IPA shown under each line.</p>
<table><tr><th>Latin</th>{head}</tr>{''.join(rows)}</table>""")
print(OUT / "index.html")
