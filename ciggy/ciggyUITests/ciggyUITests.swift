import XCTest

final class ciggyUITests: XCTestCase {

    override func setUp() async throws {
        continueAfterFailure = false
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
    }

    override func tearDownWithError() throws {
    }

    @MainActor
    func testExample() throws {
        let app = XCUIApplication()
        app.launch()
    }

    @MainActor
    func testTrackingDetailsAreReachableFromSettings() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertFalse(app.buttons["check-watch-history"].exists)
        openSettings(app)
        let details = app.buttons["tracking-details-link"]
        details.reveal(maxAttempts: 8) { app.swipeUp() }
        XCTAssertTrue(details.isHittable)
        details.tap()
        XCTAssertTrue(app.navigationBars["Tracking details"].waitForExistence(timeout: 5))
        let check = app.buttons["check-watch-history"]
        XCTAssertTrue(check.waitForExistence(timeout: 5))
        capture(app, name: "Tracking details in Settings")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        closeSettings(app)
        openManualLog(app)
        XCTAssertTrue(app.buttons["save-phone-log"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testHistoricalDetectionPreview() throws {
        let app = XCUIApplication()
        app.launch()

        openSettings(app)
        let previewButton = app.buttons["Preview 6 detected in 8 hours"]
        previewButton.reveal(maxAttempts: 5) {
            app.swipeUp()
        }
        XCTAssertTrue(previewButton.isHittable)
        previewButton.tap()

        closeSettings(app)
        let detection = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "cigarettes detected today")).firstMatch
        detection.reveal(maxAttempts: 8) { app.swipeUp() }
        XCTAssertTrue(detection.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Accurate"].exists)
        XCTAssertTrue(app.buttons["Adjust count"].exists)
        XCTAssertTrue(app.staticTexts["Motion start → counted time"].firstMatch.exists)
        let inspect = app.buttons["inspect-review-motion"].firstMatch
        inspect.reveal(maxAttempts: 8) { app.swipeUp() }
        XCTAssertTrue(inspect.isHittable)
        capture(app, name: "Individual detection windows and motion review")
        inspect.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 20), "The private dashboard opens in an in-app Safari browser.")
        app.buttons["Done"].tap()
        XCTAssertTrue(inspect.waitForExistence(timeout: 5))
    }

    @MainActor
    func testCalibrationRequiresExplicitConsentAndPairing() throws {
        let app = XCUIApplication()
        app.launch()
        openSettings(app)
        let calibration = app.buttons["calibration-settings-link"]
        calibration.reveal(maxAttempts: 8) { app.swipeUp() }
        XCTAssertTrue(calibration.isHittable)
        calibration.tap()
        let consent = app.switches["I agree to share my motion for calibration"]
        consent.reveal(maxAttempts: 8) { app.swipeUp() }
        XCTAssertTrue(consent.waitForExistence(timeout: 3))
        XCTAssertEqual(consent.value as? String, "0")
        let pair = app.buttons["Pair and start sharing"]
        XCTAssertTrue(pair.exists)
        XCTAssertFalse(pair.isEnabled, "An empty pairing or absent consent must never start sharing.")
    }

    @MainActor
    func testHistoricalCorrectionPersistsAcrossRelaunch() throws {
        let app = XCUIApplication()
        app.launch()
        openSettings(app)
        let preview = app.buttons["Preview 6 detected in 8 hours"]
        preview.reveal(maxAttempts: 8) { app.swipeUp() }
        XCTAssertTrue(preview.isHittable)
        preview.tap()
        closeSettings(app)

        let total = app.descendants(matching: .any)["today-count"].firstMatch
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        let countBefore = try XCTUnwrap(Int(total.label.split(separator: " ").first ?? ""))
        let adjust = app.buttons["Adjust count"].firstMatch
        var reviewingEarlierDay = false
        let earlier = app.buttons["Earlier days"]
        adjust.reveal(maxAttempts: 10) {
            if !adjust.exists && earlier.isHittable {
                earlier.tap()
                reviewingEarlierDay = true
            } else { app.swipeUp() }
        }
        XCTAssertTrue(adjust.isHittable)
        adjust.tap()

        let stepper = app.steppers["review-count-stepper"]
        XCTAssertTrue(stepper.waitForExistence(timeout: 3))
        let originalCount = try XCTUnwrap(Int(stepper.value as? String ?? ""))
        XCTAssertGreaterThan(originalCount, 0)
        stepper.buttons["review-count-stepper-Decrement"].tap()
        XCTAssertEqual(stepper.value as? String, "\(originalCount - 1)")
        let save = app.buttons["save-review-correction"]
        save.reveal(maxAttempts: 5) { app.swipeUp() }
        save.tap()

        XCTAssertTrue(stepper.waitForNonExistence(timeout: 5), "A successful durable correction dismisses its sheet.")
        total.reveal(maxAttempts: 10) { app.swipeDown() }
        let expected = "\(countBefore - (reviewingEarlierDay ? 0 : 1)) cigarettes today"
        expectation(for: NSPredicate(format: "label == %@", expected), evaluatedWith: total)
        waitForExpectations(timeout: 5)
        app.terminate()
        app.launch()
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertEqual(total.label, expected)
        if reviewingEarlierDay {
            earlier.reveal(maxAttempts: 10) { app.swipeUp() }
            XCTAssertTrue(earlier.isHittable)
            earlier.tap()
        }
        let decision = app.staticTexts["Count adjusted to \(originalCount - 1)"].firstMatch
        decision.reveal(maxAttempts: 10) { app.swipeUp() }
        XCTAssertTrue(decision.isHittable, "The saved review correction must survive relaunch.")
    }

    @MainActor
    func testPhoneLoggingAndUndo() throws {
        let app = XCUIApplication()
        app.launch()
        let count = app.descendants(matching: .any)["today-count"].firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        let initialLabel = count.label
        let initialCount = try XCTUnwrap(Int(initialLabel.split(separator: " ").first ?? ""))

        openManualLog(app)
        XCTAssertTrue(app.buttons["save-phone-log"].waitForExistence(timeout: 3))
        app.buttons["save-phone-log"].tap()
        let undo = app.buttons["undo-phone-log"]
        undo.reveal(maxAttempts: 8) { app.swipeDown() }
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        XCTAssertEqual(count.label, "\(initialCount + 1) cigarettes today")

        app.buttons["undo-phone-log"].tap()
        XCTAssertEqual(count.label, initialLabel)
        app.terminate()
        app.launch()
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertEqual(count.label, initialLabel)
    }

    @MainActor
    func testCancelPhoneLogDoesNotChangeCount() throws {
        let app = XCUIApplication()
        app.launch()
        let count = app.descendants(matching: .any)["today-count"].firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        let initialLabel = count.label
        openManualLog(app)
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
        XCTAssertEqual(count.label, initialLabel)
    }

    @MainActor
    func testBrandScreensAndGoalPersistence() throws {
        let app = XCUIApplication()
        app.launch()
        capture(app, name: "Today")
        app.tabBars.buttons["Reports"].tap()
        XCTAssertTrue(app.staticTexts["The receipts are in."].waitForExistence(timeout: 3))
        capture(app, name: "Reports")
        app.tabBars.buttons["Goals"].tap()
        let value = app.staticTexts["daily-limit-value"]
        XCTAssertTrue(value.waitForExistence(timeout: 3))
        let initialLimit = try XCTUnwrap(Int(value.label))
        let increasing = initialLimit < 100
        app.buttons[increasing ? "Increase daily limit" : "Decrease daily limit"].tap()
        let changedLimit = initialLimit + (increasing ? 1 : -1)
        XCTAssertEqual(value.label, "\(changedLimit)")
        capture(app, name: "Goals")
        let save = app.buttons["Save my goals"]
        save.reveal(maxAttempts: 6) { app.swipeUp() }
        XCTAssertTrue(save.isHittable)
        save.tap()
        app.terminate()
        app.launch()
        app.tabBars.buttons["Goals"].tap()
        XCTAssertTrue(value.waitForExistence(timeout: 3))
        XCTAssertEqual(value.label, "\(changedLimit)")
        app.buttons[increasing ? "Decrease daily limit" : "Increase daily limit"].tap()
        save.reveal(maxAttempts: 6) { app.swipeUp() }
        save.tap()
        openSettings(app)
        XCTAssertTrue(app.staticTexts["Management has notes."].waitForExistence(timeout: 3))
        capture(app, name: "Settings")
    }

    @MainActor
    func testGoalSaveReflectsDraftAndRevertingIt() throws {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Goals"].tap()
        let save = app.buttons["Save my goals"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        let value = app.staticTexts["daily-limit-value"]
        let limit = try XCTUnwrap(Int(value.label))
        let increase = app.buttons["Increase daily limit"]
        let decrease = app.buttons["Decrease daily limit"]
        (limit < 100 ? increase : decrease).tap()
        XCTAssertTrue(save.isEnabled)
        (limit < 100 ? decrease : increase).tap()
        XCTAssertFalse(save.isEnabled)
    }

    @MainActor
    func testDailyBreakdownTracksRangeAndManualLog() throws {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Reports"].tap()
        let total = app.staticTexts["report-total"]
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        let previousTotal = try XCTUnwrap(Int(total.label.split(separator: " ").first ?? ""))
        app.tabBars.buttons["Today"].tap()
        openManualLog(app)
        app.buttons["save-phone-log"].tap()
        XCTAssertTrue(app.buttons["undo-phone-log"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Reports"].tap()
        XCTAssertEqual(total.label, "\(previousTotal + 1) logged")
        let detail = app.staticTexts["report-day-detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
        let hint = detail.label
        let center = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.frame.midX, dy: detail.frame.maxY + 60))
        center.tap()
        XCTAssertNotEqual(detail.label, hint, "A tap must leave the day and count visible after release.")
        let disclosure = app.buttons["Daily breakdown"]
        disclosure.reveal(maxAttempts: 5) { app.swipeUp() }
        disclosure.tap()
        let days = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'report-day-row-'"))
        XCTAssertEqual(days.count, 7)
        let range = app.segmentedControls["report-range-picker"]
        range.reveal(maxAttempts: 5) { app.swipeDown() }
        range.buttons["30 days"].tap()
        XCTAssertEqual(days.count, 30)
        XCTAssertEqual(detail.label, hint)
        app.tabBars.buttons["Today"].tap()
        let undo = app.buttons["undo-phone-log"]
        undo.reveal(maxAttempts: 5) { app.swipeDown() }
        undo.tap()
    }

    @MainActor
    func testLargeTextCanReachPhoneLogging() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let log = app.buttons["phone-log-button"]
        let pane = app.scrollViews["compact-pane"]
        XCTAssertTrue(pane.waitForExistence(timeout: 5))
        scrollTo(log, in: pane)
        XCTAssertTrue(log.isHittable)
        XCTAssertTrue(pane.frame.insetBy(dx: 0, dy: 12).contains(log.frame))
        capture(app, name: "Today with large text")
        log.tap()
        XCTAssertTrue(app.buttons["save-phone-log"].waitForExistence(timeout: 3))
        capture(app, name: "Log with large text")
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testAppearanceSwitchesImmediatelyAndPersists() throws {
        let app = XCUIApplication()
        app.launch()
        openSettings(app)
        let appearance = app.segmentedControls["appearance-picker"]
        XCTAssertTrue(appearance.waitForExistence(timeout: 5))
        appearance.buttons["Cream"].tap()
        XCTAssertTrue(appearance.buttons["Cream"].isSelected)
        capture(app, name: "Cream settings")

        appearance.buttons["Dark"].tap()
        XCTAssertTrue(appearance.buttons["Dark"].isSelected)
        closeSettings(app)
        capture(app, name: "Dark Today")
        app.terminate()
        app.launch()
        openSettings(app)
        XCTAssertTrue(appearance.waitForExistence(timeout: 5))
        XCTAssertTrue(appearance.buttons["Dark"].isSelected)

        appearance.buttons["Follow System"].tap()
        app.terminate()
        app.launch()
        openSettings(app)
        XCTAssertTrue(appearance.waitForExistence(timeout: 5))
        XCTAssertTrue(appearance.buttons["Follow System"].isSelected)
        appearance.buttons["Cream"].tap()
        closeSettings(app)
        capture(app, name: "Cream Today")
    }

    @MainActor
    func testProfileIsTheOnlySettingsEntryAndManualLogIsSecondary() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertFalse(app.tabBars.buttons["Settings"].exists)
        XCTAssertEqual(app.tabBars.buttons.count, 4)
        XCTAssertTrue(app.tabBars.buttons["League"].exists)
        XCTAssertTrue(app.buttons["phone-profile-button"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Log a cigarette"].exists)
        openSettings(app)
        XCTAssertTrue(app.staticTexts["Management has notes."].waitForExistence(timeout: 3))
        closeSettings(app)
        openManualLog(app)
        XCTAssertTrue(app.buttons["save-phone-log"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testTodayAndLogDeepLinksReturnFromProfile() throws {
        let app = XCUIApplication()
        app.launch()
        openSettings(app)
        app.open(try XCTUnwrap(URL(string: "ciggy://today")))
        XCTAssertTrue(app.buttons["phone-profile-button"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Settings"].exists)
        openSettings(app)
        app.open(try XCTUnwrap(URL(string: "ciggy://log")))
        XCTAssertTrue(app.buttons["save-phone-log"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["phone-profile-button"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Settings"].exists)
    }

    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        app.tabBars.buttons["Today"].tap()
        let profile = app.buttons["phone-profile-button"]
        profile.reveal(maxAttempts: 8) { app.swipeDown() }
        XCTAssertTrue(profile.waitForExistence(timeout: 5))
        profile.tap()
    }

    @MainActor
    private func closeSettings(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 3))
        back.tap()
    }

    @MainActor
    private func scrollTo(_ target: XCUIElement, in pane: XCUIElement) {
        for _ in 0..<40 {
            let targetFrame = target.frame
            let viewport = pane.frame.insetBy(dx: 0, dy: 12)
            if viewport.contains(targetFrame), target.isHittable { return }
            let start = pane.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
            let end = pane.coordinate(withNormalizedOffset: CGVector(
                dx: 0.85, dy: targetFrame.midY < viewport.minY ? 0.7 : 0.3
            ))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        }
    }

    @MainActor
    private func openManualLog(_ app: XCUIApplication) {
        let log = app.buttons["phone-log-button"]
        log.reveal(maxAttempts: 10) { app.swipeUp() }
        XCTAssertTrue(log.isHittable)
        log.tap()
    }

    @MainActor
    private func capture(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testLiveActivityStartsSurvivesRelaunchAndStops() throws {
        let app = XCUIApplication()
        app.launch()
        let button = app.buttons["live-activity-button"]
        button.reveal(maxAttempts: 8) { app.swipeUp() }
        XCTAssertTrue(button.isHittable)
        if button.label == "Stop Live Activity" { button.tap() }
        XCTAssertTrue(app.buttons["Start Live Activity"].waitForExistence(timeout: 5))
        button.tap()
        let stop = app.buttons["Stop Live Activity"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        stop.reveal(maxAttempts: 8) { app.swipeUp() }
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        capture(app, name: "Live Activity controls")
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(springboard.icons["ciggy"].waitForExistence(timeout: 5))
        let island = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        island.name = "Dynamic Island"
        island.lifetime = .keepAlways
        add(island)
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        let resumedButton = app.buttons.matching(identifier: "live-activity-button").firstMatch
        let ready = NSPredicate(format: "isHittable == true AND isEnabled == true")
        expectation(for: ready, evaluatedWith: resumedButton)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(resumedButton.label, "Stop Live Activity")
        resumedButton.tap()
        XCTAssertTrue(app.buttons["Start Live Activity"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
