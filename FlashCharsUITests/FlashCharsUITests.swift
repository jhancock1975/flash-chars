import XCTest

@MainActor
final class FlashCharsUITests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    private func launch(_ args: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // 木 (radical 75, ㄇㄨˋ) every time, timer off unless a test turns it on.
        app.launchArguments = ["-uiTestRadical", "75", "-timerEnabled", "NO"] + args
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    func testCorrectAnswer() {
        let app = launch()
        XCTAssertEqual(app.staticTexts["practice-radical"].label, "木")
        for k in ["ㄇ", "ㄨ", "ˋ"] { app.buttons["key-\(k)"].tap() }
        shot(app, "practice-typed")
        app.buttons["practice-check"].tap()
        XCTAssertTrue(app.staticTexts["practice-outcome"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["practice-outcome"].label.contains("Correct"))
        XCTAssertEqual(app.staticTexts["practice-score"].label, "1/1")
        shot(app, "practice-correct")
        app.buttons["practice-next"].tap()
        XCTAssertTrue(app.buttons["key-ㄅ"].waitForExistence(timeout: 2))
    }

    func testWrongAnswerShowsTheReading() {
        let app = launch()
        for k in ["ㄇ", "ㄨ", "ˇ"] { app.buttons["key-\(k)"].tap() }
        app.buttons["practice-check"].tap()
        XCTAssertTrue(app.staticTexts["practice-outcome"].label.contains("Not quite"))
        XCTAssertEqual(app.staticTexts["practice-answer"].label, "ㄇㄨˋ")
        shot(app, "practice-wrong")
    }

    func testTimedModeRunsOut() {
        let app = launch(["-timerEnabled", "YES", "-timerSeconds", "3"])
        XCTAssertTrue(app.staticTexts["practice-countdown"].waitForExistence(timeout: 2))
        shot(app, "timer-running")
        let outcome = app.staticTexts["practice-outcome"]
        XCTAssertTrue(outcome.waitForExistence(timeout: 6))
        XCTAssertTrue(outcome.label.contains("Time's up"))
        XCTAssertEqual(app.staticTexts["practice-answer"].label, "ㄇㄨˋ")
        shot(app, "timer-expired")
    }

    func testTimerDefaultsToTenSeconds() {
        // Nothing in these tests writes timerSeconds, so a fresh install shows the default.
        let app = launch()
        app.tabBars.buttons["Settings"].tap()
        let stepper = app.descendants(matching: .any)["settings-timer-seconds"]
        XCTAssertTrue(stepper.waitForExistence(timeout: 2))
        XCTAssertEqual(stepper.label, "Seconds per radical, 10")
        shot(app, "settings")
    }

    func testBreakDownPastedCharacter() {
        let app = launch()
        app.tabBars.buttons["Break Down"].tap()
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("語")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["component-言"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.descendants(matching: .any)["component-吾"].exists)
        shot(app, "breakdown-語")
        app.buttons["Clear"].tap()
        field.typeText("鬱")
        XCTAssertTrue(app.descendants(matching: .any)["component-unencoded"].waitForExistence(timeout: 2))
        shot(app, "breakdown-鬱")
    }
}
