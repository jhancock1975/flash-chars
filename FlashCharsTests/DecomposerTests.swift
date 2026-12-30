import Testing
@testable import FlashChars

struct DecomposerTests {
    static let db = CharacterDatabase.load()

    @Test func dataLoads() {
        #expect(Self.db.info.count > 40_000)
        #expect(Self.db.decomp.count > 80_000)
        #expect(Self.db.shapes.count > 10_000)
    }

    @Test func unencodedShapesAreNamed() {
        // 愛 = (⺤ over 冖 over 心) over 夂; the top has no Unicode character.
        let 愛 = Decomposer.breakdown("愛", in: Self.db)
        let top = try! #require(愛.children?.first)
        #expect(top.glyph == nil)
        #expect(top.shape?.name == "愛字頭 · top of 愛")
        #expect(top.shape?.description == "⺤ over (冖 over 心)")
    }

    @Test func 鄉HoldsTheFoodVessel() {
        let 鄉 = Decomposer.breakdown("鄉", in: Self.db)
        #expect(鄉.children?.map(\.glyph) == ["乡", "皀", "阝"])
        #expect(鄉.children?[1].info?.gloss.contains("食") == true)
        #expect(鄉.children?[2].isIndexRadical == true)
        #expect(鄉.children?[2].radical?.char == "邑")
        #expect(鄉.children?[2].info?.zhuyin.first == "ㄧˋ")
        let 陽 = Decomposer.breakdown("陽", in: Self.db)
        #expect(陽.children?.first?.radical?.char == "阜")
        #expect(陽.children?.first?.isIndexRadical == true)
        #expect(Decomposer.breakdown("即", in: Self.db).children?.first?.glyph == "皀")
        #expect(Decomposer.breakdown("郎", in: Self.db).children?.first?.glyph == "良")
    }

    @Test func strokesAreNamed() {
        #expect(Self.db.shapes["㇆"]?.name == "橫折鉤 · horizontal-turn-hook stroke")
    }

    @Test func parsesRecords() {
        #expect(CharacterDatabase.parseRecord("a(言,吾)") == Decomposition(kind: "a", parts: ["言", "吾"]))
        #expect(CharacterDatabase.parseRecord("sl/s(99707,龱)") == Decomposition(kind: "sl/s", parts: ["99707", "龱"]))
        #expect(CharacterDatabase.parseRecord("c()") == Decomposition(kind: "c", parts: []))
    }

    @Test func 語IsSpeechPlus吾() {
        let n = Decomposer.breakdown("語", in: Self.db)
        #expect(n.children?.map(\.glyph) == ["言", "吾"])
        #expect(n.layout == "side by side")
        #expect(n.children?[0].isIndexRadical == true)
        #expect(n.children?[0].radical?.number == 149)
        #expect(n.info?.zhuyin.first == "ㄩˇ")
    }

    @Test func radicalsAreLeavesBelowTheRoot() {
        let 林 = Decomposer.breakdown("林", in: Self.db)
        #expect(林.children?.map(\.glyph) == ["木", "木"])
        #expect(林.children?.allSatisfy { $0.children == nil } == true)
        // At the root, a radical itself still shows its parts.
        #expect(Decomposer.breakdown("木", in: Self.db).children != nil)
    }

    @Test(arguments: ["一", "二", "三", "十", "八", "九"])
    func cjkNumeralsAreRealCharacters(_ ch: String) {
        #expect(!Decomposer.isUnencodedID(ch))
        let n = Decomposer.breakdown(ch, in: Self.db)
        #expect(n.glyph == ch)
        #expect(n.info != nil)
    }

    @Test func unencodedIDs() {
        #expect(Decomposer.isUnencodedID("47951"))
        #expect(!Decomposer.isUnencodedID(""))
    }

    @Test func repeatsAreExpanded() {
        #expect(Decomposer.expandRepeats(Decomposition(kind: "ra", parts: ["木"])) == ["木", "木"])
        #expect(Decomposer.expandRepeats(Decomposition(kind: "r3tr", parts: ["木"])) == ["木", "木", "木"])
        #expect(Decomposer.expandRepeats(Decomposition(kind: "refh", parts: ["木"])) == ["木"])
        #expect(Decomposer.breakdown("森", in: Self.db).children?.compactMap(\.glyph).filter { $0 == "木" }.count == 3)
    }

    @Test func radicalVariantFormsAreRecognised() {
        let 河 = Decomposer.breakdown("河", in: Self.db)
        let water = 河.children?.first
        #expect(water?.radical?.number == 85)
        #expect(water?.isIndexRadical == true)
    }

    @Test func unencodedShapesNeverShowANumberAndAlwaysExpand() {
        func check(_ n: ComponentNode) {
            if let g = n.glyph {
                let numeric = Decomposer.isUnencodedID(g)
                #expect(!numeric, "numeric glyph \(g)")
            }
            else { #expect(n.children?.isEmpty == false, "unencoded leaf at \(n.id)") }
            n.children?.forEach(check)
        }
        for ch in ["鬱", "龜", "樂", "靈", "聽", "齒", "邊", "學", "體", "讀"] {
            check(Decomposer.breakdown(ch, in: Self.db))
        }
    }

    @Test func extractsCharactersFromPastedText() {
        #expect(Decomposer.characters(in: "我愛 Taiwan 台灣！") == ["我", "愛", "台", "灣"])
        #expect(Decomposer.characters(in: "𠀋a𠀋") == ["𠀋"])          // Ext-B, surrogate pair
        #expect(Decomposer.characters(in: "hello 123").isEmpty)
        #expect(Decomposer.characters(in: "ㄅㄆㄇ").isEmpty)
    }
}
