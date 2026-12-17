import XCTest

/// A paced walk through every feature, for the screen recording App Review asks for.
/// Skipped in normal runs; scripts/review-recording runs it while recording the screen.
@MainActor
final class ReviewDemo: XCTestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["REVIEW_DEMO"] == "1")
        continueAfterFailure = false
    }

    private func pause(_ seconds: Double = 1.2) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func tapKeys(_ app: XCUIApplication, _ keys: [String]) {
        for k in keys { app.buttons["key-\(k)"].tap(); pause(0.5) }
    }

    func testWalkthrough() {
        UIPasteboard.general.string = "我愛台灣"
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestRadical", "75", "-uiTestResetSettings", "YES"]  // 木 first
        app.launch()
        XCTAssertTrue(app.staticTexts["practice-radical"].waitForExistence(timeout: 10))
        pause(2)

        // A right answer: 木 is ㄇㄨˋ.
        tapKeys(app, ["ㄇ", "ㄨ", "ˋ"])
        app.buttons["practice-check"].tap()
        XCTAssertTrue(app.staticTexts["practice-outcome"].label.contains("Correct"))
        pause(2.5)
        app.buttons["practice-next"].tap()
        pause(2)

        // A wrong answer shows the right reading.
        tapKeys(app, ["ㄅ"])
        app.buttons["practice-check"].tap()
        XCTAssertTrue(app.staticTexts["practice-outcome"].label.contains("Not quite"))
        pause(3)
        app.buttons["practice-next"].tap()
        pause(1)

        // Timed mode: let the 10-second clock run out.
        app.buttons["practice-timer-toggle"].tap()
        XCTAssertTrue(app.staticTexts["practice-countdown"].waitForExistence(timeout: 3))
        let outcome = app.staticTexts["practice-outcome"]
        XCTAssertTrue(outcome.waitForExistence(timeout: 14))
        XCTAssertTrue(outcome.label.contains("Time's up"))
        pause(3)
        app.buttons["practice-timer-toggle"].tap()
        app.buttons["practice-next"].tap()
        pause(1.5)

        // Break Down: type a character.
        app.tabBars.buttons["Break Down"].tap()
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        pause()
        field.tap()
        field.typeText("學")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        field.typeText("\n")
        pause(4)

        // Paste a phrase.
        app.buttons["Clear"].tap()
        pause()
        app.buttons["Paste"].tap()
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        pause(3)
        app.swipeUp()
        pause(2.5)

        // Settings: timed mode and seconds per radical.
        app.tabBars.buttons["Settings"].tap()
        pause(2)
        let toggle = app.switches["settings-timer-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 2))
        toggle.switches.firstMatch.tap()
        pause()
        let stepper = app.descendants(matching: .any)["settings-timer-seconds"]
        stepper.buttons.element(boundBy: 1).tap()
        pause(0.6)
        stepper.buttons.element(boundBy: 1).tap()
        pause(2)
        app.tabBars.buttons["Practice"].tap()
        XCTAssertTrue(app.staticTexts["practice-countdown"].waitForExistence(timeout: 3))
        pause(3)
    }
}
