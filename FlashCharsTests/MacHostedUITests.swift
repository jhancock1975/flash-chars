#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import FlashChars

/// Puts SwiftUI views in a window far off screen and drives them with synthetic
/// events handed straight to the window. Nothing goes through the system event
/// queue, nothing is brought to the front, and the cursor never moves.
@MainActor
final class OffscreenWindow {
    let window: NSWindow
    let host: NSHostingView<AnyView>

    init<V: View>(_ view: V, size: CGSize = CGSize(width: 900, height: 700), dark: Bool = false) {
        host = NSHostingView(rootView: AnyView(view.environment(\.colorScheme, dark ? .dark : .light)))
        window = NSWindow(contentRect: CGRect(x: -20000, y: -20000, width: size.width, height: size.height),
                          styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: size)
        // On the window list so it draws, but far off every screen (a borderless window is
        // not moved back onto one) and never key; the app is .prohibited, so it cannot take focus.
        window.orderBack(nil)
        precondition(window.frame.origin.x < -10000, "window was moved onto a screen: \(window.frame)")
        settle()
    }

    deinit { MainActor.assumeIsolated { window.close() } }

    /// Lays out and lets the run loop turn so onAppear, focus and state updates land.
    func settle(_ seconds: TimeInterval = 0.3) {
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        host.layoutSubtreeIfNeeded()
    }

    /// Like settle, but yields the main actor so a view's .task can finish.
    func settleAsync(_ seconds: TimeInterval) async {
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(for: .seconds(seconds))
        host.layoutSubtreeIfNeeded()
    }

    func key(_ chars: String, code: UInt16 = 0, modifiers: NSEvent.ModifierFlags = []) {
        for phase in [NSEvent.EventType.keyDown, .keyUp] {
            let e = NSEvent.keyEvent(with: phase, location: .zero, modifierFlags: modifiers,
                                     timestamp: ProcessInfo.processInfo.systemUptime,
                                     windowNumber: window.windowNumber, context: nil,
                                     characters: chars, charactersIgnoringModifiers: chars.lowercased(),
                                     isARepeat: false, keyCode: code)!
            window.sendEvent(e)
        }
        settle(0.1)
    }

    /// What the window server composited for this window: materials, toolbars and dark
    /// mode included, which NSView.cacheDisplay misses. Works off screen; shows nothing.
    func png(to url: URL) throws {
        host.layoutSubtreeIfNeeded()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else {
            throw CocoaError(.featureUnsupported)
        }
        let capture = unsafeBitCast(sym, to: Fn.self)
        // kCGWindowListOptionIncludingWindow = 8; kCGWindowImageBoundsIgnoreFraming = 1
        guard let cg = capture(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue() else {
            throw CocoaError(.fileReadUnknown)
        }
        try NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?.write(to: url)
    }
}

private let 木 = RadicalStore.radical(number: 75)!

@MainActor
struct MacKeyboardTests {
    func practice() -> (PracticeSession, OffscreenWindow) {
        let session = PracticeSession(pick: { _, _ in 木 })
        return (session, OffscreenWindow(PracticeCard(session: session)))
    }

    @Test func typingZhuyinOnThePhysicalKeyboardIsJudged() {
        let (session, w) = practice()
        #expect(木.primaryReading == "ㄇㄨˋ")
        w.key("a", code: 0)       // ㄇ
        w.key("j", code: 38)      // ㄨ
        w.key("4", code: 21)      // ˋ
        #expect(session.input == "ㄇㄨˋ", "typed: \(session.input)")
        w.key("\r", code: 36)     // Return presses Check
        #expect(session.outcome == .correct)
    }

    @Test func deleteRemovesTheLastSymbol() {
        let (session, w) = practice()
        w.key("a", code: 0)
        w.key("j", code: 38)
        #expect(session.input == "ㄇㄨ")
        w.key("\u{7F}", code: 51)
        #expect(session.input == "ㄇ")
    }

