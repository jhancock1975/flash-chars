import Foundation

/// What the segmentation model's classes are called in Taiwan Mandarin.
struct CameraLabel: Sendable, Hashable {
    /// The model's own class name, e.g. "wall (brick)".
    let english: String
    let chinese: String
    /// One syllable group per character, neutral tone dot last (see Zhuyin.display).
    let zhuyin: [String]

    /// "wall (brick)" -> "wall", "playingfield" -> "playing field".
    var shortEnglish: String {
        var s = english
        if let r = s.range(of: " (") { s = String(s[..<r.lowerBound]) }
        return s == "playingfield" ? "playing field" : s
    }
}

enum CameraLabels {
    /// Rows of english, chinese, zhuyin from camera-labels.tsv, keyed by the model's class name.
    static func parse(_ text: String) -> [String: CameraLabel] {
        var out: [String: CameraLabel] = [:]
        for line in text.split(separator: "\n") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f.count >= 3 else { continue }
            out[f[0]] = CameraLabel(english: f[0], chinese: f[1],
                                    zhuyin: f[2].split(separator: " ").map(String.init))
        }
        return out
    }

    static func load(bundle: Bundle = .main) -> [String: CameraLabel] {
        guard let url = bundle.url(forResource: "camera-labels", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        return parse(text)
    }
}
