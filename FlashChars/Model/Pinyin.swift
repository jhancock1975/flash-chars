import Foundation

/// Pinyin answer checking. A learner may write tone marks (mù), tone numbers
/// (mu4), v or ü for ü, in any case. A syllable with neither mark nor number
/// reads as first tone or neutral; a wrong tone is never accepted.
enum Pinyin {
    struct Syllable: Equatable {
        /// Lowercase letters, ü composed, no tone marks or digits.
        let base: String
        /// 1...4, 5 for neutral, nil when the learner wrote no tone at all.
        let tone: Int?
    }

    private static let toneMarks: [Unicode.Scalar: Int] = [
        "\u{0304}": 1, "\u{0301}": 2, "\u{030C}": 3, "\u{0300}": 4,
    ]

    static func parse(_ text: String) -> Syllable? {
        var tone: Int?
        var letters = String.UnicodeScalarView()
        // Decompose so ǚ becomes u + diaeresis + caron, then lift the tone mark off.
        let decomposed = text.lowercased()
            .replacingOccurrences(of: "u:", with: "ü")
            .decomposedStringWithCanonicalMapping
        for ch in decomposed.unicodeScalars where !ch.properties.isWhitespace && ch != "'" && ch != "\u{2019}" {
            if let t = toneMarks[ch] {
                guard tone == nil else { return nil }
                tone = t
            } else if ch.isASCII, let d = Int(String(ch)) {
                guard tone == nil, (0...5).contains(d) else { return nil }
                tone = d == 0 ? 5 : d
            } else {
                letters.append(ch)
            }
        }
        // Marks can follow a letter as separate scalars; recompose before checking.
        let base = String(letters).precomposedStringWithCanonicalMapping.replacingOccurrences(of: "v", with: "ü")
        guard !base.isEmpty, base.allSatisfy({ $0.isLetter }) else { return nil }
        return Syllable(base: base, tone: tone)
    }

    /// True when `input` spells `answer` (a tone-marked syllable such as "mù"; no mark means neutral tone).
    static func matches(_ input: String, answer: String) -> Bool {
        guard let given = parse(input), let want = parse(answer) else { return false }
        guard given.base == want.base else { return false }
        let wanted = want.tone ?? 5
        guard let tone = given.tone else { return wanted == 1 || wanted == 5 }
        return tone == wanted
    }

    static func matches(_ input: String, any answers: [String]) -> Bool {
        answers.contains { matches(input, answer: $0) }
    }
}
