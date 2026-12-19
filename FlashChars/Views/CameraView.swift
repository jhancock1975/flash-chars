import AVFoundation
import PhotosUI
import SwiftUI
#if os(macOS)
import AppKit
#endif

/// Live camera with everything in view labelled in Chinese. Tap a label to break the word down.
struct CameraView: View {
    var isOnScreen = true
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = CameraModel()
    @State private var pick: PhotosPickerItem?

    private var cameraRuns: Bool { isOnScreen && scenePhase == .active && model.wantsCamera }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black
                content
            }
            .safeAreaInset(edge: .bottom) { controls }
            .navigationTitle("Camera")
            .inlineNavigationTitle()
        }
        .task(id: cameraRuns) {
            if cameraRuns { await model.startCamera() } else { model.stopCamera() }
        }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    model.showPhoto(PlatformImage(data: data))
                }
                pick = nil
            }
        }
    }

    @ViewBuilder private var content: some View {
        if model.failed && model.analysis == nil {
            ContentUnavailableView("Couldn't label that", systemImage: "exclamationmark.triangle",
                                   description: Text("The picture could not be read."))
        } else if model.source == .photo {
            if let a = model.analysis {
                LabelStage(analysis: a, fill: false) { Color.clear }
            } else {
                ProgressView().tint(.white)
            }
        } else if model.frozen, let a = model.analysis {
            LabelStage(analysis: a, fill: true) { Color.clear }
        } else {
            switch model.state {
            case .denied:
                ContentUnavailableView {
                    Label("Camera access is off", systemImage: "camera.fill")
                } description: {
                    Text("Allow the camera in Settings to label what you see. You can still label a photo.")
                } actions: {
                    Button("Open Settings") {
                        #if os(iOS)
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        #else
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                        #endif
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("camera-settings")
                }
                .foregroundStyle(.white)
            case .unavailable:
                ContentUnavailableView("No camera", systemImage: "camera.metering.unknown",
                                       description: Text("This device has no camera to use. You can still label a photo."))
                    .foregroundStyle(.white)
            case .running:
                if let a = model.analysis {
                    LabelStage(analysis: a, fill: true) { PreviewView(engine: model.engine) }
                } else {
                    PreviewView(engine: model.engine)
                }
            case .idle:
                ProgressView().tint(.white)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 28) {
            if model.source == .photo {
                if model.testImagePath == nil {
                    Button { model.showLive() } label: { Label("Live", systemImage: "camera") }
                        .accessibilityIdentifier("camera-live")
                }
            } else if model.state == .running || model.frozen {
                Button { model.toggleFreeze() } label: {
                    Label(model.frozen ? "Resume" : "Freeze", systemImage: model.frozen ? "play.fill" : "pause.fill")
                }
                .accessibilityIdentifier("camera-freeze")
            }
            PhotosPicker(selection: $pick, matching: .images) { Label("Photo", systemImage: "photo") }
                .accessibilityIdentifier("camera-photo")
        }
        .labelStyle(.titleAndIcon)
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(.white)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(.black.opacity(0.5))
    }
}

/// A picture (or the live preview behind it), tinted by region, with a tappable chip on each.
private struct LabelStage<Back: View>: View {
    let analysis: Analysis
    let fill: Bool
    @ViewBuilder var back: Back
    @Environment(AppRouter.self) private var router

    var body: some View {
        GeometryReader { geo in
            let rect = LabelLayout.contentRect(image: analysis.imageSize, in: geo.size, fill: fill)
            let spots = LabelLayout.place(analysis.regions, content: rect, bounds: geo.size)
            ZStack {
                back
                if let pic = analysis.picture {
                    Image(decorative: pic, scale: 1).resizable()
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                }
                if let tint = analysis.overlay {
                    Image(decorative: tint, scale: 1).resizable().interpolation(.medium)
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                        .allowsHitTesting(false)
                }
                ForEach(analysis.regions) { region in
                    if let p = spots[region.id] {
                        Button { router.showBreakDown(region.word) } label: { Chip(region: region) }
                            .buttonStyle(.plain)
                            .position(p)
                            .accessibilityLabel("\(region.word) \(region.english)")
                            .accessibilityIdentifier("camera-label-\(region.english.replacingOccurrences(of: " ", with: "-"))")
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .animation(.easeOut(duration: 0.15), value: spots)
        }
    }
}

private struct Chip: View {
    let region: LabelRegion
    var body: some View {
        VStack(spacing: 0) {
            Text(region.word).font(.system(size: 22, weight: .bold))
            Text(region.zhuyin.map(Zhuyin.display).joined(separator: " ")).font(.system(size: 11))
            Text(region.english).font(.system(size: 9)).foregroundStyle(.white.opacity(0.75))
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 8).padding(.vertical, 4)
        .frame(minWidth: 44, minHeight: 44)
        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
    }
}

#if os(iOS)
/// The camera's preview layer; fills the view and follows the device's orientation.
private struct PreviewView: UIViewRepresentable {
    let engine: CaptureEngine

    func makeUIView(context: Context) -> Layer {
        let v = Layer()
        v.previewLayer.session = engine.session
        v.previewLayer.videoGravity = .resizeAspectFill
        v.engine = engine
        return v
    }

    func updateUIView(_ v: Layer, context: Context) { v.refresh() }

    final class Layer: UIView {
        weak var engine: CaptureEngine?
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        func refresh() {
            let orientation = window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
            engine?.updateRotation(previewLayer: previewLayer, orientation: orientation)
        }
        override func layoutSubviews() { super.layoutSubviews(); refresh() }
        override func didMoveToWindow() { super.didMoveToWindow(); refresh() }
    }
}
#else
/// The camera's preview layer; fills the view.
private struct PreviewView: NSViewRepresentable {
    let engine: CaptureEngine

    func makeNSView(context: Context) -> Layer {
        let v = Layer()
        v.previewLayer.session = engine.session
        v.previewLayer.videoGravity = .resizeAspectFill
        return v
    }

    func updateNSView(_ v: Layer, context: Context) {}

    final class Layer: NSView {
        let previewLayer = AVCaptureVideoPreviewLayer()
        init() {
            super.init(frame: .zero)
            wantsLayer = true
            layer = previewLayer
        }
        required init?(coder: NSCoder) { fatalError() }
    }
}
#endif
