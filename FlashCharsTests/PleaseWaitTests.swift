import Testing
import SwiftUI
@testable import FlashChars

/// The camera tab shows this while it starts, instead of a blank black screen.
@MainActor @Suite struct PleaseWaitTests {
    @Test func rendersSomethingVisible() throws {
        let renderer = ImageRenderer(content: PleaseWait().background(Color.black))
        renderer.scale = 2
        let cg = try #require(renderer.cgImage)
        #expect(cg.width > 100 && cg.height > 100)
        if let dir = ProcessInfo.processInfo.environment["PLEASE_WAIT_PNG_DIR"] {
            let url = URL(fileURLWithPath: dir).appendingPathComponent("please-wait.png")
            let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
            CGImageDestinationAddImage(dest, cg, nil)
            CGImageDestinationFinalize(dest)
        }
    }
}
