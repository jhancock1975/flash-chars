import CoreGraphics
import CoreImage
import CoreML
import CoreVideo
import Foundation
import Vision

/// The model's answer for one image: a class index for each cell of a square grid
/// covering the whole image (the image is stretched to the model's input size).
struct SegmentationMask: Sendable {
    let side: Int
    let classes: [UInt8]
}

/// One word on screen: every model class that shares a Chinese word, merged.
struct LabelRegion: Identifiable, Sendable, Hashable {
    var id: String { word }
    let word: String
    let zhuyin: [String]
    let english: String
    /// Fraction of the image this word covers.
    let area: Double
    /// A point inside the region near its centre, in 0...1 image coordinates.
    let anchor: CGPoint
    /// Index for the tint colour.
    let tint: Int
}

struct Analysis: @unchecked Sendable {
    let regions: [LabelRegion]
    /// Tint image, one cell per mask cell, transparent where nothing is labelled.
    let overlay: CGImage?
    /// Size of the picture that was analysed, for aspect-fill and aspect-fit geometry.
    let imageSize: CGSize
    /// The analysed picture; set for stills and for a frozen frame.
    var picture: CGImage?
}

/// DETR-ResNet50 semantic segmentation (Apple's Core ML conversion), run through Vision.
final class SegmentationModel: @unchecked Sendable {
    static let modelName = "DETRResnet50SemanticSegmentationF16P8"

    private let vision: VNCoreMLModel
    /// Class name for each model output value; "--" marks an unused index.
    let classNames: [String]
    private let labels: [String: CameraLabel]
    private let groupOfClass: [Int]
    private let groupWords: [CameraLabel]
    static let minimumArea = 0.02
    static let maximumLabels = 10

    init(modelURL: URL? = nil, labels: [String: CameraLabel] = CameraLabels.load()) throws {
        let config = MLModelConfiguration()
        config.computeUnits = .all
        guard let url = modelURL ?? Bundle.main.url(forResource: Self.modelName, withExtension: "mlmodelc") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let ml = try MLModel(contentsOf: url, configuration: config)
        vision = try VNCoreMLModel(for: ml)
        classNames = Self.classNames(of: ml)
        self.labels = labels
        // Classes that share a Chinese word (five kinds of wall) become one region.
        var words: [String] = []
        var group = [Int](repeating: -1, count: classNames.count)
        var reps: [CameraLabel] = []
        for (i, name) in classNames.enumerated() {
            guard let l = labels[name] else { continue }
            let g = words.firstIndex(of: l.chinese) ?? { words.append(l.chinese); reps.append(l); return words.count - 1 }()
            group[i] = g
        }
        groupOfClass = group
        groupWords = reps
    }

    static func classNames(of model: MLModel) -> [String] {
        guard let user = model.modelDescription.metadata[MLModelMetadataKey.creatorDefinedKey] as? [String: Any],
              let json = user["com.apple.coreml.model.preview.params"] as? String,
              let data = json.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let names = obj["labels"] as? [String] else { return [] }
        return names
    }

    func segment(_ cg: CGImage) throws -> Analysis {
        let handler = VNImageRequestHandler(cgImage: cg, orientation: .up)
        var a = try analyse(handler, size: CGSize(width: cg.width, height: cg.height))
        a.picture = cg
        return a
    }

