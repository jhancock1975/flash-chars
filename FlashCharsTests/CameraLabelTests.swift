import CoreGraphics
import Foundation
import Testing
@testable import FlashChars

struct CameraLabelTests {
    static let labels = CameraLabels.load()
    static let db = CharacterDatabase.load()

    /// Correct Taiwan readings the Unihan-derived database does not list, as "字:ㄅㄛ".
    static let extraReadings: Set<String> = [
        "微:ㄨㄟˊ",  // Unihan lists wei only in the first tone; Taiwan says ㄨㄟˊ
        "椰:ㄧㄝˊ",  // 椰子 is ㄧㄝˊ ㄗ˙ in Taiwan
    ]

    private static func base(_ s: String) -> String {
        String(Zhuyin.normalize(s).filter { !Zhuyin.toneMarks.contains($0) })
    }

    @Test func everyModelClassHasARow() throws {
        let model = try SegmentationModel()
        let named = model.classNames.filter { $0 != "--" }
        #expect(named.count == 133)
        let missing = named.filter { Self.labels[$0] == nil }
        #expect(missing.isEmpty, "no label for \(missing)")
        let extra = Set(Self.labels.keys).subtracting(named)
        #expect(extra.isEmpty, "rows for no class: \(extra)")
    }

    @Test func charactersAndReadingsAreInTheDatabase() {
        var problems: [String] = []
        for l in Self.labels.values.sorted(by: { $0.english < $1.english }) {
            let chars = l.chinese.map(String.init)
            if chars.count != l.zhuyin.count {
                problems.append("\(l.english): \(chars.count) characters, \(l.zhuyin.count) syllables")
                continue
            }
            for (c, z) in zip(chars, l.zhuyin) {
                guard let info = Self.db.info[c] else { problems.append("\(l.english): \(c) not in database"); continue }
                let n = Zhuyin.normalize(z)
                let neutral = n.hasSuffix("˙")
                let ok = info.zhuyin.contains { r in
                    neutral ? Self.base(r) == Self.base(n) : Zhuyin.normalize(r) == n
                } || Self.extraReadings.contains("\(c):\(n)")
                if !ok { problems.append("\(l.english): \(c) \(z) not among \(info.zhuyin)") }
            }
        }
        #expect(problems.isEmpty, "\(problems.joined(separator: "\n"))")
    }

    @Test func chipsStayInsideAndApart() {
        let regions = (0..<6).map { i in
            LabelRegion(word: "詞\(i)", zhuyin: ["ㄘˊ"], english: "w\(i)", area: 0.1,
                        anchor: CGPoint(x: 0.5, y: 0.5), tint: i)
        }
        let bounds = CGSize(width: 390, height: 700)
        let rect = LabelLayout.contentRect(image: CGSize(width: 1080, height: 1920), in: bounds, fill: true)
        let spots = LabelLayout.place(regions, content: rect, bounds: bounds)
        let rects = regions.map { r -> CGRect in
            let s = LabelLayout.chipSize(r), p = spots[r.id]!
            return CGRect(x: p.x - s.width / 2, y: p.y - s.height / 2, width: s.width, height: s.height)
        }
        for (i, a) in rects.enumerated() {
            #expect(CGRect(origin: .zero, size: bounds).contains(a))
            for b in rects[(i + 1)...] { #expect(!a.intersects(b)) }
        }
    }

    @Test func fillCoversAndFitContains() {
        let c = CGSize(width: 400, height: 800)
        let img = CGSize(width: 1000, height: 500)
        let fill = LabelLayout.contentRect(image: img, in: c, fill: true)
        #expect(fill.height == 800 && fill.width == 1600 && fill.minX == -600)
        let fit = LabelLayout.contentRect(image: img, in: c, fill: false)
        #expect(fit.width == 400 && fit.height == 200 && fit.minY == 300)
    }

    /// Set CAMERA_TEST_IMAGE (and CAMERA_TEST_EXPECT, comma separated model class names) to run the
    /// whole pipeline on a photo. Run through TEST_RUNNER_CAMERA_TEST_IMAGE with xcodebuild.
    @Test func segmentsAPhoto() throws {
        guard let path = ProcessInfo.processInfo.environment["CAMERA_TEST_IMAGE"],
              let image = CameraModel.upright(try #require(.init(contentsOfFile: path))) else { return }
        let model = try SegmentationModel()
        let start = Date()
        let a = try model.segment(image)
        let first = Date().timeIntervalSince(start)
        let t0 = Date()
        for _ in 0..<5 { _ = try model.segment(image) }
        let each = Date().timeIntervalSince(t0) / 5
        let summary = a.regions.map { "\($0.english)=\(Int($0.area * 100))%@\(String(format: "%.2f,%.2f", $0.anchor.x, $0.anchor.y))" }
        print("CAMERA \(path): \(summary.joined(separator: " ")) first=\(Int(first * 1000))ms each=\(Int(each * 1000))ms")
        #expect(!a.regions.isEmpty)
        #expect(a.overlay != nil)
        if let want = ProcessInfo.processInfo.environment["CAMERA_TEST_EXPECT"] {
            let have = Set(a.regions.map(\.english))
            for w in want.split(separator: ",") { #expect(have.contains(String(w)), "expected \(w) in \(have)") }
        }
    }
}
