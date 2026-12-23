import Testing
@testable import FlashChars

struct ZhuyinTests {
    @Test func firstToneMarkIsOptional() {
        #expect(Zhuyin.matches("ㄕㄢ", any: ["ㄕㄢ"]))
        #expect(Zhuyin.matches("ㄕㄢˉ", any: ["ㄕㄢ"]))
    }

    @Test func neutralDotEitherSide() {
        #expect(Zhuyin.matches("˙ㄉㄜ", any: ["ㄉㄜ˙"]))
        #expect(Zhuyin.matches("ㄉㄜ˙", any: ["ㄉㄜ˙"]))
        #expect(Zhuyin.display("ㄉㄜ˙") == "˙ㄉㄜ")
    }

    @Test func wrongToneIsWrong() {
        #expect(!Zhuyin.matches("ㄇㄨˇ", any: ["ㄇㄨˋ"]))
        #expect(!Zhuyin.matches("", any: ["ㄇㄨˋ"]))
        #expect(!Zhuyin.matches("ˉ", any: ["ㄇㄨˋ"]))
    }

    @Test func anyAcceptedReadingCounts() {
        let 長 = RadicalStore.radical(number: 168)!
        #expect(長.primaryReading == "ㄔㄤˊ")
        #expect(Zhuyin.matches("ㄓㄤˇ", any: 長.zhuyin))
    }
}

struct RadicalDataTests {
    @Test func all214Load() {
        #expect(RadicalStore.all.count == 214)
        #expect(RadicalStore.all.map(\.number) == Array(1...214))
    }

    @Test func everyAnswerIsWellFormedZhuyin() {
        let allowed = Set((Zhuyin.initials + Zhuyin.medials + Zhuyin.finals + ["ㄫ", "ˊ", "ˇ", "ˋ", "˙"]).joined())
        for r in RadicalStore.all {
            #expect(!r.zhuyin.isEmpty, "radical \(r.number)")
            for z in r.zhuyin {
                #expect(z.allSatisfy(allowed.contains), "radical \(r.number) \(r.char): \(z)")
            }
        }
    }

    @Test(arguments: [
        (1, "一", "ㄧ"), (9, "人", "ㄖㄣˊ"), (27, "厂", "ㄏㄢˇ"), (53, "广", "ㄧㄢˇ"),
        (61, "心", "ㄒㄧㄣ"), (75, "木", "ㄇㄨˋ"), (85, "水", "ㄕㄨㄟˇ"), (140, "艸", "ㄘㄠˇ"),
        (149, "言", "ㄧㄢˊ"), (162, "辵", "ㄔㄨㄛˋ"), (195, "魚", "ㄩˊ"), (214, "龠", "ㄩㄝˋ"),
        (10, "儿", "ㄖㄣˊ"), (60, "彳", "ㄔ"), (104, "疒", "ㄔㄨㄤˊ"), (142, "虫", "ㄏㄨㄟˇ"),
        (143, "血", "ㄒㄧㄝˇ"),
    ])
    func knownRadicals(number: Int, char: String, reading: String) {
        let r = RadicalStore.radical(number: number)!
        #expect(r.char == char)
        #expect(r.primaryReading == reading)
    }

    @Test func traditionalForms() {
        // The drill is in traditional characters: these must not be simplified forms.
        #expect(RadicalStore.radical(number: 147)?.char == "見")
        #expect(RadicalStore.radical(number: 154)?.char == "貝")
        #expect(RadicalStore.radical(number: 196)?.char == "鳥")
    }
}

@Suite struct ZhuyinKeyboardTests {
    @Test func everySymbolHasExactlyOneKey() {
        let all = Zhuyin.initials + Zhuyin.medials + Zhuyin.finals + Zhuyin.tones
        let mapped = Array(Zhuyin.standardKeyboard.values)
        #expect(Set(mapped) == Set(all))
        #expect(mapped.count == all.count)
    }

    @Test func typingMuFourthTone() {
        let typed = "aj4".compactMap { Zhuyin.standardKeyboard[$0] }.joined()
        #expect(typed == "ㄇㄨˋ")
    }
}

/// The on-screen keypad follows the system Zhuyin keyboard's standard (大千) layout.
@Suite struct ZhuyinStandardRowsTests {
    @Test func rowsMatchTheSystemKeyboard() {
        #expect(Zhuyin.standardRows == [
            ["ㄅ", "ㄉ", "ˇ", "ˋ", "ㄓ", "ˊ", "˙", "ㄚ", "ㄞ", "ㄢ", "ㄦ"],
            ["ㄆ", "ㄊ", "ㄍ", "ㄐ", "ㄔ", "ㄗ", "ㄧ", "ㄛ", "ㄟ", "ㄣ"],
            ["ㄇ", "ㄋ", "ㄎ", "ㄑ", "ㄕ", "ㄘ", "ㄨ", "ㄜ", "ㄠ", "ㄤ"],
            ["ㄈ", "ㄌ", "ㄏ", "ㄒ", "ㄖ", "ㄙ", "ㄩ", "ㄝ", "ㄡ", "ㄥ"],
        ])
    }

    @Test func everySymbolAndToneAppearsOnce() {
        let keys = Zhuyin.standardRows.flatMap { $0 } + ["ˉ"]
        let all = Zhuyin.initials + Zhuyin.medials + Zhuyin.finals + Zhuyin.tones
        #expect(keys.count == all.count)
        #expect(Set(keys) == Set(all))
    }
}