    @Test func unmappedAndCommandKeysAreIgnored() {
        let (session, w) = practice()
        w.key("Z", code: 6, modifiers: .command)
        w.key("a", code: 0, modifiers: .command)
        w.key("%", code: 23)
        #expect(session.input.isEmpty)
        w.key("a", code: 0)
        #expect(session.input == "ㄇ")
    }
}

/// SwiftUI gestures in a hosted view do not react to synthetic mouse events: the events
/// reach the NSHostingView (verified by hit-testing), but DragGesture never fires, as the
/// app is not active and the window not key. So this drives what the gesture calls,
/// InkDrawing.drag(to:starting:), and the same render and recognizer path as Check.
@MainActor
struct MacInkTests {
    @Test func dragSamplesMakeATreeThatRanksInTheTopThree() throws {
        var drawing = InkDrawing()
        for (a, b) in DrawnInkTests.tree {
            for i in 0...12 {
                let t = CGFloat(i) / 12
                drawing.drag(to: CGPoint(x: (a.x + (b.x - a.x) * t) * 270, y: (a.y + (b.y - a.y) * t) * 270),
                             starting: i == 0)
            }
        }
        #expect(drawing.strokes.count == 4)
        let image = try #require(InkImage.render(drawing))
        let cg = try #require(image.cgImage)
        let order = GlyphMatcherTests.matcher.rank(cg).map(\.number)
        let place = order.firstIndex(of: 75).map { $0 + 1 } ?? -1
        #expect((1...3).contains(place), "木 ranked \(place)")
    }

    @Test func theCanvasRendersTheStrokes() throws {
        struct Host: View {
            @State var drawing: InkDrawing = {
                var d = InkDrawing()
                for (a, b) in DrawnInkTests.tree {
                    for i in 0...12 {
                        let t = CGFloat(i) / 12
                        d.drag(to: CGPoint(x: (a.x + (b.x - a.x) * t) * 300, y: (a.y + (b.y - a.y) * t) * 300), starting: i == 0)
                    }
                }
                return d
            }()
            var body: some View { InkCanvas(drawing: $drawing).frame(width: 300, height: 300) }
        }
        let w = OffscreenWindow(Host(), size: CGSize(width: 300, height: 300))
        w.settle(0.4)
        try w.png(to: MacSnapshotTests.dir.appendingPathComponent("ink-canvas.png"))
    }
}

@MainActor
struct MacSnapshotTests {
    /// The host app is sandboxed, so PNGs land in its container unless the run is unsandboxed
    /// (xcodebuild ... ENABLE_APP_SANDBOX=NO CODE_SIGN_ENTITLEMENTS= with TEST_RUNNER_SNAPSHOT_DIR=path).
    static let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(fileURLWithPath: $0) }
        ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("mac-snapshots")

    func store(_ name: String) -> Store {
        UserDefaults.standard.set(name, forKey: "uiTestEntitlement")
        defer { UserDefaults.standard.removeObject(forKey: "uiTestEntitlement") }
        return Store()
    }

    @Test(arguments: [false, true]) func snapshots(dark: Bool) async throws {
        let mode = dark ? "dark" : "light"
        func shoot(_ name: String, _ view: some View) async throws {
            let w = OffscreenWindow(view, dark: dark)
            await w.settleAsync(name == "breakdown" ? 3 : 0.8)
            try w.png(to: Self.dir.appendingPathComponent("\(name)-\(mode).png"))
        }
        let unlocked = store("unlocked")
        let router = AppRouter()
        try await shoot("practice", NavigationStack { PracticeCard(session: PracticeSession(pick: { _, _ in 木 })) }
            .environment(unlocked).environment(router))
        try await shoot("practice-tab", PracticeView().environment(unlocked).environment(router))
        try await shoot("pictures", PicturesView().environment(unlocked).environment(router))
        let breakDown = AppRouter()
        breakDown.breakDownText = "天花板"
        try await shoot("breakdown", DecomposeView().environment(unlocked).environment(breakDown))
        try await shoot("settings", SettingsView().environment(unlocked).environment(router))
        try await shoot("paywall-first-launch", PaywallView().environment(store("notStarted")))
        try await shoot("paywall-trial-ended", PaywallView().environment(store("expired")))
    }
}
#endif
