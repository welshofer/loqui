"""Latin text → IPA phonemes, in Classical or Ecclesiastical pronunciation.

The output uses the phoneme inventory of Italian neural voices (Piper, Kokoro),
in the same style eSpeak NG uses for Italian: the stress mark sits right before
the stressed vowel, and long consonants and vowels take ː.

Vowel length (macrons) drives both the stress and, in Classical style, the
length of the vowel itself, so the input should be fully macronized.
"""

from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass, field

LONG_VOWELS = {"ā": "a", "ē": "e", "ī": "i", "ō": "o", "ū": "u", "ȳ": "y"}
SHORT_VOWELS = set("aeiouy")
DIAERESIS = {"ä": "a", "ë": "e", "ï": "i", "ö": "o", "ü": "u"}
FRONT = set("eiyēīȳ")
STOPS = set("pbtdkɡf")
LIQUIDS = set("lr")

# Words ending in -que that are not "X + enclitic -que".
QUE_WORDS = {
    "atque", "neque", "itaque", "quoque", "usque", "ubīque", "undique", "dēnique",
    "quisque", "quaeque", "quodque", "quidque", "quicque", "utique", "plērumque",
    "utrumque", "uterque", "utraque", "quīque", "cuīque", "absque", "quōque",
}


def is_vowel(ch: str) -> bool:
    return ch in LONG_VOWELS or ch in SHORT_VOWELS or ch in DIAERESIS


@dataclass
class Seg:
    kind: str            # "C" or "V"
    ph: str              # phoneme ("" = counts for syllable weight only)
    long: bool = False   # long vowel
    diph: bool = False   # diphthong
    base: str = ""       # vowel letter(s), for rendering


@dataclass
class Syllable:
    onset: list[Seg] = field(default_factory=list)
    nucleus: Seg | None = None
    coda: list[Seg] = field(default_factory=list)

    @property
    def heavy(self) -> bool:
        return bool(self.coda) or (self.nucleus is not None and (self.nucleus.long or self.nucleus.diph))


def segments(word: str, eccl: bool) -> list[Seg]:
    w = word.lower().replace("j", "i")
    if eccl:
        w = re.sub(r"^mihi$", "miki", w)
        w = re.sub(r"^nihil", "nikil", w)
    out: list[Seg] = []
    i, n = 0, len(w)

    def at(k: int) -> str:
        return w[k] if 0 <= k < n else ""

    def front(k: int) -> bool:
        c = at(k)
        return c != "" and (c in FRONT or (c in "ao" and at(k + 1) == "e"))

    def vowel_next(k: int) -> bool:
        return is_vowel(at(k))

    while i < n:
        c = w[i]
        prev = at(i - 1)

        # Vowels and diphthongs
        if c in DIAERESIS:
            out.append(Seg("V", "", base=DIAERESIS[c]))
            i += 1
            continue
        if c in LONG_VOWELS:
            out.append(Seg("V", "", long=True, base=LONG_VOWELS[c]))
            i += 1
            continue
        if c in SHORT_VOWELS:
            two = w[i:i + 2]
            if two in ("ae", "oe", "au"):
                out.append(Seg("V", "", diph=True, base=two))
                i += 2
                continue
            if c == "i" and vowel_next(i + 1) and (i == 0 or is_vowel(prev)):
                # Consonantal i: iam, Iūlius, maior (= mai-ior, so the syllable before is heavy)
                if i > 0:
                    out.append(Seg("C", ""))
                out.append(Seg("C", "j"))
                i += 1
                continue
            if c == "u" and prev == "g" and at(i - 2) == "n" and vowel_next(i + 1):
                out[-1] = Seg("C", "ɡw")   # lingua, sanguis
                i += 1
                continue
            out.append(Seg("V", "", base=c))
            i += 1
            continue

        # Consonants
        if c == "q" and at(i + 1) == "u":
            out.append(Seg("C", "kw"))
            i += 2
            continue
        if c == "v":
            out.append(Seg("C", "v" if eccl else "w"))
            i += 1
            continue
        if c == "h":
            i += 1   # silent (or merged into ph/th/ch)
            continue
        if c == "x":
            if eccl and at(i + 1) == "c" and front(i + 2):
                out += [Seg("C", "k"), Seg("C", "ʃ")]
                i += 2
            else:
                out += [Seg("C", "k"), Seg("C", "s")]
                i += 1
            continue
        if c == "z":
            out.append(Seg("C", "dz"))
            i += 1
            continue
        if c == "p" and at(i + 1) == "h":
            out.append(Seg("C", "f" if eccl else "p"))
            i += 2
            continue
        if c in "tc" and at(i + 1) == "h":
            out.append(Seg("C", "t" if c == "t" else "k"))
            i += 2
            continue
        if c == "c":
            if eccl and at(i + 1) == "c" and front(i + 2):
                out += [Seg("C", "t"), Seg("C", "tʃ")]
                i += 2
            elif eccl and front(i + 1):
                out.append(Seg("C", "tʃ"))
                i += 1
            else:
                out.append(Seg("C", "k"))
                i += 1
            continue
        if c == "s" and eccl and at(i + 1) == "c" and front(i + 2):
            if out and out[-1].kind == "V":
                out.append(Seg("C", ""))   # still two consonants for syllable weight
            out.append(Seg("C", "ʃ"))
            i += 2
            continue
        if c == "g":
            if eccl and at(i + 1) == "n":
                if out and out[-1].kind == "V":
                    out.append(Seg("C", ""))
                out.append(Seg("C", "ɲ"))
                i += 2
            elif eccl and front(i + 1):
                out.append(Seg("C", "dʒ"))
                i += 1
            else:
                out.append(Seg("C", "ŋ" if at(i + 1) == "n" else "ɡ"))
                i += 1
            continue
        if c == "t" and eccl and at(i + 1) == "i" and vowel_next(i + 2) and (prev == "" or prev not in "stx"):
            out.append(Seg("C", "ts"))   # nātiō → natsio
            i += 1
            continue
        if c == "n" and at(i + 1) != "" and at(i + 1) in "cgqx" and not (eccl and at(i + 1) == "c" and front(i + 2)):
            out.append(Seg("C", "ŋ"))
            i += 1
            continue
        if c == "y":
            out.append(Seg("V", "", base="i"))
            i += 1
            continue
        if c.isalpha():
            out.append(Seg("C", {"r": "r"}.get(c, c)))
        i += 1
    return out


