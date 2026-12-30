import Foundation

struct CharInfo: Sendable, Hashable {
    let zhuyin: [String]
    /// Kangxi radical number, and strokes beyond it (0 means this is a radical form).
    let radical: Int?
    let residualStrokes: Int?
    let gloss: String
}

/// A label for a shape Unicode does not encode, or for a CJK stroke.
struct ShapeLabel: Sendable, Hashable {
    /// "愛字頭 · top of 愛": named after a common character it is found in.
    let name: String
    /// "⺤ over (冖 over 心)": what it is made of.
    let description: String
}

struct Decomposition: Sendable, Hashable {
    let kind: String
    let parts: [String]
}

/// Readings, glosses and the cjk-decomp graphical decomposition table.
final class CharacterDatabase: Sendable {
    let info: [String: CharInfo]
    let decomp: [String: Decomposition]
    let shapes: [String: ShapeLabel]

    init(info: [String: CharInfo], decomp: [String: Decomposition], shapes: [String: ShapeLabel] = [:]) {
        self.info = info
        self.decomp = decomp
        self.shapes = shapes
    }

    static func load(bundle: Bundle = .main) -> CharacterDatabase {
        CharacterDatabase(info: loadInfo(bundle.url(forResource: "chars", withExtension: "tsv")),
                          decomp: loadDecomp(bundle.url(forResource: "decomp", withExtension: "txt")),
                          shapes: loadShapes(bundle.url(forResource: "shapes", withExtension: "tsv")))
    }

    static func loadShapes(_ url: URL?) -> [String: ShapeLabel] {
        guard let url, let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        var out: [String: ShapeLabel] = [:]
        out.reserveCapacity(11_000)
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let f = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard f.count == 3 else { continue }
            out[String(f[0])] = ShapeLabel(name: String(f[1]), description: String(f[2]))
        }
        return out
    }

    static func loadInfo(_ url: URL?) -> [String: CharInfo] {
        guard let url, let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        var out: [String: CharInfo] = [:]
        out.reserveCapacity(46_000)
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let f = line.split(separator: "\t", maxSplits: 3, omittingEmptySubsequences: false)
            guard f.count == 4 else { continue }
            let rs = f[2].split(separator: ".")
            // A compatibility ideograph (U+F900 block) is the same Swift key as its
            // unified form; its row has no reading and must not replace the real one.
            if f[1].isEmpty, out[String(f[0])]?.zhuyin.isEmpty == false { continue }
            out[String(f[0])] = CharInfo(
                zhuyin: f[1].split(separator: " ").map(String.init),
                radical: rs.first.flatMap { Int($0) },
                residualStrokes: rs.count > 1 ? Int(rs[1]) : nil,
                gloss: String(f[3]))
        }
        return out
    }

    static func parseRecord(_ value: Substring) -> Decomposition? {
        guard let open = value.firstIndex(of: "("), value.last == ")" else { return nil }
        let kind = String(value[..<open])
        let inner = value[value.index(after: open)..<value.index(before: value.endIndex)]
        let parts = inner.isEmpty ? [] : inner.split(separator: ",").map(String.init)
        return Decomposition(kind: kind, parts: parts)
    }

    static func loadDecomp(_ url: URL?) -> [String: Decomposition] {
        guard let url, let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        var out: [String: Decomposition] = [:]
        out.reserveCapacity(86_000)
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let colon = line.firstIndex(of: ":") else { continue }
            if let d = parseRecord(line[line.index(after: colon)...]) {
                out[String(line[..<colon])] = d
            }
        }
        return out
    }
}

/// A node in a character's breakdown. `glyph` is nil for a shape the data
/// names but Unicode does not encode; such a node always shows its parts.
struct ComponentNode: Identifiable, Hashable, Sendable {
    let id: String
    let glyph: String?
    let layout: String?
    let info: CharInfo?
    /// Set when this component is one of the 214 radicals or a form of one (氵, 扌).
    let radical: Radical?
    /// What to call a shape Unicode lacks, or a stroke.
    var shape: ShapeLabel? = nil
    /// Set on the component that is the Kangxi radical of the character being broken down.
    var isIndexRadical = false
    var children: [ComponentNode]?
}

enum Decomposer {
    static let maxDepth = 8

    /// True for anything worth breaking down: CJK ideographs, radicals and strokes.
    static func isHan(_ c: Character) -> Bool {
        c.unicodeScalars.contains { s in
            s.properties.isIdeographic || s.properties.isRadical
                || (0x2E80...0x2FDF).contains(s.value) || (0x31C0...0x31EF).contains(s.value)
        }
    }

    /// cjk-decomp names shapes Unicode lacks with five-digit numbers. Not
    /// `Character.isNumber`: that is true for 一, 二, 三 and other CJK numerals.
    static func isUnencodedID(_ key: String) -> Bool {
        !key.isEmpty && key.allSatisfy { $0.isASCII && $0.isNumber }
    }

