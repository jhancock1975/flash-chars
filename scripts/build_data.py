#!/usr/bin/env python3
"""Build the bundled data files for Flash Chars.

    scripts/build_data.py <dir with Unihan_*.txt, CJKRadicals.txt, cjk-decomp.txt>

Sources (fetched by scripts/fetch-data):
  - Unicode Unihan database and CJKRadicals.txt (Unicode License v3)
  - cjk-decomp.txt by Gavin Grover, via github.com/amake/cjk-decomp (Apache 2.0)

Writes, under FlashChars/Resources/:
  radicals.json   the 214 Kangxi radicals with zhuyin answers
  chars.tsv       char, zhuyin readings, radical.residual-strokes, English gloss
  decomp.txt      cjk-decomp, trimmed to the records the app can reach
"""
import json
import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "FlashChars" / "Resources"

# ---------------------------------------------------------------------------
# pinyin -> zhuyin
# ---------------------------------------------------------------------------
TONE_MARKS = {"ˉ": "", 1: "", 2: "ˊ", 3: "ˇ", 4: "ˋ", 5: "˙"}
_TONED = {
    "ā": ("a", 1), "á": ("a", 2), "ǎ": ("a", 3), "à": ("a", 4),
    "ē": ("e", 1), "é": ("e", 2), "ě": ("e", 3), "è": ("e", 4),
    "ī": ("i", 1), "í": ("i", 2), "ǐ": ("i", 3), "ì": ("i", 4),
    "ō": ("o", 1), "ó": ("o", 2), "ǒ": ("o", 3), "ò": ("o", 4),
    "ū": ("u", 1), "ú": ("u", 2), "ǔ": ("u", 3), "ù": ("u", 4),
    "ǖ": ("ü", 1), "ǘ": ("ü", 2), "ǚ": ("ü", 3), "ǜ": ("ü", 4),
    "ń": ("n", 2), "ň": ("n", 3), "ǹ": ("n", 4), "ḿ": ("m", 2),
    "ê̄": ("ê", 1), "ế": ("ê", 2), "ê̌": ("ê", 3), "ề": ("ê", 4),
}

INITIALS = {
    "zh": "ㄓ", "ch": "ㄔ", "sh": "ㄕ",
    "b": "ㄅ", "p": "ㄆ", "m": "ㄇ", "f": "ㄈ", "d": "ㄉ", "t": "ㄊ",
    "n": "ㄋ", "l": "ㄌ", "g": "ㄍ", "k": "ㄎ", "h": "ㄏ", "j": "ㄐ",
    "q": "ㄑ", "x": "ㄒ", "r": "ㄖ", "z": "ㄗ", "c": "ㄘ", "s": "ㄙ",
}

FINALS = {
    "a": "ㄚ", "o": "ㄛ", "e": "ㄜ", "ê": "ㄝ", "ai": "ㄞ", "ei": "ㄟ",
    "ao": "ㄠ", "ou": "ㄡ", "an": "ㄢ", "en": "ㄣ", "ang": "ㄤ",
    "eng": "ㄥ", "er": "ㄦ", "ong": "ㄨㄥ",
    "i": "ㄧ", "ia": "ㄧㄚ", "ie": "ㄧㄝ", "iao": "ㄧㄠ", "iu": "ㄧㄡ",
    "ian": "ㄧㄢ", "in": "ㄧㄣ", "iang": "ㄧㄤ", "ing": "ㄧㄥ",
    "iong": "ㄩㄥ", "io": "ㄧㄛ",
    "u": "ㄨ", "ua": "ㄨㄚ", "uo": "ㄨㄛ", "uai": "ㄨㄞ", "ui": "ㄨㄟ",
    "uan": "ㄨㄢ", "un": "ㄨㄣ", "uang": "ㄨㄤ", "ueng": "ㄨㄥ",
    "ü": "ㄩ", "üe": "ㄩㄝ", "üan": "ㄩㄢ", "ün": "ㄩㄣ",
}

# y- and w- spellings carry no initial; rewrite them to the bare final.
Y_W = {
    "yi": "i", "ya": "ia", "ye": "ie", "yao": "iao", "you": "iu",
    "yan": "ian", "yin": "in", "yang": "iang", "ying": "ing",
    "yong": "iong", "yo": "io", "yu": "ü", "yue": "üe", "yuan": "üan",
    "yun": "ün", "wu": "u", "wa": "ua", "wo": "uo", "wai": "uai",
    "wei": "ui", "wan": "uan", "wen": "un", "wang": "uang", "weng": "ueng",
}

