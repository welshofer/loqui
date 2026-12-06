"""Speaker-consistency check: is a clip the same voice as a reference set?

Uses Resemblyzer speaker embeddings (cosine similarity to the reference
centroid) and median pitch, so voice drift (another speaker, another gender)
can be caught automatically.
"""

import io
import subprocess

import librosa
import numpy as np
import soundfile as sf
from resemblyzer import VoiceEncoder, preprocess_wav

_enc = None


def load16k(path_or_bytes) -> np.ndarray:
    args = ["ffmpeg", "-v", "error", "-i", "pipe:0" if isinstance(path_or_bytes, bytes) else str(path_or_bytes),
            "-ar", "16000", "-ac", "1", "-f", "wav", "-"]
    raw = subprocess.run(args, input=path_or_bytes if isinstance(path_or_bytes, bytes) else None,
                         capture_output=True, check=True).stdout
    return sf.read(io.BytesIO(raw), dtype="float32")[0]


def embed(audio16k: np.ndarray) -> np.ndarray:
    global _enc
    if _enc is None:
        _enc = VoiceEncoder(verbose=False)
    return _enc.embed_utterance(preprocess_wav(audio16k, source_sr=16000))


def pitch(audio16k: np.ndarray) -> float:
    f, _, _ = librosa.pyin(audio16k, fmin=60, fmax=400, sr=16000)
    f = f[~np.isnan(f)]
    return float(np.median(f)) if len(f) else float("nan")


def centroid(embs: list[np.ndarray]) -> np.ndarray:
    c = np.mean(embs, axis=0)
    return c / np.linalg.norm(c)
