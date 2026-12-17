import Foundation

/// Zhuyin (bopomofo) spelling and answer checking.
enum Zhuyin {
    static let initials: [String] = [
        "ㄅ", "ㄆ", "ㄇ", "ㄈ", "ㄉ", "ㄊ", "ㄋ", "ㄌ", "ㄍ", "ㄎ", "ㄏ",
        "ㄐ", "ㄑ", "ㄒ", "ㄓ", "ㄔ", "ㄕ", "ㄖ", "ㄗ", "ㄘ", "ㄙ",
    ]
    static let medials: [String] = ["ㄧ", "ㄨ", "ㄩ"]
    static let finals: [String] = [
        "ㄚ", "ㄛ", "ㄜ", "ㄝ", "ㄞ", "ㄟ", "ㄠ", "ㄡ", "ㄢ", "ㄣ", "ㄤ", "ㄥ", "ㄦ",
    ]
    /// First tone is written with no mark; ˉ is offered on the keypad and dropped.
    static let tones: [String] = ["ˉ", "ˊ", "ˇ", "ˋ", "˙"]

    static let toneMarks: Set<Character> = ["ˉ", "ˊ", "ˇ", "ˋ", "˙"]

    /// Canonical form for comparison: no first-tone mark, neutral-tone dot last,
    /// no spaces. Taiwan writes the dot first (˙ㄉㄜ); both spellings compare equal.
    static func normalize(_ s: String) -> String {
        var body = ""
        var neutral = false
        for ch in s where !ch.isWhitespace {
            switch ch {
            case "ˉ": continue
            case "˙", "·": neutral = true
            default: body.append(ch)
            }
        }
        return neutral ? body + "˙" : body
    }

    /// How a reading is shown to a learner: neutral-tone dot first, Taiwan style.
    static func display(_ s: String) -> String {
        let n = normalize(s)
        guard n.hasSuffix("˙") else { return n }
        return "˙" + n.dropLast()
    }

    static func matches(_ input: String, any answers: [String]) -> Bool {
        let given = normalize(input)
        guard !given.isEmpty else { return false }
        return answers.contains { normalize($0) == given }
    }
}
