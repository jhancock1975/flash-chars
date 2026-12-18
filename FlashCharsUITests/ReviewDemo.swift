import StoreKitTest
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

    /// iPhone has a tab bar; iPad's tabs sit along the top as plain buttons.
    private func open(_ app: XCUIApplication, _ tab: String) {
        let bar = app.tabBars.buttons[tab]
        (bar.exists ? bar : app.buttons[tab].firstMatch).tap()
    }

    /// One straight stroke in a square centred on the (wide) canvas, in unit coordinates,
    /// so the character keeps its proportions.
    private func stroke(_ canvas: XCUIElement, _ from: (Double, Double), _ to: (Double, Double)) {
        let f = canvas.frame
        let side = min(f.width, f.height) * 0.9
        let origin = canvas.coordinate(withNormalizedOffset: .zero)
        func point(_ p: (Double, Double)) -> XCUICoordinate {
            origin.withOffset(CGVector(dx: (f.width - side) / 2 + p.0 * side, dy: (f.height - side) / 2 + p.1 * side))
        }
        point(from).press(forDuration: 0.05, thenDragTo: point(to))
        pause(0.4)
    }

    func testWalkthrough() throws {
        // A fresh App Store account: the trial starts through the real purchase sheet.
        let session = try SKTestSession(configurationFileNamed: "FlashChars")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = false

        let app = XCUIApplication()
        app.launchArguments = ["-uiTestRadical", "75", "-uiTestResetSettings", "YES",
                               "-uiTestPictures", "85,86,75"]  // Practice: 木. Pictures: 水, 火, 木.
        app.launch()
        let start = app.buttons["paywall-start-trial"]
        // The test store can miss the very first request after an install; the paywall offers Retry.
        for _ in 0..<4 where !start.waitForExistence(timeout: 8) {
            if app.buttons["paywall-retry"].exists { app.buttons["paywall-retry"].tap() }
        }
        XCTAssertTrue(start.exists)
        pause(3)
        start.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let purchase = springboard.buttons["Purchase"]
        XCTAssertTrue(purchase.waitForExistence(timeout: 10))
        pause(2)
        purchase.tap()
        let ok = springboard.buttons["OK"]
        XCTAssertTrue(ok.waitForExistence(timeout: 10))
        pause(1.5)
        ok.tap()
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

        // Pictures: name what the picture shows, three ways.
        open(app, "Pictures")
        let card = app.descendants(matching: .any)["pictures-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        pause(2)
        tapKeys(app, ["ㄕ", "ㄨ", "ㄟ", "ˇ"])                 // 水, water
        app.buttons["pictures-check"].tap()
        XCTAssertTrue(app.staticTexts["pictures-outcome"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["pictures-outcome"].label.contains("Correct"))
        pause(2.5)
        card.swipeLeft()                                   // 火, fire
        pause(1.5)
        let mode = app.segmentedControls["pictures-mode"]
        mode.buttons["Pinyin"].tap()
        let pinyin = app.textFields["pictures-pinyin"]
        XCTAssertTrue(pinyin.waitForExistence(timeout: 2))
        pinyin.tap()
        pinyin.typeText("huo3")
        pause()
        pinyin.typeText("\n")
        XCTAssertTrue(app.staticTexts["pictures-outcome"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["pictures-outcome"].label.contains("Correct"))
        pause(2.5)
        app.buttons["pictures-next"].tap()                 // 木, tree: trace it
        pause(1.5)
        mode.buttons["Write"].tap()
        let canvas = app.descendants(matching: .any)["pictures-canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 2))
        pause()
        stroke(canvas, (0.15, 0.35), (0.85, 0.35))
        stroke(canvas, (0.5, 0.1), (0.5, 0.92))
        stroke(canvas, (0.48, 0.38), (0.15, 0.78))
        stroke(canvas, (0.52, 0.38), (0.85, 0.78))
        app.buttons["pictures-check"].tap()
        XCTAssertTrue(app.staticTexts["pictures-outcome"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["pictures-outcome"].label.contains("Correct"), "the traced 木")
        pause(3)
        card.swipeLeft()
        pause(1.5)
        card.swipeLeft()
        pause(1.5)

        // Break Down: type a character.
        open(app, "Break Down")
        let field = app.textFields["decompose-input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        pause()
        field.tap()
        field.typeText("學")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        field.typeText("\n")
        pause(4)

        // A whole phrase.
        app.buttons["Clear"].tap()
        pause()
        // Typed, not pasted: Paste would show whatever is on the phone's clipboard.
        field.tap()
        field.typeText("我愛台灣")
        XCTAssertTrue(app.staticTexts["decompose-root"].waitForExistence(timeout: 10))
        field.typeText("\n")
        pause(3)
        app.swipeUp()
        pause(2.5)

        // Camera: label what the camera sees; tap a label to break the word down.
        // On a phone the first visit asks for camera access.
        open(app, "Camera")
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 4) { pause(); allow.tap() }
        let chip = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'camera-label-'")).firstMatch
        if chip.waitForExistence(timeout: 20) {
            pause(4)
            chip.tap()
            XCTAssertTrue(app.descendants(matching: .any)["decompose-root"].waitForExistence(timeout: 5))
            pause(3.5)
        }

        // Settings: timed mode and seconds per radical.
        open(app, "Settings")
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
        XCTAssertTrue(app.staticTexts["settings-trial-status"].label.contains("left"))
        app.swipeDown()
        pause(3)
        open(app, "Practice")
        XCTAssertTrue(app.staticTexts["practice-countdown"].waitForExistence(timeout: 3))
        pause(3)
    }
}
