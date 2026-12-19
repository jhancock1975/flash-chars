import AVFoundation
import CoreImage
import os

/// Owns the capture session and runs the model on frames, off the main thread.
/// Frames that arrive while the model is busy are discarded, and results are
/// limited to about ten a second.
final class CaptureEngine: NSObject, @unchecked Sendable, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum Availability: Sendable { case ready, denied, unavailable }

    let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "flashchars.capture.session")
    private let frameQueue = DispatchQueue(label: "flashchars.capture.frames", qos: .userInitiated)
    private let model: SegmentationModel?
    private var configured = false
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var lastRun = CMTime.invalid
    private final class Frame: @unchecked Sendable { let buffer: CVPixelBuffer; init(_ b: CVPixelBuffer) { buffer = b } }
    private let latest = OSAllocatedUnfairLock<Frame?>(initialState: nil)
    private let sink = OSAllocatedUnfairLock<(@Sendable (Analysis) -> Void)?>(initialState: nil)
    private static let minimumInterval = CMTime(value: 1, timescale: 10)
    private let ciContext = CIContext()

    init(model: SegmentationModel?) {
        self.model = model
        super.init()
    }

    func setSink(_ f: (@Sendable (Analysis) -> Void)?) { sink.withLock { $0 = f } }

    /// Asks for permission the first time, then sets up and starts the session.
    func start() async -> Availability {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined:
            if !(await AVCaptureDevice.requestAccess(for: .video)) { return .denied }
        default: return .denied
        }
        return await withCheckedContinuation { cont in
            sessionQueue.async {
                guard self.configureIfNeeded() else { cont.resume(returning: .unavailable); return }
                if !self.session.isRunning { self.session.startRunning() }
                cont.resume(returning: .ready)
            }
        }
    }

    func stop() {
        sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    private func configureIfNeeded() -> Bool {
        if configured { return true }
        #if os(iOS)
        let found = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        #else
        let found = AVCaptureDevice.default(for: .video)
            ?? AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
                                                mediaType: .video, position: .unspecified).devices.first
        #endif
        guard let device = found,
              let input = try? AVCaptureDeviceInput(device: device) else { return false }
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720
        guard session.canAddInput(input) else { session.commitConfiguration(); return false }
        session.addInput(input)
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(self, queue: frameQueue)
        guard session.canAddOutput(output) else { session.commitConfiguration(); return false }
        session.addOutput(output)
        session.commitConfiguration()
        configured = true
        return true
    }

    /// Keeps the preview and the frames given to the model upright as the device turns.
    /// Call on the main thread with the preview's layer, again whenever it lays out.
    #if os(iOS)
    @MainActor func updateRotation(previewLayer: AVCaptureVideoPreviewLayer) {
        guard configured, let device = (session.inputs.first as? AVCaptureDeviceInput)?.device else { return }
        if rotation == nil || rotation?.device != device {
            rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewLayer)
        }
        guard let rotation else { return }
        let preview = rotation.videoRotationAngleForHorizonLevelPreview
        let capture = rotation.videoRotationAngleForHorizonLevelCapture
        if let c = previewLayer.connection, c.isVideoRotationAngleSupported(preview) { c.videoRotationAngle = preview }
        sessionQueue.async {
            if let c = self.output.connection(with: .video), c.isVideoRotationAngleSupported(capture),
               c.videoRotationAngle != capture {
                c.videoRotationAngle = capture
            }
        }
    }

    #endif

    /// The last frame the model labelled, as a picture.
    func lastFrame() -> CGImage? {
        guard let buffer = latest.withLock({ $0 })?.buffer else { return nil }
        return ciContext.createCGImage(CIImage(cvPixelBuffer: buffer), from: CIImage(cvPixelBuffer: buffer).extent)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        if lastRun.isValid, CMTimeSubtract(time, lastRun) < Self.minimumInterval { return }
        guard let model, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastRun = time
        guard let analysis = try? model.segment(buffer) else { return }
        let frame = Frame(buffer)
        latest.withLock { $0 = frame }
        sink.withLock { $0 }?(analysis)
    }
}
