#!/usr/bin/env python3
"""Tests for the pinyin -> zhuyin converter and the generated radical list.

    python3 scripts/test_build_data.py
"""
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_data import OUT, pinyin_to_zhuyin  # noqa: E402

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

    def test_garbage(self):
        self.assertIsNone(pinyin_to_zhuyin("xyz"))
        self.assertIsNone(pinyin_to_zhuyin("q1"))


class GeneratedDataTests(unittest.TestCase):
    def test_radicals(self):
        rads = json.loads((OUT / "radicals.json").read_text(encoding="utf-8"))
        self.assertEqual([r["number"] for r in rads], list(range(1, 215)))
        by = {r["number"]: r for r in rads}
        for n, ch, z in [(75, "木", "ㄇㄨˋ"), (168, "長", "ㄔㄤˊ"), (53, "广", "ㄧㄢˇ"),
                         (27, "厂", "ㄏㄢˇ"), (85, "水", "ㄕㄨㄟˇ"), (9, "人", "ㄖㄣˊ")]:
            self.assertEqual(by[n]["char"], ch)
            self.assertEqual(by[n]["zhuyin"][0], z)


if __name__ == "__main__":
    unittest.main(verbosity=1)
