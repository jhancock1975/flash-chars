import SwiftUI
#if os(iOS)
import PencilKit

typealias InkDrawing = PKDrawing

/// A white drawing surface that takes a finger as well as a pencil.
struct InkCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.drawingPolicy = .anyInput
        canvas.tool = PKInkingTool(.pen, color: .black, width: 14)
        canvas.backgroundColor = .white
        canvas.overrideUserInterfaceStyle = .light      // ink stays black on white in dark mode
        canvas.isOpaque = true
        canvas.isScrollEnabled = false
        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        if canvas.drawing != drawing { canvas.drawing = drawing }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: InkCanvas
        init(_ parent: InkCanvas) { self.parent = parent }
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.drawing = canvasView.drawing
        }
    }
}

enum InkImage {
    /// The strokes as black ink on white, square with room around them, the way
    /// a glyph is laid out for Vision. Nil when nothing is drawn.
    static func render(_ drawing: PKDrawing) -> UIImage? {
        guard !drawing.strokes.isEmpty else { return nil }
        let drawing = evenWidth(drawing)
        let b = drawing.bounds
        let side = max(max(b.width, b.height) * 1.6, 300)
        let rect = CGRect(x: b.midX - side / 2, y: b.midY - side / 2, width: side, height: side)
        var ink = UIImage()
        // PencilKit flips black ink to white in dark mode; render as in light mode.
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            ink = drawing.image(from: rect, scale: 768 / side)
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        // A whole number of pixels: a fractional size leaves a black edge row on an
        // opaque image, which the matcher would take for ink.
        let size = CGSize(width: 768, height: 768)
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            ink.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// The pen is a fixed width, so a big character (iPad) has thin strokes and a
    /// small one fat strokes next to the font templates, and the matcher misses
    /// both. Redraw every stroke at a width in proportion to the whole character.
    static func evenWidth(_ drawing: PKDrawing) -> PKDrawing {
        let b = drawing.bounds
        let width = max(4, max(b.width, b.height) * 0.075)
        return PKDrawing(strokes: drawing.strokes.map { stroke in
            let points = stroke.path.map {
                PKStrokePoint(location: $0.location, timeOffset: $0.timeOffset, size: CGSize(width: width, height: width),
                              opacity: $0.opacity, force: $0.force, azimuth: $0.azimuth, altitude: $0.altitude)
            }
            return PKStroke(ink: stroke.ink, path: PKStrokePath(controlPoints: points, creationDate: stroke.path.creationDate),
                            transform: stroke.transform, mask: stroke.mask)
        })
    }
}
#endif

#if os(macOS)
/// Strokes drawn with the mouse or trackpad, as point lists in the canvas's coordinates.
struct InkDrawing: Equatable {
    var strokes: [[CGPoint]] = []
    init() {}

    /// What the canvas's drag gesture does for each sample: the first of a drag starts
    /// a stroke, later ones extend it.
    mutating func drag(to point: CGPoint, starting: Bool) {
        if starting {
            strokes.append([point])
        } else if !strokes.isEmpty {
            strokes[strokes.count - 1].append(point)
        }
    }
}

/// A white drawing surface that takes the mouse or a trackpad.
struct InkCanvas: View {
    @Binding var drawing: InkDrawing
    @State private var drawingStroke = false

    var body: some View {
        Canvas { context, _ in
            for stroke in drawing.strokes {
                var path = Path()
                path.move(to: stroke[0])
                for p in stroke.dropFirst() { path.addLine(to: p) }
                if stroke.count == 1 { path.addLine(to: stroke[0]) }    // a tap leaves a dot
                context.stroke(path, with: .color(.black),
                               style: StrokeStyle(lineWidth: InkImage.penWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .background(Color.white)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { value in
                drawing.drag(to: value.location, starting: !drawingStroke)
                drawingStroke = true
            }
            .onEnded { _ in drawingStroke = false })
        .environment(\.colorScheme, .light)
    }
}

enum InkImage {
    /// Pen width of the canvas, as the iOS canvas's.
    static let penWidth: CGFloat = 14

    /// Same layout as the PencilKit renderer: the strokes redrawn at an even width,
    /// centred in a square with room around them, 768 pixels a side, black on white.
    static func render(_ drawing: InkDrawing) -> PlatformImage? {
        let points = drawing.strokes.flatMap { $0 }
        guard let first = points.first else { return nil }
        var box = CGRect(origin: first, size: .zero)
        for p in points { box = box.union(CGRect(origin: p, size: .zero)) }
        // PencilKit bounds include the pen's own thickness.
        let drawn = box.insetBy(dx: -penWidth / 2, dy: -penWidth / 2)
        let width = max(4, max(drawn.width, drawn.height) * 0.075)
        let b = box.insetBy(dx: -width / 2, dy: -width / 2)
        let side = max(max(b.width, b.height) * 1.6, 300)
        let origin = CGPoint(x: b.midX - side / 2, y: b.midY - side / 2)
        let scale = 768 / side
        return PlatformRender.image(size: CGSize(width: 768, height: 768)) { ctx in
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: 768, height: 768))
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -origin.x, y: -origin.y)
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
            ctx.setLineWidth(width)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            for stroke in drawing.strokes {
                ctx.beginPath()
                ctx.move(to: stroke[0])
                for p in stroke.dropFirst() { ctx.addLine(to: p) }
                if stroke.count == 1 { ctx.addLine(to: stroke[0]) }
                ctx.strokePath()
            }
        }
    }
}
#endif
