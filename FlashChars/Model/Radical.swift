import Foundation

struct Radical: Codable, Hashable, Identifiable, Sendable {
    let number: Int
    let char: String
    /// Accepted readings; the first is the radical's name in Taiwan usage.
    let zhuyin: [String]
    let meaning: String
    /// Tone-marked pinyin, parallel to `zhuyin`.
    let pinyin: [String]
    /// Other forms a learner may write for this radical (氵 for 水).
    let variants: [String]

    var id: Int { number }
    var primaryReading: String { zhuyin.first ?? "" }
    var primaryPinyin: String { pinyin.first ?? "" }

    /// The first sense of the gloss, without parentheticals, for a caption.
    var shortMeaning: String {
        var text = meaning
        while let open = text.firstIndex(of: "("), let close = text[open...].firstIndex(of: ")") {
            text.removeSubrange(open...close)
        }
        let first = text.split(separator: ";").first.map(String.init) ?? text
        return first.trimmingCharacters(in: .whitespaces)
    }

    init(number: Int, char: String, zhuyin: [String], meaning: String,
         pinyin: [String] = [], variants: [String] = []) {
        self.number = number
        self.char = char
        self.zhuyin = zhuyin
        self.meaning = meaning
        self.pinyin = pinyin
        self.variants = variants
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        number = try c.decode(Int.self, forKey: .number)
        char = try c.decode(String.self, forKey: .char)
        zhuyin = try c.decode([String].self, forKey: .zhuyin)
        meaning = try c.decode(String.self, forKey: .meaning)
        pinyin = try c.decodeIfPresent([String].self, forKey: .pinyin) ?? []
        variants = try c.decodeIfPresent([String].self, forKey: .variants) ?? []
    }
}

enum RadicalStore {
    static let all: [Radical] = {
        guard let url = Bundle.main.url(forResource: "radicals", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Radical].self, from: data)
        else { return [] }
        return list
    }()

    static func radical(number: Int) -> Radical? {
        all.first { $0.number == number }
    }
}
