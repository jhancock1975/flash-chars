import XCTest

@MainActor
final class FlashCharsUITests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    private func launch(_ args: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // 木 (radical 75, ㄇㄨˋ) every time, timer off unless a test turns it on.
        app.launchArguments = ["-uiTestEntitlement", "unlocked", "-uiTestRadical", "75", "-uiTestResetSettings", "YES"] + args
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
        XCTAssertFalse(app.staticTexts["practice-countdown"].exists, "timer is off by default")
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

    /// Parts with no Unicode character are drawn, not shown as empty boxes.
    func testUnencodedPartsArePictured() {
        let app = launch()
        app.tabBars.buttons["Break Down"].tap()
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        for (i, ch) in ["監", "愛"].enumerated() {
            field.tap()
            if i > 0 { app.buttons["Clear"].tap() }
            field.typeText(ch)
            XCTAssertTrue(app.descendants(matching: .any)["component-unencoded"].waitForExistence(timeout: 5))
            field.typeText("\n")  // put the keyboard away
            XCTAssertFalse(app.images["square.dashed"].exists)
            shot(app, "breakdown-unencoded-\(ch)")
        }
    }

    /// 鄉 is 乡, 皀 (the food vessel) and 阝; 艮 holds 𢀳, which Apple's fonts lack.
    func testFoodVesselAndRareParts() {
        let app = launch()
        app.tabBars.buttons["Break Down"].tap()
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        for (i, (ch, part)) in [("鄉", "皀"), ("艮", "𢀳"), ("姬", "𦣞")].enumerated() {
            if i > 0 { app.buttons["Clear"].tap() }
            field.tap()
            field.typeText(ch)
            XCTAssertTrue(app.descendants(matching: .any)["component-\(part)"].firstMatch.waitForExistence(timeout: 5))
            field.typeText("\n")
            shot(app, "breakdown-parts-\(ch)")
        }
    }

    func testSettingsTurnOnTimerAndSetSeconds() {
        let app = launch()
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["settings-timer-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 2))
        toggle.switches.firstMatch.tap()
        let stepper = app.descendants(matching: .any)["settings-timer-seconds"]
        let down = app.buttons["Seconds per radical, 10-Decrement"].exists
            ? app.buttons["Seconds per radical, 10-Decrement"] : stepper.buttons.element(boundBy: 0)
        for _ in 0..<2 { down.tap() }
        XCTAssertEqual(stepper.label, "Seconds per radical, 8")
        shot(app, "settings-timed-8")
        app.tabBars.buttons["Practice"].tap()
        let countdown = app.staticTexts["practice-countdown"]
        XCTAssertTrue(countdown.waitForExistence(timeout: 2))
        // A fresh 8-second clock started on return; XCUITest's queries can take seconds on a busy Mac.
        XCTAssertFalse(app.staticTexts["practice-outcome"].exists)
        XCTAssertTrue(["8 s", "7 s", "6 s", "5 s", "4 s", "3 s"].contains(countdown.label), countdown.label)
        XCTAssertTrue(app.staticTexts["practice-outcome"].waitForExistence(timeout: 12))
        XCTAssertTrue(app.staticTexts["practice-outcome"].label.contains("Time's up"))
    }

    func testTimerPausesOnAnotherTab() {
        let app = launch(["-timerEnabled", "YES", "-timerSeconds", "8"])
        XCTAssertTrue(app.staticTexts["practice-countdown"].waitForExistence(timeout: 2))
        app.tabBars.buttons["Break Down"].tap()
        XCTAssertFalse(app.staticTexts["practice-outcome"].exists, "ran out before leaving")
        sleep(10)                                  // longer than the limit
        app.tabBars.buttons["Practice"].tap()
        XCTAssertFalse(app.staticTexts["practice-outcome"].exists, "clock ran while off screen")
        XCTAssertTrue(app.buttons["key-ㄅ"].exists)
        shot(app, "timer-resumed")
        XCTAssertTrue(app.staticTexts["practice-outcome"].waitForExistence(timeout: 10))
    }

    func testPasteButtonBreaksDownAPhrase() {
        #if os(iOS)
        UIPasteboard.general.string = "我愛台灣"
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("我愛台灣", forType: .string)
        #endif
        let app = launch()
        app.tabBars.buttons["Break Down"].tap()
        let paste = app.buttons["Paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        paste.tap()
        XCTAssertEqual(app.textFields["decompose-input"].value as? String, "我愛台灣")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        shot(app, "paste-phrase")
    }

    func testRareComponentsRender() {
        let app = launch()
        app.tabBars.buttons["Break Down"].tap()
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        for (i, ch) in ["學", "劉", "聽", "木", "一"].enumerated() {
            if i > 0 { app.buttons["Clear"].tap() }
            field.tap()
            field.typeText(ch)
            XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
            field.typeText("\n")                   // Done: hide the keyboard
            shot(app, "render-\(ch)")
        }
    }
}
