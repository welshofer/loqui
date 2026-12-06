"""Automatic listening check for rendered Latin clips (Gemini Decisions API).

Each clip gets one question about the words (all said, in order, nothing added)
and one question per pronunciation rule that applies to its text, e.g. a hard
c in Classical "vīcī". A clip passes when every answer is likely "yes".
"""

import base64
import re
import time
import unicodedata

from google import genai

FRONT = "eiyēīȳ"


def _letters(text: str) -> str:
    return unicodedata.normalize("NFC", text.lower())


def rule_questions(text: str, style: str) -> dict[str, dict]:
    t = _letters(text)
    q: dict[str, dict] = {}

    def has(pattern: str) -> bool:
        return re.search(pattern, t) is not None

    soft_c = has(rf"c(?=[{FRONT}]|ae|oe)")
    soft_g = has(rf"g(?=[{FRONT}]|ae|oe)")
    if style == "classical":
        if soft_c:
            q["hard_c"] = {"type": "noul", "instructions":
                "In this Latin recording, is every letter c pronounced as a hard K sound, including before e and i "
                "(for example vīcī = WEE-kee, Cicerō = KI-ke-roh), and never as 'ch' or 's'?"}
        if soft_g:
            q["hard_g"] = {"type": "noul", "instructions":
                "Is every letter g pronounced as a hard G (as in 'go'), including before e and i, never as 'j'?"}
        if "v" in t:
            q["v_as_w"] = {"type": "noul", "instructions":
                "Is every letter v pronounced like an English W (vēnī = WAY-nee), not like an English V?"}
        if has(r"ae"):
            q["ae_as_ai"] = {"type": "noul", "instructions":
                "Is 'ae' pronounced like the 'ai' in 'aisle' (Caesar = KAI-sar), not like 'e' or 'ee'?"}
    else:
        if soft_c:
            q["soft_c"] = {"type": "noul", "instructions":
                "In this Latin recording, is c before e, i, ae or oe pronounced 'ch' as in 'church' (Cicerō = CHEE-che-ro)?"}
        if soft_g:
            q["soft_g"] = {"type": "noul", "instructions":
                "Is g before e, i, ae or oe pronounced soft like the j in 'jet' (rēgem = RAY-jem)?"}
        if "v" in t:
            q["v_as_v"] = {"type": "noul", "instructions": "Is every letter v pronounced like an English V, not W?"}
    return q


def check(client: genai.Client, wav: bytes, text: str, style: str) -> dict[str, float]:
    """Probability of "yes" for each question about this clip."""
    spoken = text.replace(" · ", ", ")
    questions = {
        "words": {"type": "noul", "instructions":
            f"The recording should be someone reading this Latin aloud: \"{spoken}\". "
            "Does it contain exactly these words, in this order, with nothing left out, nothing added "
            "(no English, no commentary), and no word replaced by a different word?"},
        **rule_questions(text, style),
    }
    for attempt in range(6):
        try:
            r = client.decisions.create(
                model="gemini-decision-1",
                input=[{"type": "audio", "data": base64.b64encode(wav).decode(), "mime_type": "audio/wav"}],
                questions=questions,
            )
            return {k: float(v.noul) for k, v in r.answers.items()}
        except Exception as e:
            wait = 4 * 2 ** attempt
            print(f"  check retry in {wait}s: {str(e)[:140]}", flush=True)
            time.sleep(wait)
    raise RuntimeError(f"check failed for {text!r}")
