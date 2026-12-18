import XCTest

/// The picture drill, pinned to 木 (radical 75: ㄇㄨˋ, mù). No pictures are bundled
/// in the test build's data, so these see the placeholder card.
@MainActor
final class PicturesUITests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    private func launch(_ args: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestEntitlement", "unlocked", "-uiTestRadical", "75", "-uiTestResetSettings", "YES"] + args
        app.launch()
        app.tabBars.buttons["Pictures"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pictures-card"].waitForExistence(timeout: 5))
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func chooseMode(_ app: XCUIApplication, _ name: String) {
        let picker = app.segmentedControls["pictures-mode"]
        XCTAssertTrue(picker.waitForExistence(timeout: 2))
        picker.buttons[name].tap()
    }

    func testZhuyinAnswer() {
        let app = launch()
        shot(app, "pictures-zhuyin")
        for k in ["ㄇ", "ㄨ", "ˋ"] { app.buttons["key-\(k)"].tap() }
        app.buttons["pictures-check"].tap()
        let outcome = app.staticTexts["pictures-outcome"]
        XCTAssertTrue(outcome.waitForExistence(timeout: 2))
        XCTAssertTrue(outcome.label.contains("Correct!"))
        XCTAssertEqual(app.staticTexts["pictures-score"].label, "1/1")
        XCTAssertEqual(app.staticTexts["pictures-answer-char"].label, "木")
        XCTAssertTrue(app.staticTexts["pictures-answer"].label.contains("mù"))
        shot(app, "pictures-correct")
        app.buttons["pictures-next-card"].tap()
        XCTAssertTrue(app.buttons["key-ㄅ"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["pictures-outcome"].exists)
    }

    func testPinyinCorrectWithToneNumber() {
        let app = launch()
        chooseMode(app, "Pinyin")
        let field = app.textFields["pictures-pinyin"]
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        field.tap()
        field.typeText("mu4")
        app.buttons["pictures-check"].tap()
        XCTAssertTrue(app.staticTexts["pictures-outcome"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["pictures-outcome"].label.contains("Correct!"))
        XCTAssertEqual(app.staticTexts["pictures-score"].label, "1/1")
        shot(app, "pictures-pinyin-correct")
    }

    func testPinyinWrongToneAndRevisitingACard() {
        let app = launch()
        chooseMode(app, "Pinyin")
        let field = app.textFields["pictures-pinyin"]
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        field.tap()
        field.typeText("mu3")
        app.buttons["pictures-check"].tap()
        XCTAssertTrue(app.staticTexts["pictures-outcome"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["pictures-outcome"].label.contains("Not quite"))
        XCTAssertEqual(app.staticTexts["pictures-score"].label, "0/1")
        shot(app, "pictures-pinyin-wrong")
        app.buttons["pictures-next-card"].tap()
        XCTAssertFalse(app.staticTexts["pictures-outcome"].exists, "a new card is unanswered")
        app.buttons["pictures-prev"].tap()
        // Back on the answered card: its answer shows and it cannot be scored again.
        XCTAssertTrue(app.staticTexts["pictures-outcome"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["pictures-outcome"].label.contains("Not quite"))
        XCTAssertEqual(app.staticTexts["pictures-score"].label, "0/1")
        XCTAssertFalse(app.buttons["pictures-check"].exists)
    }

    func testArrowsAndSwipeChangeTheCard() {
        let app = launch()
        let card = app.descendants(matching: .any)["pictures-card"]
        let first = card.label
        XCTAssertEqual(first, "Picture for radical 75")
        app.buttons["pictures-next"].tap()
        XCTAssertNotEqual(card.label, first)
        app.buttons["pictures-prev"].tap()
        XCTAssertEqual(card.label, first)
        card.swipeLeft()
        XCTAssertNotEqual(card.label, first)
        card.swipeRight()
        XCTAssertEqual(card.label, first)
    }

    func testWriteModeShowsCanvasAndClear() {
        let app = launch()
        chooseMode(app, "Write")
        let canvas = app.descendants(matching: .any)["pictures-canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["pictures-check"].isEnabled, "nothing drawn yet")
        let from = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        from.press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        XCTAssertTrue(app.buttons["pictures-check"].isEnabled)
        shot(app, "pictures-write")
        app.buttons["pictures-clear"].tap()
        XCTAssertFalse(app.buttons["pictures-check"].isEnabled)
    }

    func testTimedModeRunsOut() {
        let app = launch(["-picturesTimerEnabled", "YES", "-picturesTimerSeconds", "8"])
        XCTAssertTrue(app.staticTexts["pictures-countdown"].waitForExistence(timeout: 2))
        shot(app, "pictures-timer")
        let outcome = app.staticTexts["pictures-outcome"]
        XCTAssertTrue(outcome.waitForExistence(timeout: 20))
        XCTAssertTrue(outcome.label.contains("Time's up"))
        XCTAssertEqual(app.staticTexts["pictures-score"].label, "0/1")
        XCTAssertEqual(app.staticTexts["pictures-answer-char"].label, "木")
    }

    func testTimerPausesOnAnotherTab() {
        let app = launch(["-picturesTimerEnabled", "YES", "-picturesTimerSeconds", "8"])
        XCTAssertTrue(app.staticTexts["pictures-countdown"].waitForExistence(timeout: 2))
        app.tabBars.buttons["Break Down"].tap()
        sleep(12)                                  // longer than the limit
        app.tabBars.buttons["Pictures"].tap()
        XCTAssertFalse(app.staticTexts["pictures-outcome"].exists, "clock ran while off screen")
        XCTAssertTrue(app.buttons["key-ㄅ"].exists)
        XCTAssertTrue(app.staticTexts["pictures-outcome"].waitForExistence(timeout: 20))
    }

    func testPicturesTimerSettingsAreIndependentOfPractice() {
        let app = launch()
        XCTAssertFalse(app.staticTexts["pictures-countdown"].exists)
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["settings-pictures-timer-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 2))
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(app.descendants(matching: .any)["settings-pictures-timer-seconds"].label,
                       "Seconds per picture, 10")
        app.tabBars.buttons["Practice"].tap()
        XCTAssertFalse(app.staticTexts["practice-countdown"].exists, "Practice timer is its own setting")
        app.tabBars.buttons["Pictures"].tap()
        XCTAssertTrue(app.staticTexts["pictures-countdown"].waitForExistence(timeout: 2))
    }
}
