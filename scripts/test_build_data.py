#!/usr/bin/env python3
"""Tests for the pinyin -> zhuyin converter and the generated radical list.

    python3 scripts/test_build_data.py
"""
import json
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_data import OUT, describe, load_forms, pinyin_to_zhuyin, stroke_name, zhuyin_to_pinyin  # noqa: E402

CASES = {
    # tones
    "mā": "ㄇㄚ", "má": "ㄇㄚˊ", "mǎ": "ㄇㄚˇ", "mà": "ㄇㄚˋ", "ma": "ㄇㄚ˙",
    # zhi chi shi ri zi ci si take no final
    "zhī": "ㄓ", "chí": "ㄔˊ", "shì": "ㄕˋ", "rì": "ㄖˋ", "zǐ": "ㄗˇ", "cí": "ㄘˊ", "sī": "ㄙ",
    # retroflex initials with finals
    "zhǎng": "ㄓㄤˇ", "chuò": "ㄔㄨㄛˋ", "shuǐ": "ㄕㄨㄟˇ",
    # j q x take ü written as u
    "jué": "ㄐㄩㄝˊ", "qù": "ㄑㄩˋ", "xuán": "ㄒㄩㄢˊ", "jūn": "ㄐㄩㄣ", "jiōng": "ㄐㄩㄥ",
    # ü after n and l
    "nǚ": "ㄋㄩˇ", "lǜ": "ㄌㄩˋ", "lüè": "ㄌㄩㄝˋ", "lù": "ㄌㄨˋ",
    # y and w spellings
    "yī": "ㄧ", "yǔ": "ㄩˇ", "yuè": "ㄩㄝˋ", "yuán": "ㄩㄢˊ", "yún": "ㄩㄣˊ",
    "yòu": "ㄧㄡˋ", "yǎn": "ㄧㄢˇ", "yīn": "ㄧㄣ", "yǒng": "ㄩㄥˇ",
    "wǔ": "ㄨˇ", "wéi": "ㄨㄟˊ", "wén": "ㄨㄣˊ", "wēng": "ㄨㄥ", "wǒ": "ㄨㄛˇ",
    # contracted finals
    "niú": "ㄋㄧㄡˊ", "guǐ": "ㄍㄨㄟˇ", "gǔn": "ㄍㄨㄣˇ", "dōng": "ㄉㄨㄥ",
    # o after labials, er, ê
    "bō": "ㄅㄛ", "fó": "ㄈㄛˊ", "èr": "ㄦˋ", "ér": "ㄦˊ",
}


class ConverterTests(unittest.TestCase):
    def test_cases(self):
        for py, zy in CASES.items():
            with self.subTest(py=py):
                self.assertEqual(pinyin_to_zhuyin(py), zy)

    def test_round_trip(self):
        for py, zy in CASES.items():
            with self.subTest(py=py):
                back = zhuyin_to_pinyin(zy)
                self.assertEqual(pinyin_to_zhuyin(back), zy)

    def test_pinyin_spelling(self):
        # The converter picks the spelling; the round trip above only checks it means the same.
        for zy, py in {"ㄇㄨˋ": "mù", "ㄕㄨㄟˇ": "shuǐ", "ㄋㄩˇ": "nǚ", "ㄖㄣˊ": "rén",
                       "ㄔ": "chī", "ㄐㄩㄝˊ": "jué", "ㄧㄡˋ": "yòu", "ㄋㄧㄡˊ": "niú",
                       "ㄍㄨㄟˇ": "guǐ", "ㄌㄩㄝˋ": "lüè", "ㄨㄥ": "wēng", "ㄉㄨㄥ": "dōng",
                       "ㄇㄚ˙": "ma", "ㄦˊ": "ér", "ㄕˋ": "shì"}.items():
            with self.subTest(zy=zy):
                self.assertEqual(zhuyin_to_pinyin(zy), py)
        self.assertEqual(zhuyin_to_pinyin("˙ㄇㄚ"), "ma")
        self.assertIsNone(zhuyin_to_pinyin("ㄅㄅ"))

    def test_garbage(self):
        self.assertIsNone(pinyin_to_zhuyin("xyz"))
        self.assertIsNone(pinyin_to_zhuyin("q1"))


