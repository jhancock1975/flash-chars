#if os(iOS)
import Testing
import UIKit
@testable import FlashChars

/// The back camera's picture follows the screen's layout, not the device: an iPhone
/// is locked to portrait, so turning it must not turn the picture.
@Suite struct CameraRotationTests {
    @Test func portraitScreenGetsAPortraitPicture() {
        #expect(CaptureEngine.rotationAngle(for: .portrait) == 90)
    }

    @Test func landscapeAndUpsideDownScreens() {
        #expect(CaptureEngine.rotationAngle(for: .landscapeRight) == 0)
        #expect(CaptureEngine.rotationAngle(for: .landscapeLeft) == 180)
        #expect(CaptureEngine.rotationAngle(for: .portraitUpsideDown) == 270)
    }

    @Test func unknownOrientationFallsBackToPortrait() {
        #expect(CaptureEngine.rotationAngle(for: .unknown) == 90)
    }
}
#endif
