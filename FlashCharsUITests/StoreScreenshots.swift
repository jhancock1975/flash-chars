import XCTest

/// App Store screenshots. Skipped in normal runs; scripts/store-screenshots runs it
/// on the 6.9" iPhone 17 Pro Max simulator and saves the PNGs.
@MainActor
final class StoreScreenshots: XCTestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STORE_SHOTS"] == "1")
        continueAfterFailure = false
    }

    private func launch(radical: Int, _ args: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestRadical", "\(radical)", "-uiTestResetSettings", "YES"] + args
        app.launch()
        return app
    }

    private func save(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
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

    func test4BreakDown() {
        let app = launch(radical: 1)
        app.tabBars.buttons["Break Down"].tap()
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("學\n")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        save(app, "4-breakdown")
    }

    func test5Phrase() {
        let app = launch(radical: 1)
        app.tabBars.buttons["Break Down"].tap()
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("語言\n")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        save(app, "5-phrase")
    }
}