    func segment(_ buffer: CVPixelBuffer) throws -> Analysis {
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up)
        return try analyse(handler, size: CGSize(width: CVPixelBufferGetWidth(buffer),
                                                 height: CVPixelBufferGetHeight(buffer)))
    }

    private func analyse(_ handler: VNImageRequestHandler, size: CGSize) throws -> Analysis {
        let request = VNCoreMLRequest(model: vision)
        request.imageCropAndScaleOption = .scaleFill
        try handler.perform([request])
        guard let obs = request.results?.first as? VNCoreMLFeatureValueObservation,
              let array = obs.featureValue.multiArrayValue else { throw CocoaError(.coderReadCorrupt) }
        return describe(Self.mask(from: array), size: size)
    }

    static func mask(from array: MLMultiArray) -> SegmentationMask {
        let rows = array.shape[array.shape.count - 2].intValue
        let cols = array.shape[array.shape.count - 1].intValue
        let rs = array.strides[array.strides.count - 2].intValue
        let cs = array.strides[array.strides.count - 1].intValue
        var out = [UInt8](repeating: 0, count: rows * cols)
        array.withUnsafeBufferPointer(ofType: Int32.self) { p in
            for y in 0..<rows {
                for x in 0..<cols { out[y * cols + x] = UInt8(clamping: p[y * rs + x * cs]) }
            }
        }
        return SegmentationMask(side: cols, classes: out)
    }

    /// Words, anchors and the tint image for a mask.
    func describe(_ mask: SegmentationMask, size: CGSize) -> Analysis {
        let n = mask.side
        let groups = groupWords.count
        var count = [Int](repeating: 0, count: groups)
        var sx = [Double](repeating: 0, count: groups)
        var sy = [Double](repeating: 0, count: groups)
        var perClass = [[Int]](repeating: [Int](repeating: 0, count: classNames.count), count: groups)
        for y in 0..<n {
            for x in 0..<n {
                let c = Int(mask.classes[y * n + x])
                guard c < groupOfClass.count, groupOfClass[c] >= 0 else { continue }
                let g = groupOfClass[c]
                count[g] += 1; sx[g] += Double(x); sy[g] += Double(y)
                perClass[g][c] += 1
            }
        }
        let total = Double(n * n)
        let keep = (0..<groups).filter { Double(count[$0]) / total >= Self.minimumArea }
            .sorted { count[$0] > count[$1] }
            .prefix(Self.maximumLabels)
        // The pixel of each kept group closest to its centre of mass.
        var anchor = [Int: (d: Double, x: Int, y: Int)]()
        let kept = Set(keep)
        for y in 0..<n {
            for x in 0..<n {
                let c = Int(mask.classes[y * n + x])
                guard c < groupOfClass.count, kept.contains(groupOfClass[c]) else { continue }
                let g = groupOfClass[c]
                let dx = Double(x) - sx[g] / Double(count[g]), dy = Double(y) - sy[g] / Double(count[g])
                let d = dx * dx + dy * dy
                if anchor[g] == nil || d < anchor[g]!.d { anchor[g] = (d, x, y) }
            }
        }
        var regions: [LabelRegion] = []
        var tint = [Int](repeating: -1, count: groups)
        for (rank, g) in keep.enumerated() {
            guard let a = anchor[g] else { continue }
            let big = perClass[g].enumerated().max { $0.element < $1.element }!.offset
            let l = labels[classNames[big]]!
            tint[g] = Self.tintIndex(l.chinese)
            regions.append(LabelRegion(word: l.chinese, zhuyin: l.zhuyin, english: l.shortEnglish,
                                       area: Double(count[g]) / total,
                                       anchor: CGPoint(x: (Double(a.x) + 0.5) / Double(n), y: (Double(a.y) + 0.5) / Double(n)),
                                       tint: tint[g] >= 0 ? tint[g] : rank))
        }
        return Analysis(regions: regions, overlay: overlay(mask, tint: tint), imageSize: size)
    }

    static let palette: [(UInt8, UInt8, UInt8)] = [
        (255, 99, 71), (30, 144, 255), (50, 205, 50), (255, 215, 0), (186, 85, 211), (0, 206, 209),
        (255, 140, 0), (255, 105, 180), (154, 205, 50), (100, 149, 237), (205, 133, 63), (72, 209, 204),
    ]

    /// A colour that stays with a word from frame to frame.
    static func tintIndex(_ word: String) -> Int {
        var h: UInt32 = 2166136261
        for u in word.unicodeScalars { h = (h ^ u.value) &* 16777619 }
        return Int(h % UInt32(palette.count))
    }

    private func overlay(_ mask: SegmentationMask, tint: [Int]) -> CGImage? {
        let n = mask.side
        var px = [UInt8](repeating: 0, count: n * n * 4)
        let alpha = 0.38
        for i in 0..<(n * n) {
            let c = Int(mask.classes[i])
            guard c < groupOfClass.count, groupOfClass[c] >= 0, tint[groupOfClass[c]] >= 0 else { continue }
            let col = Self.palette[tint[groupOfClass[c]]]
            // Premultiplied RGBA.
            px[i * 4] = UInt8(Double(col.0) * alpha); px[i * 4 + 1] = UInt8(Double(col.1) * alpha)
            px[i * 4 + 2] = UInt8(Double(col.2) * alpha); px[i * 4 + 3] = UInt8(255 * alpha)
        }
        guard let provider = CGDataProvider(data: Data(px) as CFData) else { return nil }
        return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
