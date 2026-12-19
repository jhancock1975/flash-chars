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

#if os(iOS)
/// Labels turn with the phone so they read upright; the iPad's screen turns itself.
@Suite struct LabelTurnTests {
    @Test func phoneSidewaysTurnsTheText() {
        #expect(DeviceTilt.degrees(for: .portrait, isPhone: true) == 0)
        #expect(DeviceTilt.degrees(for: .landscapeLeft, isPhone: true) == 90)
        #expect(DeviceTilt.degrees(for: .landscapeRight, isPhone: true) == -90)
        #expect(DeviceTilt.degrees(for: .portraitUpsideDown, isPhone: true) == 180)
    }

    @Test func lyingFlatKeepsTheLastTurn() {
        #expect(DeviceTilt.degrees(for: .faceUp, isPhone: true) == nil)
        #expect(DeviceTilt.degrees(for: .unknown, isPhone: true) == nil)
    }

    @Test func iPadTextNeverTurns() {
        #expect(DeviceTilt.degrees(for: .landscapeLeft, isPhone: false) == 0)
    }
}
#endif
