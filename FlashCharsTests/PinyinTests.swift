import Testing
@testable import FlashChars

struct PinyinTests {
    @Test func toneMarks() {
        #expect(Pinyin.matches("mù", answer: "mù"))
        #expect(Pinyin.matches("MÙ", answer: "mù"))
        #expect(Pinyin.matches("shuǐ", answer: "shuǐ"))
        #expect(!Pinyin.matches("shuí", answer: "shuǐ"))
    }

    @Test func toneNumbers() {
        #expect(Pinyin.matches("mu4", answer: "mù"))
        #expect(Pinyin.matches("shui3", answer: "shuǐ"))
        #expect(Pinyin.matches(" Mu4 ", answer: "mù"))
    }

    @Test func wrongToneIsRejected() {
        #expect(!Pinyin.matches("mu3", answer: "mù"))
        #expect(!Pinyin.matches("mǔ", answer: "mù"))
        #expect(!Pinyin.matches("mu", answer: "mù"))       // no mark reads as first or neutral, not fourth
        #expect(!Pinyin.matches("mu1", answer: "mù"))
        #expect(!Pinyin.matches("mu6", answer: "mù"))
        #expect(!Pinyin.matches("mi4", answer: "mù"))
    }

    @Test func vAndUmlaut() {
        for spelling in ["lü4", "lv4", "lǜ", "LÜ4", "lu:4"] {
            #expect(Pinyin.matches(spelling, answer: "lǜ"), "\(spelling)")
        }
        #expect(Pinyin.matches("nv3", answer: "nǚ"))
        #expect(Pinyin.matches("nü3", answer: "nǚ"))
        #expect(!Pinyin.matches("nu3", answer: "nǚ"))
        #expect(!Pinyin.matches("nv4", answer: "nǚ"))
    }

    @Test func firstToneMayBeBare() {
        #expect(Pinyin.matches("yi", answer: "yī"))
        #expect(Pinyin.matches("yi1", answer: "yī"))
        #expect(Pinyin.matches("yī", answer: "yī"))
        #expect(Pinyin.matches("shan", answer: "shān"))
        #expect(!Pinyin.matches("yi2", answer: "yī"))
    }

    @Test func neutralTone() {
        #expect(Pinyin.matches("ma", answer: "ma"))
        #expect(Pinyin.matches("ma5", answer: "ma"))
        #expect(Pinyin.matches("ma0", answer: "ma"))
        #expect(!Pinyin.matches("ma4", answer: "ma"))
        #expect(!Pinyin.matches("mā", answer: "ma"))
    }

    @Test func garbageIsRejected() {
        #expect(!Pinyin.matches("", answer: "mù"))
        #expect(!Pinyin.matches("4", answer: "mù"))
        #expect(!Pinyin.matches("mu4!", answer: "mù"))
        #expect(!Pinyin.matches("木", answer: "mù"))
    }

    @Test func anyOfSeveralReadings() {
        #expect(Pinyin.matches("qian3", any: ["kǎn", "qiǎn"]))
        #expect(Pinyin.matches("kan3", any: ["kǎn", "qiǎn"]))
        #expect(!Pinyin.matches("kan4", any: ["kǎn", "qiǎn"]))
    }

    @Test func everyRadicalAcceptsItsOwnReadingInEachSpelling() {
        #expect(RadicalStore.all.count == 214)
        for r in RadicalStore.all {
            #expect(r.pinyin.count == r.zhuyin.count, "\(r.char)")
            for p in r.pinyin {
                #expect(Pinyin.matches(p, any: r.pinyin), "\(r.char) \(p)")
            }
        }
        let 木 = RadicalStore.radical(number: 75)!
        #expect(木.pinyin == ["mù"])
    }
}
