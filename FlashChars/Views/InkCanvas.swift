import PencilKit
import SwiftUI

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
