import StoreKitTest
import XCTest

/// The free trial and unlock, against a StoreKit test session (no dialogs, purchases succeed at once).
@MainActor
final class PaywallUITests: XCTestCase {
    private var session: SKTestSession!

    override func setUp() async throws {
        continueAfterFailure = false
        session = try SKTestSession(configurationFileNamed: "FlashChars")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
    }

    private func launch(_ args: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestResetSettings", "YES", "-uiTestRadical", "75"] + args
        app.launch()
        return app
    }

    private func openSettings(_ app: XCUIApplication) {
        let bar = app.tabBars.buttons["Settings"]
        (bar.exists ? bar : app.buttons["Settings"].firstMatch).tap()
    }

    func testFreshInstallShowsPaywallWithDisclosure() {
        let app = launch()
        let disclosure = app.staticTexts["paywall-disclosure"]
        XCTAssertTrue(disclosure.waitForExistence(timeout: 15))
        XCTAssertTrue(disclosure.label.contains("3 days"))
        XCTAssertTrue(disclosure.label.contains("$1.00"))
        XCTAssertTrue(app.buttons["paywall-start-trial"].exists)
        XCTAssertTrue(app.buttons["paywall-unlock"].label.contains("$1.00"))
        XCTAssertTrue(app.descendants(matching: .any)["paywall-privacy"].exists, "privacy policy link on the paywall")
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    func testStartingTheTrialOpensTheApp() {
        let app = launch()
        let start = app.buttons["paywall-start-trial"]
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        start.tap()
        let opened = app.tabBars.firstMatch.waitForExistence(timeout: 10)
        let debug = app.descendants(matching: .any)["paywall-debug"]
        XCTAssertTrue(opened, "StoreKit said: \(debug.exists ? debug.label : "-")")
        openSettings(app)
        let status = app.staticTexts["settings-trial-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.label.contains("days left"), status.label)
    }

    func testUnlockFromThePaywall() {
        let app = launch()
        let unlock = app.buttons["paywall-unlock"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 15))
        unlock.tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        openSettings(app)
        XCTAssertTrue(app.staticTexts["settings-trial-status"].label.contains("Unlocked"))
        let privacy = app.descendants(matching: .any)["settings-privacy"]
        for _ in 0..<5 where !privacy.isHittable { app.swipeUp() }
        XCTAssertTrue(privacy.exists, "privacy policy link in Settings")
    }

    func testExpiredShowsTheEndedPaywall() {
        let app = launch(["-uiTestEntitlement", "expired"])
        XCTAssertTrue(app.staticTexts["paywall-title"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.staticTexts["paywall-title"].label, "Your free trial has ended")
        XCTAssertTrue(app.buttons["paywall-unlock"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["paywall-disclosure"].label.contains("one-time $1.00"))
        XCTAssertTrue(app.buttons["paywall-restore"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["paywall-privacy"].exists, "privacy policy link after the trial ends")
        XCTAssertFalse(app.buttons["paywall-start-trial"].exists)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    func testRestoreAfterAPurchaseKeepsAccess() async throws {
        try await session.buyProduct(identifier: "flashchars.unlock")
        let app = launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
        openSettings(app)
        let restore = app.buttons["settings-restore"]
        XCTAssertFalse(restore.exists, "an unlocked app has nothing to restore")
        XCTAssertTrue(app.staticTexts["settings-trial-status"].label.contains("Unlocked"))
    }

    func testPurchaseMadeElsewhereUnlocksTheRunningApp() async throws {
        let app = launch()
        XCTAssertTrue(app.buttons["paywall-restore"].waitForExistence(timeout: 15))
        try await session.buyProduct(identifier: "flashchars.unlock")
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
    }

    func testRestoreWithNothingToRestoreSaysSo() {
        let app = launch()
        let restore = app.buttons["paywall-restore"]
        XCTAssertTrue(restore.waitForExistence(timeout: 15))
        restore.tap()
        XCTAssertTrue(app.staticTexts["paywall-message"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }
}