class GeneratedDataTests(unittest.TestCase):
    def test_radicals(self):
        rads = json.loads((OUT / "radicals.json").read_text(encoding="utf-8"))
        self.assertEqual([r["number"] for r in rads], list(range(1, 215)))
        by = {r["number"]: r for r in rads}
        # Ministry of Education 部首字音讀表, where it differs from Unihan's reading.
        moe = [(10, "儿", "ㄖㄣˊ"), (16, "几", "ㄐㄧ"), (17, "凵", "ㄎㄢˇ"), (27, "厂", "ㄏㄢˇ"),
               (36, "夕", "ㄒㄧˋ"), (51, "干", "ㄍㄢ"), (53, "广", "ㄧㄢˇ"), (60, "彳", "ㄔ"),
               (90, "爿", "ㄑㄧㄤˊ"), (104, "疒", "ㄔㄨㄤˊ"), (116, "穴", "ㄒㄩㄝˋ"),
               (138, "艮", "ㄍㄣˋ"), (142, "虫", "ㄏㄨㄟˇ"), (143, "血", "ㄒㄧㄝˇ"),
               (168, "長", "ㄔㄤˊ"), (171, "隶", "ㄉㄞˋ"), (174, "靑", "ㄑㄧㄥ"),
               (193, "鬲", "ㄌㄧˋ"), (205, "黽", "ㄇㄧㄣˇ"),
               (75, "木", "ㄇㄨˋ"), (85, "水", "ㄕㄨㄟˇ"), (9, "人", "ㄖㄣˊ")]
        for n, ch, z in moe:
            self.assertEqual(by[n]["char"], ch)
            self.assertEqual(by[n]["zhuyin"][0], z)

    def test_no_simplified_or_obscure_readings_accepted(self):
        rads = {r["number"]: r for r in json.loads((OUT / "radicals.json").read_text(encoding="utf-8"))}
        self.assertEqual(rads[1]["zhuyin"], ["ㄧ"])
        self.assertEqual(rads[9]["zhuyin"], ["ㄖㄣˊ"])
        self.assertEqual(rads[70]["zhuyin"], ["ㄈㄤ"])
        self.assertNotIn("ㄔㄤˇ", rads[27]["zhuyin"])
        self.assertNotIn("ㄍㄨㄤˇ", rads[53]["zhuyin"])
        self.assertNotIn("ㄦˊ", rads[10]["zhuyin"])
        self.assertTrue(all(len(r["zhuyin"]) <= 2 for r in rads.values()))

    def test_pinyin_is_parallel_to_zhuyin(self):
        rads = {r["number"]: r for r in json.loads((OUT / "radicals.json").read_text(encoding="utf-8"))}
        for r in rads.values():
            self.assertEqual(len(r["pinyin"]), len(r["zhuyin"]), r["char"])
            for z, p in zip(r["zhuyin"], r["pinyin"]):
                self.assertEqual(pinyin_to_zhuyin(p), z.replace("˙", "") + ("˙" if "˙" in z else ""))
        for n, py in {75: "mù", 85: "shuǐ", 38: "nǚ", 10: "rén", 60: "chī"}.items():
            self.assertEqual(rads[n]["pinyin"][0], py)

    def test_variants(self):
        rads = {r["char"]: r for r in json.loads((OUT / "radicals.json").read_text(encoding="utf-8"))}
        self.assertEqual(rads["水"]["variants"], ["氵"])
        self.assertEqual(rads["邑"]["variants"], ["阝"])
        self.assertEqual(rads["阜"]["variants"], ["阝"])
        self.assertNotIn("variants", rads["木"])


