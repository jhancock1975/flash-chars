import StoreKitTest
import XCTest

/// App Store screenshots. Skipped in normal runs; scripts/store-screenshots runs it
/// on the 6.9" iPhone and the 13" iPad simulators and saves the PNGs. The Camera shot
/// labels the photo in STORE_CAMERA_IMAGE, since the simulator has no camera.
@MainActor
final class StoreScreenshots: XCTestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STORE_SHOTS"] == "1")
        continueAfterFailure = false
    }

    private func launch(radical: Int, _ args: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestEntitlement", "unlocked", "-uiTestRadical", "\(radical)", "-uiTestResetSettings", "YES"] + args
        app.launch()
        return app
    }

    /// iPhone has a tab bar; iPad's tabs sit along the top as plain buttons.
    private func open(_ app: XCUIApplication, _ tab: String) {
        let bar = app.tabBars.buttons[tab]
        (bar.exists ? bar : app.buttons[tab].firstMatch).tap()
    }

    private func save(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Products must load for the price to show, so this runs against a StoreKit test session.
    func test0Paywall() throws {
        let session = try SKTestSession(configurationFileNamed: "FlashChars")
        session.resetToDefaultState(); session.clearTransactions(); session.disableDialogs = true
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestResetSettings", "YES"]    // the cleared session means no trial yet
        app.launch()
        // A freshly booted simulator's store can miss the first request; the paywall offers Retry.
        let disclosure = app.staticTexts["paywall-disclosure"]
        for _ in 0..<4 where !disclosure.waitForExistence(timeout: 8) {
            if app.buttons["paywall-retry"].exists { app.buttons["paywall-retry"].tap() }
        }
        XCTAssertTrue(disclosure.exists)
        XCTAssertTrue(app.buttons["paywall-start-trial"].waitForExistence(timeout: 5))
        save(app, "0-paywall")
    }

    func test1Practice() {
        let app = launch(radical: 212)                 // 龍
        for k in ["ㄌ", "ㄨ", "ㄥ"] { app.buttons["key-\(k)"].tap() }
        save(app, "1-practice")
    }

    func test2Correct() {
        let app = launch(radical: 212)
        for k in ["ㄌ", "ㄨ", "ㄥ", "ˊ"] { app.buttons["key-\(k)"].tap() }
        app.buttons["practice-check"].tap()
        XCTAssertTrue(app.staticTexts["practice-outcome"].waitForExistence(timeout: 2))
        save(app, "2-correct")
    }

    func test3Timed() {
        let app = launch(radical: 196, ["-timerEnabled", "YES", "-timerSeconds", "10"])  // 鳥
        XCTAssertTrue(app.staticTexts["practice-countdown"].waitForExistence(timeout: 2))
        app.buttons["key-ㄋ"].tap()
        save(app, "3-timed")
    }

    func test4Pictures() {
        let app = launch(radical: 75)                  // 木, a tree
        open(app, "Pictures")
        XCTAssertTrue(app.descendants(matching: .any)["pictures-card"].waitForExistence(timeout: 5))
        let picker = app.segmentedControls["pictures-mode"]
        XCTAssertTrue(picker.waitForExistence(timeout: 2))
        picker.buttons["Pinyin"].tap()
        let field = app.textFields["pictures-pinyin"]
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        field.tap()
        field.typeText("mu4\n")
        XCTAssertTrue(app.staticTexts["pictures-outcome"].waitForExistence(timeout: 3))
        save(app, "4-pictures")
    }

    func test5Camera() throws {
        guard let path = ProcessInfo.processInfo.environment["STORE_CAMERA_IMAGE"], !path.isEmpty else {
            throw XCTSkip("STORE_CAMERA_IMAGE not set")
        }
        let app = launch(radical: 1, ["-uiTestCameraImage", path])
        open(app, "Camera")
        let chip = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'camera-label-'")).firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 30))
        sleep(1)
        save(app, "5-camera")
    }

    func test6BreakDown() {
        let app = launch(radical: 1)
        open(app, "Break Down")
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("學\n")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        save(app, "6-breakdown")
    }

    func test7Phrase() {
        let app = launch(radical: 1)
        open(app, "Break Down")
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("語言\n")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        save(app, "7-phrase")
    }
}
