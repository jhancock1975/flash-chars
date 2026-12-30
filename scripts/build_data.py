#!/usr/bin/env python3
"""Build the bundled data files for Flash Chars.

    scripts/build_data.py <dir with Unihan_*.txt, CJKRadicals.txt, cjk-decomp.txt>

Sources (fetched by scripts/fetch-data):
  - Unicode Unihan database and CJKRadicals.txt (Unicode License v3)
  - cjk-decomp.txt by Gavin Grover, via github.com/amake/cjk-decomp (Apache 2.0)
  - scripts/shape_forms.tsv, hand-written names for the most-used numbered shapes

Writes, under FlashChars/Resources/:
  radicals.json   the 214 Kangxi radicals with zhuyin answers
  chars.tsv       char, zhuyin readings, radical.residual-strokes, English gloss
  decomp.txt      cjk-decomp, trimmed to the records the app can reach
  shapes.tsv      key, name, description: labels for cjk-decomp's numbered shapes
                  (which Unicode does not encode) and for the CJK strokes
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
# zhuyin -> pinyin (the inverse of the above; output is tone-marked pinyin)
# ---------------------------------------------------------------------------
_MARKED = {
    1: "\u0304", 2: "\u0301", 3: "\u030c", 4: "\u0300",
}
_ZHUYIN_TONES = {"ˊ": 2, "ˇ": 3, "ˋ": 4, "˙": 5}
_BARE_FINALS = ("a", "o", "e", "ê", "ai", "ei", "ao", "ou", "an", "en", "ang", "eng", "er")


def _syllable_table():
    """Toneless zhuyin -> toneless pinyin, built by running the forward converter."""
    table = {}

    def add(py):
        z = pinyin_to_zhuyin(py)
        if z:
            table.setdefault(z.rstrip("˙"), py)

    for py in Y_W:
        add(py)
    for py in _BARE_FINALS:
        add(py)
    for ini in INITIALS:
        for fin in FINALS:
            if ini in ("j", "q", "x") and fin.startswith("ü"):
                add(ini + "u" + fin[1:])       # written ju, que, xuan, jun
                continue
            add(ini + fin)
        if ini in ("zh", "ch", "sh", "r", "z", "c", "s"):
            add(ini + "i")
    for py in SPECIAL:
        add(py)
    return table


_SYLLABLES = _syllable_table()


def mark_tone(base, tone):
    """Put the tone mark on a toneless pinyin syllable: a/e, then the o of ou, else the last vowel."""
    if tone == 5:
        return base
    mark = _MARKED[tone]
    vowels = [i for i, c in enumerate(base) if c in "aeiouüê"]
    if not vowels:
        # syllabic nasals (n, ng, m): mark the first letter
        return unicodedata.normalize("NFC", base[0] + mark + base[1:])
    at = None
    for v in "ae":
        if v in base:
            at = base.index(v)
            break
    if at is None and "ou" in base:
        at = base.index("o")
    if at is None:
        at = vowels[-1]
    return unicodedata.normalize("NFC", base[:at + 1] + mark + base[at + 1:])


def zhuyin_to_pinyin(zhuyin):
    """Convert one zhuyin syllable to tone-marked pinyin; None if it has no spelling."""
    tone = 1
    body = ""
    for ch in zhuyin.replace("·", "˙"):
        if ch in _ZHUYIN_TONES:
            tone = _ZHUYIN_TONES[ch]
        elif ch != "ˉ" and not ch.isspace():
            body += ch
    base = _SYLLABLES.get(body)
    if base is None:
        return None
    return mark_tone(base, tone)


# ---------------------------------------------------------------------------
# Unihan
# ---------------------------------------------------------------------------
def load_unihan(data_dir, fields):
    want = set(fields)
    table = {}
    for name in ("Unihan_Readings.txt", "Unihan_IRGSources.txt", "Unihan_OtherMappings.txt"):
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


# Forms a learner may write for a radical, by hand or as a component: what the
# handwriting check accepts besides the radical itself.
RADICAL_VARIANTS = {
    "水": ["氵"], "人": ["亻"], "心": ["忄"], "手": ["扌"], "火": ["灬"], "犬": ["犭"],
    "艸": ["艹"], "辵": ["辶"], "邑": ["阝"], "阜": ["阝"], "刀": ["刂"], "示": ["礻"],
    "衣": ["衤"], "玉": ["王"], "肉": ["月"], "网": ["罒"], "老": ["耂"], "攴": ["攵"],
    "糸": ["糹"], "言": ["訁"], "金": ["釒"], "食": ["飠"],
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


# -- labels for shapes Unicode does not encode --------------------------------
# cjk-decomp numbers the shapes it needs but Unicode lacks (37024, 90011 ...).
# Most are its own groupings of encoded parts, so each gets a description built
# from its record ("亠 over 口", "冫 mirrored") and a name in the way Chinese
# teachers name a part with no name of its own: after a common character it is
# found in, and where (寒字底, the bottom of 寒).

# Stroke names from the letters in the Unicode names (CJK STROKE HZG ...).
STROKE_LETTERS = {"H": ("橫", "horizontal"), "S": ("豎", "vertical"), "P": ("撇", "left-falling"),
                  "N": ("捺", "right-falling"), "D": ("點", "dot"), "T": ("提", "rising"),
                  "Z": ("折", "turn"), "G": ("鉤", "hook"), "W": ("彎", "bend"),
                  "X": ("斜", "slant"), "B": ("扁", "flat"), "Q": ("圈", "circle")}


def stroke_name(ch):
    """('橫折鉤', 'horizontal-turn-hook') for ㇆; None for anything not a CJK stroke."""
    if len(ch) != 1 or not 0x31C0 <= ord(ch) <= 0x31EF:
        return None
    letters = unicodedata.name(ch, "").removeprefix("CJK STROKE ")
    if not letters or any(c not in STROKE_LETTERS for c in letters):
        return None
    return ("".join(STROKE_LETTERS[c][0] for c in letters),
            "-".join(STROKE_LETTERS[c][1] for c in letters))


def parse_record(value):
    m = re.match(r"([^(]*)\((.*)\)$", value)
    if not m:
        return None, []
    return m.group(1), [p for p in m.group(2).split(",") if p]


# -- corrections to cjk-decomp -------------------------------------------------
# Numbered shapes that are only the squeezed form of a real character.
SAME_AS = {
    "37084": "皀",   # left of 即 and 既, middle of 卿 and 鄉
    "37105": "良",   # left of 郎 and 朗, lower part of 飠
}

# Records that are wrong. cjk-decomp has 鄉 as 乡 beside 郎, but its middle is 皀,
# the food vessel that is also the lower part of 食, and has nothing to do with 郎.
RECORD_FIXES = {"鄉": "a(乡,皀,阝)", "郷": "a(乡,皀,阝)", "鄕": "a(乡,皀,阝)"}

# Glosses Unihan marks as doubtful.
GLOSS_FIXES = {"皀": "food vessel, grain; lower part of 食, to eat"}


def correct_decomp(decomp):
    """The table with RECORD_FIXES applied and SAME_AS shapes replaced by their characters."""
    out = {}
    for key, value in decomp.items():
        if key in SAME_AS:
            continue
        kind, parts = parse_record(RECORD_FIXES.get(key, value))
        out[key] = value if kind is None else f"{kind}({','.join(SAME_AS.get(p, p) for p in parts)})"
    return out


def is_shape_id(key):
    return key.isascii() and key.isdigit()


# Where part i of n sits in a record of this kind: (Chinese suffix, English).
def position(kind, i, n):
    k = kind.split("/")[0]
    if k == "d" or k.startswith("d"):
        if i == 0:
            return "頭", "top"
        return ("底", "bottom") if i == n - 1 else ("中", "middle")
    if k == "a":
        if i == 0:
            return "旁", "left side"
        return ("邊", "right side") if i == n - 1 else ("中", "middle")
    if k.startswith(("w", "s")):
        return ("框", "frame") if i == 0 else ("心", "inside")
    return None


REPEAT = {"ra": "two {0} side by side", "rd": "two {0} stacked",
          "r3a": "three {0} side by side", "r3d": "three {0} stacked",
          "r3tr": "three {0} in a triangle", "r4sq": "four {0} in a square",
          "refh": "{0} mirrored left to right", "refv": "{0} flipped top to bottom",
          "rot": "{0} turned around", "rrefl": "{0} beside its mirror image",
          "rrefr": "{0} beside its mirror image", "rrefd": "{0} over its reflection",
          "rrot": "{0} with a copy turned around"}


def describe(kind, parts, label):
    """A plain description of one cjk-decomp record, parts named by `label`."""
    k = kind.split("/")[0]
    names = [label(p) for p in parts]
    if len(parts) == 1:
        if k in REPEAT:
            return REPEAT[k].format(names[0])
        if k.startswith("r"):
            return f"{names[0]} repeated"
        return f"a variant of {names[0]}"
    a, b = names[0], names[-1]
    if k == "a":
        return " beside ".join(names)
    if k.startswith("d"):
        return " over ".join(names)
    if k.startswith("w"):
        return f"{a} with {b} inside"
    if k.startswith("s"):
        return f"{a} around {b}"
    if k == "lock":
        return f"{a} and {b} interlocked"
    if k == "ba":
        return f"{b} between the halves of {a}"
    return " + ".join(names)


FORMS = ROOT / "scripts" / "shape_forms.tsv"


def load_forms(path=FORMS):
    """(key, Chinese name, English name) rows from the hand-written shape table."""
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            key, zh, en = line.split("\t")
            rows.append((key, zh, en))
    return rows


def shape_labels(decomp, uni):
    """{key: (name, description)} for every numbered shape and every CJK stroke."""
    recs = {k: parse_record(v) for k, v in decomp.items()}

    def rank(ch):
        """Lower is more common: Big5 level 1 (Taiwan's common characters) first,
        then other Big5, then the rest; Hanyu Pinlu frequency breaks ties."""
        e = uni.get(ch, {})
        freq = sum(int(x) for x in re.findall(r"\((\d+)\)", e.get("kHanyuPinlu", "")))
        big5 = e.get("kBigFive", "").split()
        code = int(big5[0].strip("'"), 16) if big5 else 0
        tier = 0 if 0xA440 <= code <= 0xC67E else 1 if code else 2
        return (tier, -freq, ch)

    users = {}
    for key, (kind, parts) in recs.items():
        for i, p in enumerate(parts):
            users.setdefault(p, []).append((key, kind, i, len(parts)))

    def hosts(key, steps=0, seen=frozenset()):
        """(host, [positions from the host down]) for each character the shape is in,
        climbing through numbered shapes and through rare characters."""
        for host, kind, i, n in users.get(key, []):
            if host in seen or steps > 5:
                continue
            pos = position(kind, i, n)
            if not is_shape_id(host):
                yield host, [pos]
            if is_shape_id(host) or rank(host)[0] > 0:
                for up, path in hosts(host, steps + 1, seen | {key}):
                    yield up, path + [pos]

    names = {}
    for key in recs:
        if not is_shape_id(key):
            continue
        best = min(hosts(key), key=lambda h: (rank(h[0]), len(h[1])), default=None)
        if not best:
            continue
        ch, path = best
        top = path[0]                        # where it sits in the host itself
        if top and len(path) == 1:
            names[key] = (f"{ch}字{top[0]}", f"{top[1]} of {ch}")
        elif top:
            names[key] = (f"{ch}字{top[0]}部件", f"part of the {top[1]} of {ch}")
        else:
            names[key] = (f"{ch}字部件", f"part of {ch}")
    # Hand-written names for the most-used shapes: what the shape is ("form of 臥",
    # "two vertical strokes"), which beats where it happens to sit in some character.
    for key, zh, en in load_forms():
        if key in names or key in recs:
            names[key] = (zh, en)

    def label(p, depth=0):
        if stroke_name(p):
            return f"{p} ({stroke_name(p)[1]})"
        if not is_shape_id(p):
            return p
        kind, parts = recs.get(p, (None, []))
        # A small group of known parts reads better spelled out than named.
        if kind is not None and depth < 1 and parts and not any(is_shape_id(q) for q in parts):
            return f"({describe(kind, parts, lambda q: label(q, depth + 1))})"
        if p in names:
            return names[p][0]
        return "another shape"

    out = {}
    for key, (zh, en) in names.items():
        kind, parts = recs[key]
        desc = describe(kind, parts, label) if parts else ""
        out[key] = (f"{zh} · {en}", desc)
    for cp in range(0x31C0, 0x31F0):
        sn = stroke_name(chr(cp))
        if sn:
            out[chr(cp)] = (f"{sn[0]} · {sn[1]} stroke", "")
    return out


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    data = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    fields = ["kMandarin", "kHanyuPinlu", "kXHC1983", "kTGHZ2013", "kHanyuPinyin",
              "kDefinition", "kRSUnicode", "kBigFive"]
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
            pinyin = [zhuyin_to_pinyin(z) for z in answers]
            if None in pinyin:
                sys.exit(f"no pinyin for radical {n} {ch}: {answers}")
            row = {"number": n, "char": ch, "zhuyin": answers, "pinyin": pinyin, "meaning": gloss}
            if ch in RADICAL_VARIANTS:
                row["variants"] = RADICAL_VARIANTS[ch]
            radicals.append(row)
    assert len(radicals) == 214, len(radicals)
    assert {r["char"] for r in radicals} >= set(RADICAL_VARIANTS), "variant for an unknown radical"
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
    decomp = correct_decomp(decomp)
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

    labels = shape_labels({k: decomp[k] for k in keep}, uni)
    with open(OUT / "shapes.tsv", "w", encoding="utf-8") as f:
        for key in sorted(labels, key=lambda k: (is_shape_id(k), k)):
            name, desc = labels[key]
            f.write(f"{key}\t{name}\t{desc}\n")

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
            gloss = GLOSS_FIXES.get(ch, e.get("kDefinition", "")).replace("\t", " ")[:80]
            f.write(f"{ch}\t{' '.join(z)}\t{rad}\t{gloss}\n")
            rows += 1
    print(f"radicals: {len(radicals)}  decomp records: {len(keep)}  chars: {rows}  "
          f"shape labels: {len(labels)}")


if __name__ == "__main__":
    main()