# Syllabic nasals and interjections with no regular zhuyin spelling.
SPECIAL = {"m": "ㄇ", "n": "ㄋ", "ng": "ㄫ", "hm": "ㄏㄇ", "hng": "ㄏㄫ"}


def split_tone(syllable):
    """'zhǎng' -> ('zhang', 3). Unmarked syllables are neutral tone (5)."""
    s = unicodedata.normalize("NFC", syllable.strip().lower())
    tone = 5
    out = []
    for ch in s:
        if ch in _TONED:
            base, tone = _TONED[ch]
            out.append(base)
        else:
            out.append(ch)
    base = "".join(out).replace("v", "ü")
    # NFC can leave ê + combining macron/caron, and bare u + diaeresis.
    base = unicodedata.normalize("NFC", base)
    for mark, t in (("\u0304", 1), ("\u030c", 3)):
        if mark in base:
            base, tone = base.replace(mark, ""), t
    return base, tone


def pinyin_to_zhuyin(syllable):
    """Convert one toned pinyin syllable to zhuyin; None if it has no spelling."""
    base, tone = split_tone(syllable)
    if not base or not re.fullmatch(r"[a-zêü]+", base):
        return None
    if base in SPECIAL:
        body = SPECIAL[base]
    else:
        initial = ""
        rest = base
        if base in Y_W:
            rest = Y_W[base]
        else:
            for ini in ("zh", "ch", "sh"):
                if base.startswith(ini):
                    initial, rest = ini, base[len(ini):]
                    break
            else:
                if base[0] in INITIALS:
                    initial, rest = base[0], base[1:]
        if initial and rest == "i" and initial in ("zh", "ch", "sh", "r", "z", "c", "s"):
            body = INITIALS[initial]           # zhi, chi, shi, ri, zi, ci, si
        else:
            if initial in ("j", "q", "x") and rest.startswith("u"):
                rest = "ü" + rest[1:]          # ju, que, xuan, jun
            if rest not in FINALS:
                return None
            body = INITIALS.get(initial, "") + FINALS[rest]
    if tone == 5:
        return body + "˙"                      # stored after; the app accepts either side
    return body + TONE_MARKS[tone]


# ---------------------------------------------------------------------------
# Unihan
# ---------------------------------------------------------------------------
def load_unihan(data_dir, fields):
    want = set(fields)
    table = {}
    for name in ("Unihan_Readings.txt", "Unihan_IRGSources.txt"):
        with open(data_dir / name, encoding="utf-8") as f:
            for line in f:
                if line.startswith("#") or not line.strip():
                    continue
                cp, field, value = line.rstrip("\n").split("\t", 2)
                if field in want:
                    ch = chr(int(cp[2:], 16))
                    table.setdefault(ch, {})[field] = value
    return table


def readings_for(entry):
    """All plausible Mandarin readings, zh-Hant preferred reading first.

    UAX #38: when kMandarin has two values, the first is the zh-Hans reading and
    the second the zh-Hant one.
    """
    ordered = []
    mand = entry.get("kMandarin", "").split()
    if len(mand) == 2:
        mand = [mand[1], mand[0]]
    ordered += mand
    for v in entry.get("kHanyuPinlu", "").split():
        ordered.append(v.split("(")[0])
    for field in ("kXHC1983", "kTGHZ2013", "kHanyuPinyin"):
        for item in entry.get(field, "").split():
            for v in item.split(":", 1)[-1].split(","):
                ordered.append(v)
    seen = []
    for p in ordered:
        z = pinyin_to_zhuyin(p)
        if z and z not in seen:
            seen.append(z)
    return seen


# Radical names per the Ministry of Education 部首字音讀表
# (https://dict.mini.moe.edu.tw/SearchIndex/RadicalsTable), where they differ from
# the character's Unihan zh-Hant reading. Checked against all 214 rows; every
# other radical's MOE reading equals its kMandarin zh-Hant value.
RADICAL_PRIMARY = {
    10: "ㄖㄣˊ",   # 儿 (ㄦˊ is the simplified 兒)
    16: "ㄐㄧ",    # 几 (small table); jǐ is the simplified 幾
    17: "ㄎㄢˇ",   # 凵
    27: "ㄏㄢˇ",   # 厂 (cliff); chǎng is the simplified 廠
    36: "ㄒㄧˋ",   # 夕
    51: "ㄍㄢ",    # 干; gàn is the simplified 幹
    53: "ㄧㄢˇ",   # 广; guǎng is the simplified 廣
    60: "ㄔ",     # 彳
    90: "ㄑㄧㄤˊ",  # 爿
    104: "ㄔㄨㄤˊ",  # 疒
    116: "ㄒㄩㄝˋ",  # 穴
    138: "ㄍㄣˋ",  # 艮
    142: "ㄏㄨㄟˇ",  # 虫
    143: "ㄒㄧㄝˇ",  # 血
    168: "ㄔㄤˊ",  # 長
    171: "ㄉㄞˋ",  # 隶; lì is the simplified 隸
    193: "ㄌㄧˋ",  # 鬲
    205: "ㄇㄧㄣˇ",  # 黽
}

