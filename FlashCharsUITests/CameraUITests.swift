import XCTest

/// Labels a photo instead of the camera (the simulator has none). Run with
/// TEST_RUNNER_CAMERA_UITEST_IMAGE=/absolute/path.jpg, otherwise these tests skip.
@MainActor
final class CameraUITests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    private func launch() throws -> XCUIApplication {
        guard let path = ProcessInfo.processInfo.environment["CAMERA_UITEST_IMAGE"], !path.isEmpty else {
            throw XCTSkip("CAMERA_UITEST_IMAGE not set")
        }
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestEntitlement", "unlocked", "-uiTestCameraImage", path, "-uiTestResetSettings", "YES"]
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        #endif
        app.launch()
        let tab = app.tabBars.buttons["Camera"]
        (tab.exists ? tab : app.buttons["Camera"].firstMatch).tap()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    func testTappingALabelOpensBreakDown() throws {
        let app = try launch()
        let chip = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'camera-label-'")).firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["camera-photo"].exists)
        shot(app, "camera-labels")
        chip.tap()
        XCTAssertTrue(app.descendants(matching: .any)["decompose-root"].waitForExistence(timeout: 5))
        shot(app, "camera-breakdown")
    }
}