    static func isStroke(_ s: String) -> Bool {
        s.unicodeScalars.count == 1 && (0x31C0...0x31EF).contains(s.unicodeScalars.first!.value)
    }

    static func layoutName(_ kind: String) -> String? {
        let k = kind.split(separator: "/").first.map(String.init) ?? kind
        switch true {
        case k == "c": return nil
        case k == "a": return "side by side"
        case k == "d": return "top to bottom"
        case k == "ba": return "one between the other"
        case k == "lock": return "interlocked"
        case k.hasPrefix("m"): return "a variant shape"
        case k.hasPrefix("w"): return "one inside the other"
        case k.hasPrefix("s"): return "one surrounding the other"
        case k.hasPrefix("r"): return "repeated or mirrored"
        default: return nil
        }
    }

    static func radicalForm(_ glyph: String, info: CharInfo?) -> Radical? {
        if let r = RadicalStore.all.first(where: { $0.char == glyph }) { return r }
        if let info, info.residualStrokes == 0, let n = info.radical { return RadicalStore.radical(number: n) }
        return nil
    }

    /// Breaks one character down. The root always shows its parts; below the
    /// root, radicals and strokes are leaves, so 木 inside 林 is not split into 十 and 八.
    static func breakdown(_ char: String, in db: CharacterDatabase) -> ComponentNode {
        var root = build(key: char, path: "0", depth: 0, db: db)
        if let n = db.info[char]?.radical {
            markIndexRadical(&root, number: n, isRoot: true)
        }
        return root
    }

    /// The radical 阝 stands for as part `index` of a character: 阜 (mound, 170) on the
    /// left, as in 陽, but 邑 (village, 163) on the right, as in 鄉. Nil for any other part.
    static func earRadical(_ part: String, index: Int) -> String? {
        part == "阝" ? (index == 0 ? "阜" : "邑") : nil
    }

    /// `standsFor` is the character whose reading and radical a squeezed form takes.
    private static func build(key: String, path: String, depth: Int, db: CharacterDatabase,
                              standsFor: String? = nil) -> ComponentNode {
        let unencoded = isUnencodedID(key)
        let glyph = unencoded ? nil : key
        let info = (standsFor ?? glyph).flatMap { db.info[$0] }
        let radical = (standsFor ?? glyph).flatMap { radicalForm($0, info: info) }
        // A character the fonts lack is pictured from its parts, so it always needs them.
        let drawable = glyph.map { GlyphCropper.canDraw($0) } ?? false
        let d = db.decomp[key]
        var children: [ComponentNode]?
        let stop = drawable && depth > 0 && (radical != nil || isStroke(key))
        if let d, !d.parts.isEmpty, depth < maxDepth, !stop {
            // A one-part "equivalent to" record (一 = ㇐) says nothing new below the root.
            let trivial = drawable && d.parts.count == 1 && d.kind.hasPrefix("m") && depth > 0
            if !trivial {
                children = expandRepeats(d).enumerated().map { i, part in
                    build(key: part, path: "\(path).\(i)", depth: depth + 1, db: db,
                          standsFor: d.parts.count > 1 ? earRadical(part, index: i) : nil)
                }
                // An intermediate with no record of its own is a dead end; drop it.
                .filter { $0.glyph != nil || $0.children?.isEmpty == false }
                if children?.isEmpty == true { children = nil }
            }
        }
        return ComponentNode(id: path, glyph: glyph, layout: d.flatMap { layoutName($0.kind) },
                             info: info, radical: radical, shape: db.shapes[key], children: children)
    }

    /// "ra(木)" means 木 repeated across: show both copies, as 林 has two trees.
    /// Reflections and rotations (refh, rot) stay a single part.
    static func expandRepeats(_ d: Decomposition) -> [String] {
        let k = d.kind.split(separator: "/").first.map(String.init) ?? d.kind
        guard d.parts.count == 1, k.hasPrefix("r"), !k.hasPrefix("ref"), !k.hasPrefix("rot") else {
            return d.parts
        }
        let copies = k.first(where: \.isNumber).flatMap { $0.wholeNumberValue } ?? 2
        return Array(repeating: d.parts[0], count: copies)
    }

    /// Marks the first component, searching breadth-first, that is the given radical.
    private static func markIndexRadical(_ node: inout ComponentNode, number: Int, isRoot: Bool) {
        guard var kids = node.children else { return }
        for i in kids.indices where kids[i].radical?.number == number {
            kids[i].isIndexRadical = true
            node.children = kids
            return
        }
        for i in kids.indices {
            markIndexRadical(&kids[i], number: number, isRoot: false)
            if containsMark(kids[i]) { node.children = kids; return }
        }
    }

    private static func containsMark(_ n: ComponentNode) -> Bool {
        n.isIndexRadical || (n.children ?? []).contains(where: containsMark)
    }

    /// The characters in a pasted or typed string that can be broken down.
    static func characters(in text: String) -> [String] {
        var seen = Set<String>()
        return text.filter(isHan).map(String.init).filter { seen.insert($0).inserted }
    }
}
