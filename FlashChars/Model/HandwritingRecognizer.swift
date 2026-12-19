import CoreGraphics
import Vision

/// Reads a handwritten radical with Vision text recognition and judges the answer.
enum HandwritingRecognizer {
    /// Vision's best guesses for the text in `image`, most confident first.
    /// Synchronous: call it off the main thread.
    static func candidates(in image: PlatformImage, maxCandidates: Int = 10) -> [String] {
        guard let cg = image.cgImage else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hant"]
        request.usesLanguageCorrection = false
        do {
            try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
        } catch {
            return []
        }
        return (request.results ?? []).flatMap { $0.topCandidates(maxCandidates).map(\.string) }
    }

    struct Verdict: Sendable {
        let correct: Bool
        /// The radical the drawing looks most like, for "That looks like 土".
        let guess: String?
    }

    /// Correct if the shape matcher ranks the target in its top 3, or Vision reads
    /// the target or a variant. The matcher goes first because it is fast.
    static func judge(_ image: PlatformImage, for radical: Radical) async -> Verdict {
        await Task.detached(priority: .userInitiated) {
            let matcher = await GlyphMatcher.shared()
            let ranked = image.cgImage.map { matcher.rank($0) } ?? []
            let guess = ranked.first.flatMap { r in RadicalStore.radical(number: r.number)?.char }
            if ranked.prefix(3).contains(where: { $0.number == radical.number }) {
                return Verdict(correct: true, guess: radical.char)
            }
            if isCorrect(candidates(in: image), for: radical) {
                return Verdict(correct: true, guess: radical.char)
            }
            return Verdict(correct: false, guess: guess)
        }.value
    }

    static func candidatesAsync(in image: PlatformImage) async -> [String] {
        await Task.detached(priority: .userInitiated) { candidates(in: image) }.value
    }

    /// The forms of a radical that count as right: the character, its Kangxi
    /// Radicals block twin, and the variants the learner may write.
    static func accepted(for radical: Radical) -> [String] {
        var forms = [radical.char, kangxiForm(number: radical.number)] + radical.variants
        forms.removeAll { $0.isEmpty }
        return forms
    }

    /// U+2F00 + number - 1: the Kangxi Radicals block form of radical `number`.
    static func kangxiForm(number: Int) -> String {
        guard (1...214).contains(number), let s = Unicode.Scalar(0x2F00 + number - 1) else { return "" }
        return String(Character(s))
    }

    static func isCorrect(_ candidates: [String], for radical: Radical) -> Bool {
        let forms = accepted(for: radical)
        return candidates.contains { c in forms.contains { c.contains($0) } }
    }
}