# Readings Unihan gives that belong to a simplified character the radical
# doubles as, so they are not accepted for the traditional radical.
SIMPLIFIED_ONLY = {10: ["ㄦˊ"], 16: ["ㄐㄧˇ"], 27: ["ㄔㄤˇ"], 51: ["ㄍㄢˋ"], 53: ["ㄍㄨㄤˇ"], 171: ["ㄌㄧˋ"]}

# Glosses where Unihan describes the simplified character the radical doubles as.
RADICAL_MEANING = {
    10: "legs; walking man", 16: "small table", 27: "cliff",
    51: "shield; to oppose", 53: "shelter, house on a cliff",
}


def radical_answers(n, entry):
    """MOE name first, then the character's own zh-Hant reading(s).

    Deliberately narrower than readings_for(): the "also accepted" list is shown
    to learners, so obscure dictionary readings do not belong in it.
    """
    mand = entry.get("kMandarin", "").split()
    if len(mand) == 2:
        mand = [mand[1]]                        # zh-Hant value only
    answers = [RADICAL_PRIMARY[n]] if n in RADICAL_PRIMARY else []
    for p in mand:
        z = pinyin_to_zhuyin(p)
        if z and z not in answers and z not in SIMPLIFIED_ONLY.get(n, []):
            answers.append(z)
    return answers


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    data = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    fields = ["kMandarin", "kHanyuPinlu", "kXHC1983", "kTGHZ2013", "kHanyuPinyin",
              "kDefinition", "kRSUnicode"]
    uni = load_unihan(data, fields)

    # -- radicals -------------------------------------------------------------
    radicals = []
    with open(data / "CJKRadicals.txt", encoding="utf-8") as f:
        for line in f:
            if line.startswith("#") or not line.strip():
                continue
            num, _, unified = [x.strip() for x in line.split(";")]
            if not num.isdigit():
                continue                       # 90', 213' ... simplified forms
            n = int(num)
            ch = chr(int(unified, 16))
            entry = uni.get(ch, {})
            answers = radical_answers(n, entry)
            if not answers:
                sys.exit(f"no reading for radical {n} {ch}")
            gloss = entry.get("kDefinition", "")
            gloss = re.sub(r";?\s*(Kangxi )?rad(ical|\.)\s*\d+\s*", "", gloss).strip(" ;,")
            gloss = RADICAL_MEANING.get(n, gloss)
            radicals.append({"number": n, "char": ch, "zhuyin": answers, "meaning": gloss})
    assert len(radicals) == 214, len(radicals)
    (OUT / "radicals.json").write_text(
        json.dumps(radicals, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")

    # -- decomposition --------------------------------------------------------
    decomp = {}
    with open(data / "cjk-decomp.txt", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or ":" not in line:
                continue
            key, rest = line.split(":", 1)
            decomp[key] = rest
    # Keep BMP + Ext-B..D unified characters and every intermediate they reach.
    keep = set()

    def visit(key):
        if key in keep or key not in decomp:
            return
        keep.add(key)
        m = re.match(r"[^(]*\((.*)\)$", decomp[key])
        if m and m.group(1):
            for part in m.group(1).split(","):
                visit(part)

    for key in decomp:
        if not key.isdigit():
            visit(key)
    with open(OUT / "decomp.txt", "w", encoding="utf-8") as f:
        for key in sorted(keep, key=lambda k: (k.isdigit(), k)):
            f.write(f"{key}:{decomp[key]}\n")

    # -- per-character readings and glosses -----------------------------------
    rows = 0
    with open(OUT / "chars.tsv", "w", encoding="utf-8") as f:
        for ch in sorted(uni):
            e = uni[ch]
            if "kMandarin" not in e and "kDefinition" not in e:
                continue
            z = readings_for(e)[:3] if "kMandarin" in e else []
            rad = ""
            if "kRSUnicode" in e:
                rad = e["kRSUnicode"].split()[0].replace("'", "")   # "85.0" = radical 85 + 0 strokes
            gloss = e.get("kDefinition", "").replace("\t", " ")[:80]
            f.write(f"{ch}\t{' '.join(z)}\t{rad}\t{gloss}\n")
            rows += 1
    print(f"radicals: {len(radicals)}  decomp records: {len(keep)}  chars: {rows}")


if __name__ == "__main__":
    main()
