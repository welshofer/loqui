"""Piper rendering with controlled pacing.

Piper picks the duration of each phoneme with a stochastic predictor, and
unfamiliar sequences (Latin long vowels, many stressed monosyllables) can make
it rush. So each clause is rendered, measured, and re-rendered with a corrected
length scale until it matches a target pace; pauses between clauses are added
here rather than left to the model.
"""

import re

import numpy as np
from piper import PiperVoice
from piper.config import SynthesisConfig

from latin_ipa import syllable_profile, text_ipa

SR = 22050
PAUSE = {",": 0.22, ";": 0.3, ":": 0.3, ".": 0.4, "?": 0.4, "!": 0.4, "": 0.0}
CLAUSE = re.compile(r"[^,;:.?!—–]+[,;:.?!—–]*")


class Renderer:
    def __init__(self, model_path: str, sec_per_syllable: float = 0.2, long_bonus: float = 0.05):
        self.voice = PiperVoice.load(model_path)
        self.sps = sec_per_syllable
        self.long_bonus = long_bonus

    def _synth(self, ipa: str, length: float) -> np.ndarray:
        cfg = SynthesisConfig(length_scale=length, noise_scale=0.5, noise_w_scale=0.3)
        return self.voice.phoneme_ids_to_audio(self.voice.phonemes_to_ids(list(ipa)), cfg)

    @staticmethod
    def _trim(audio: np.ndarray, threshold: float = 0.01) -> np.ndarray:
        loud = np.nonzero(np.abs(audio) > threshold * max(1e-6, float(np.abs(audio).max())))[0]
        if len(loud) == 0:
            return audio
        a, b = max(0, loud[0] - int(0.02 * SR)), min(len(audio), loud[-1] + int(0.05 * SR))
        return audio[a:b]

    def clause(self, latin: str, style: str) -> np.ndarray:
        ipa = text_ipa(latin, style)
        syl, long = syllable_profile(latin, style)
        if syl == 0:
            return np.zeros(0)
        bonus = self.long_bonus if style == "classical" else 0
        # Single words are spoken a little more slowly than running speech.
        target = syl * self.sps * (1.25 if " " not in latin.strip(" ,.;:?!") else 1.0) + long * bonus + 0.08
        length, best = 1.0, None
        for _ in range(4):
            audio = self._trim(self._synth(ipa, length))
            dur = len(audio) / SR
            if best is None or abs(dur - target) < abs(len(best) / SR - target):
                best = audio
            if abs(dur - target) / target < 0.08:
                break
            length = float(np.clip(length * target / dur, 0.5, 2.5))
        return best

    def text(self, latin: str, style: str) -> np.ndarray:
        parts = [np.zeros(int(0.12 * SR))]
        for m in CLAUSE.finditer(latin):
            chunk = m.group(0).strip()
            if not re.search(r"[A-Za-zĀ-ȳ]", chunk):
                continue
            parts.append(self.clause(chunk, style))
            punct = re.findall(r"[,;:.?!]", chunk)
            parts.append(np.zeros(int(PAUSE[punct[-1] if punct else ""] * SR)))
        parts.append(np.zeros(int(0.2 * SR)))
        audio = np.concatenate(parts).astype(np.float32)
        peak = float(np.abs(audio).max()) or 1.0
        return audio * (0.89 / peak)
