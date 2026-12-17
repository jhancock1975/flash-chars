import Foundation

struct Radical: Codable, Hashable, Identifiable, Sendable {
    let number: Int
    let char: String
    /// Accepted readings; the first is the radical's name in Taiwan usage.
    let zhuyin: [String]
    let meaning: String

    var id: Int { number }
    var primaryReading: String { zhuyin.first ?? "" }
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