def syllabify(segs: list[Seg]) -> list[Syllable]:
    vowels = [k for k, s in enumerate(segs) if s.kind == "V"]
    if not vowels:
        return [Syllable(onset=segs)]
    sylls = [Syllable(nucleus=segs[v]) for v in vowels]
    sylls[0].onset = segs[: vowels[0]]
    for j in range(len(vowels) - 1):
        cs = segs[vowels[j] + 1: vowels[j + 1]]
        if len(cs) >= 2 and cs[-2].ph in STOPS and cs[-1].ph in LIQUIDS:
            split = len(cs) - 2      # muta cum liquida: te-ne-brae
        else:
            split = max(0, len(cs) - 1)
        sylls[j].coda = cs[:split]
        sylls[j + 1].onset = cs[split:]
    sylls[-1].coda = segs[vowels[-1] + 1:]
    return sylls


def stress_index(word: str, sylls: list[Syllable]) -> int:
    n = len(sylls)
    w = unicodedata.normalize("NFC", word.lower())
    if w.endswith("que") and w not in QUE_WORDS and n >= 2:
        return n - 2         # populus-que → po-pu-LUS-que
    if n <= 2:
        return 0
    return n - 2 if sylls[n - 2].heavy else n - 3


def vowel_ph(seg: Seg, eccl: bool, stressed: bool) -> str:
    b = seg.base
    if seg.diph:
        if eccl:
            return {"ae": "ɛ" if stressed else "e", "oe": "ɛ" if stressed else "e", "au": "au"}[b]
        return {"ae": "ai", "oe": "oi", "au": "au"}[b]
    if b == "y":
        b = "i"
    if eccl:
        if stressed and b in "eo":
            return {"e": "ɛ", "o": "ɔ"}[b]
        return b
    if seg.long:
        return b + "ː"
    return {"e": "ɛ", "o": "ɔ"}.get(b, b)


def word_ipa(word: str, eccl: bool) -> str:
    sylls = syllabify(segments(word, eccl))
    if not sylls or sylls[0].nucleus is None:
        return "".join(s.ph for s in sylls[0].onset) if sylls else ""
    stress = stress_index(word, sylls)
    out: list[str] = []
    pending_coda: list[str] = []
    for k, syl in enumerate(sylls):
        onset = [s.ph for s in syl.onset if s.ph]
        # A consonant that ends one syllable and begins the next is one long consonant.
        if pending_coda and onset and pending_coda[-1] == onset[0]:
            pending_coda.pop()
            onset[0] = onset[0] + "ː"
        out += pending_coda
        out += onset
        out.append(("ˈ" if k == stress else "") + vowel_ph(syl.nucleus, eccl, k == stress))
        pending_coda = [s.ph for s in syl.coda if s.ph]
    out += pending_coda
    return "".join(out)


TOKEN = re.compile(r"[A-Za-zĀĒĪŌŪȲāēīōūȳÄËÏÖÜäëïöü]+|[.,;:!?]")


def text_ipa(text: str, style: str = "classical") -> str:
    eccl = style.startswith("eccl")
    text = unicodedata.normalize("NFC", text).replace("—", ",").replace("–", ",")
    parts: list[str] = []
    for tok in TOKEN.findall(text):
        if tok in ".,;:!?":
            if parts:
                parts[-1] += {";": ",", ":": ","}.get(tok, tok)
        else:
            parts.append(word_ipa(tok, eccl))
    return " ".join(parts)


KOKORO_MAP = {"tʃ": "ʧ", "dʒ": "ʤ", "ts": "ʦ", "dz": "ʣ"}


def for_kokoro(ipa: str) -> str:
    for a, b in KOKORO_MAP.items():
        ipa = ipa.replace(a, b)
    return ipa


if __name__ == "__main__":
    import sys
    style = sys.argv[1] if len(sys.argv) > 1 else "classical"
    for line in sys.stdin:
        print(text_ipa(line.strip(), style))


def syllable_profile(text: str, style: str = "classical") -> tuple[int, int]:
    """(syllables, long vowels) in a piece of Latin text."""
    eccl = style.startswith("eccl")
    syl = long = 0
    for tok in TOKEN.findall(unicodedata.normalize("NFC", text)):
        if tok[0].isalpha():
            for s in syllabify(segments(tok, eccl)):
                if s.nucleus is not None:
                    syl += 1
                    long += s.nucleus.long or s.nucleus.diph
    return syl, long
