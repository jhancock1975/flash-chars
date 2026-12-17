import AVFoundation
import Observation
import UIKit

@MainActor @Observable
final class CameraModel {
    enum Source { case live, photo }
    enum State { case idle, running, denied, unavailable }

    var source = Source.live
    var state = State.idle
    /// Latest labelled frame, or the still being shown.
    var analysis: Analysis?
    var frozen = false
    var failed = false

    /// `-uiTestCameraImage <path>`: label this picture instead of using the camera.
    let testImagePath = UserDefaults.standard.string(forKey: "uiTestCameraImage")

    let segmenter: SegmentationModel?
    let engine: CaptureEngine
    @ObservationIgnored private var starting = false

    init() {
        let m = try? SegmentationModel()
        segmenter = m
        engine = CaptureEngine(model: m)
        failed = m == nil
        engine.setSink { [weak self] a in
            Task { @MainActor in self?.receive(a) }
        }
        if let testImagePath { showPhoto(UIImage(contentsOfFile: testImagePath)) }
    }

    private func receive(_ a: Analysis) {
        guard source == .live, !frozen, state == .running else { return }
        analysis = a
    }

    var wantsCamera: Bool { source == .live && !frozen && segmenter != nil }

    func startCamera() async {
        guard wantsCamera, !starting else { return }
        starting = true
        let result = await engine.start()
        starting = false
        guard wantsCamera else { engine.stop(); return }
        switch result {
        case .ready: state = .running
        case .denied: state = .denied
        case .unavailable: state = .unavailable
        }
    }

    func stopCamera() {
        engine.stop()
        if state == .running { state = .idle }
    }

    func toggleFreeze() {
        if frozen {
            frozen = false
            analysis = nil
        } else if var a = analysis {
            a.picture = engine.lastFrame()
            analysis = a
            frozen = true
            stopCamera()
        }
    }

    func showLive() {
        source = .live
        analysis = nil
        frozen = false
    }

    func showPhoto(_ image: UIImage?) {
        guard let segmenter, let cg = image.flatMap(Self.upright) else { failed = true; return }
        source = .photo
        frozen = false
        stopCamera()
        analysis = nil
        Task.detached(priority: .userInitiated) { [weak self] in
            let a = try? segmenter.segment(cg)
            await MainActor.run { self?.analysis = a; self?.failed = a == nil }
        }
    }

    /// The picture with its orientation applied, at most 1024 points a side.
    nonisolated static func upright(_ image: UIImage) -> CGImage? {
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, 1024 / longest)
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }.cgImage
    }
}