class ShapeLabelTests(unittest.TestCase):
    def test_stroke_names(self):
        self.assertEqual(stroke_name("㇆"), ("橫折鉤", "horizontal-turn-hook"))
        self.assertEqual(stroke_name("㇔"), ("點", "dot"))
        self.assertIsNone(stroke_name("木"))

    def test_describe(self):
        same = lambda p: p
        self.assertEqual(describe("d", ["亠", "口"], same), "亠 over 口")
        self.assertEqual(describe("a", ["彳", "亍"], same), "彳 beside 亍")
        self.assertEqual(describe("w", ["臼", "同"], same), "臼 with 同 inside")
        self.assertEqual(describe("ra", ["㇑"], same), "two ㇑ side by side")
        self.assertEqual(describe("refh", ["冫"], same), "冫 mirrored left to right")

    def test_generated_labels(self):
        rows = {}
        for line in (OUT / "shapes.tsv").read_text(encoding="utf-8").splitlines():
            key, name, desc = line.split("\t")
            rows[key] = (name, desc)
        decomp = dict(l.split(":", 1) for l in (OUT / "decomp.txt").read_text(encoding="utf-8").splitlines())
        numbered = [k for k in decomp if k.isdigit()]
        self.assertTrue(all(k in rows for k in numbered), "every numbered shape has a label")
        # Named after the common character they are found in, and where.
        self.assertEqual(rows["38462"], ("愛字頭 · top of 愛", "⺤ over (冖 over 心)"))
        self.assertEqual(rows["99846"], ("興去下部 · 興 without its bottom", "臼 with 同 inside"))
        self.assertEqual(rows["37887"][0], "寒字底 · bottom of 寒")
        # Hand-written names win over position names, and feed other descriptions.
        self.assertEqual(rows["37244"], ("言去頭 · 言 without its top", "二 over 口"))
        self.assertEqual(rows["37236"][0], "臥的變形 · form of 臥, to lie down / look down")
        self.assertEqual(rows["37581"][1], "幺 with 左右兩點 inside")
        self.assertEqual(rows["10001"][1], "two ㇑ (vertical) side by side")
        self.assertEqual(rows["㇆"][0], "橫折鉤 · horizontal-turn-hook stroke")

    def test_corrected_records(self):
        decomp = dict(l.split(":", 1) for l in (OUT / "decomp.txt").read_text(encoding="utf-8").splitlines())
        # 鄉 is 乡 + 皀 + 阝; cjk-decomp has it as 乡 + 郎.
        for ch in "鄉郷鄕":
            self.assertEqual(decomp[ch], "a(乡,皀,阝)", ch)
        # Squeezed 皀 and 良 go by their characters, not by a number.
        self.assertEqual(decomp["即"], "a(皀,卩)")
        self.assertEqual(decomp["既"], "a(皀,旡)")
        self.assertEqual(decomp["卿"], "w(卯,皀)")
        self.assertEqual(decomp["郎"], "a(良,阝)")
        self.assertEqual(decomp["朗"], "a(良,月)")
        self.assertEqual(decomp["飠"], "d(人,良)")
        for key, value in decomp.items():
            self.assertFalse({"37084", "37105"} & set(re.findall(r"\d+", value)), key)
        gloss = {l.split("\t")[0]: l.split("\t")[3]
                 for l in (OUT / "chars.tsv").read_text(encoding="utf-8").splitlines()}
        self.assertIn("食", gloss["皀"])

    def test_shape_forms_table(self):
        decomp = dict(l.split(":", 1) for l in (OUT / "decomp.txt").read_text(encoding="utf-8").splitlines())
        rows = load_forms()
        keys = [k for k, _, _ in rows]
        self.assertEqual(len(keys), len(set(keys)), "no duplicate keys")
        for key, zh, en in rows:
            self.assertIn(key, decomp, key)
            self.assertTrue(zh and en and len(zh) <= 8 and len(en) <= 40, key)
            self.assertNotIn(" of the ", en, f"{key}: name the shape, not where it sits")


if __name__ == "__main__":
    unittest.main(verbosity=1)
