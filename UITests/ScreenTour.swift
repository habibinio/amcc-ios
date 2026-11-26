import XCTest

/// Walks every screen and state of the app in demo mode (sample data, no
/// network) and keeps a screenshot of each, named "NN-screen". The app is
/// light-only, so there is one pass, on a current iPhone; CI can add a
/// shorter pass on an iPhone SE.
///
/// It reads these from the test runner's environment (xcodebuild passes
/// TEST_RUNNER_<NAME> through as <NAME>):
///
///     AMCC_TOUR             "short" for the small-screen subset
///     AMCC_DEVICE_TAG       added to every name, e.g. "se"
///     AMCC_SCREENSHOT_DIR   also write each PNG straight into this folder
final class ScreenTour: XCTestCase {
    private var app: XCUIApplication!
    private let env = ProcessInfo.processInfo.environment

    private var isShortTour: Bool { env["AMCC_TOUR"] == "short" }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - One launch per test

    @MainActor
    func test01SignIn() throws {
        launch("signIn")
        XCTAssert(app.textFields.firstMatch.waitForExistence(timeout: 20), "the sign-in form")
        shot("01-signin")
        if isShortTour { return }

        button("Sign in").tap()
        XCTAssert(text(containing: "Enter your email").waitForExistence(timeout: 5), "the empty-form error")
        shot("02-signin-error")
    }

    @MainActor
    func test02NotLinked() throws {
        try XCTSkipIf(isShortTour, "not in the short tour")
        launch("notLinked")
        XCTAssert(text(containing: "linked to a membership").waitForExistence(timeout: 20), "the not-linked screen")
        shot("03-not-linked")
    }

    @MainActor
    func test03MemberTour() throws {
        launch("home")
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 20), "the tab bar")
        noteSampleMarker()

        // Home
        shot("04-home")
        app.swipeUp()
        shot("05-home-bottom")

        // Schedule
        tab("Schedule")
        XCTAssert(button("Next week").waitForExistence(timeout: 5), "the week stepper")
        shot("06-schedule-today")
        if !isShortTour {
            buttonStarting("Sunday").tap()
            shot("07-schedule-sunday")
            openSheet(buttonContaining("Open Swim"))
            shot("08-session-detail")
            closeSheet()
            button("Next week").tap()
            shot("09-schedule-next-week")
        }

        // Card, family, membership, About, sign-out
        tab("Card")
        XCTAssert(text(containing: "Sample Member").waitForExistence(timeout: 5), "the member card")
        shot("10-card")
        if !isShortTour {
            buttonStarting("Everyone on this card").tap()
            app.swipeUp(velocity: .slow)
            shot("11-card-family")
            openSheet(buttonContaining("Sample Child"))
            shot("12-household-sheet")
            closeSheet()
        }
        app.swipeUp()
        app.swipeUp()
        shot("13-card-account")
        if !isShortTour {
            openSheet(buttonContaining("adults"))
            shot("14-membership-sheet")
            closeSheet()

            buttonContaining("About the centre").tap()
            XCTAssert(app.navigationBars.firstMatch.waitForExistence(timeout: 5), "the About screen")
            shot("15-about")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssert(buttonContaining("About the centre").waitForExistence(timeout: 5), "back on the card")

            button("Sign out").tap()
            XCTAssert(text(containing: "saved card is removed").waitForExistence(timeout: 5), "the sign-out dialog")
            shot("16-signout-confirm")
            let cancel = button("Cancel")
            if cancel.exists {
                cancel.tap()
            } else {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
            }
        }

        // Notices
        tab("Notices")
        let notice = buttonContaining("Aqua Fit is filling up")
        XCTAssert(notice.waitForExistence(timeout: 5), "the notices list")
        shot("17-notices")
        openSheet(notice)
        shot("18-notice-open")
    }

    @MainActor
    func test04OfflineCard() throws {
        try XCTSkipIf(isShortTour, "not in the short tour")
        launch("offline")
        XCTAssert(text(containing: "No signal").waitForExistence(timeout: 20), "the saved card")
        shot("19-card-offline")
    }

    @MainActor
    func test05NoCardNumber() throws {
        try XCTSkipIf(isShortTour, "not in the short tour")
        launch("noCard")
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 20), "the tab bar")
        tab("Card")
        XCTAssert(button("Get my card number").waitForExistence(timeout: 5), "the card-number button")
        shot("20-card-no-number")
    }

    // MARK: - Helpers

    @MainActor
    private func launch(_ screen: String) {
        app = XCUIApplication()
        app.launchArguments = ["-AMCCDemo", "YES", "-AMCCDemoScreen", screen]
        app.launch()
    }

    /// Saves the whole screen (status bar and all) as an attachment kept even
    /// when the test passes, and as a PNG in AMCC_SCREENSHOT_DIR.
    @MainActor
    private func shot(_ screen: String) {
        Thread.sleep(forTimeInterval: 0.9) // let sheets and scrolling settle
        let name = [screen, env["AMCC_DEVICE_TAG"] ?? ""]
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let folder = env["AMCC_SCREENSHOT_DIR"], !folder.isEmpty {
            try? png.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
        }
    }

    /// The "Sample data" tag lives in a window of its own; say so in the log
    /// if the accessibility tree does not show it (the screenshots still do).
    @MainActor
    private func noteSampleMarker() {
        if !app.descendants(matching: .any)["sample-data-marker"].waitForExistence(timeout: 3) {
            print("note: the sample-data marker is not in the accessibility tree")
        }
    }

    @MainActor
    private func tab(_ name: String) {
        let item = app.tabBars.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", name)).firstMatch
        XCTAssert(item.waitForExistence(timeout: 5), "the \(name) tab")
        item.tap()
    }

    @MainActor
    private func openSheet(_ trigger: XCUIElement) {
        XCTAssert(trigger.waitForExistence(timeout: 5), "\(trigger)")
        trigger.tap()
        XCTAssert(button("Close").waitForExistence(timeout: 5), "the sheet")
    }

    @MainActor
    private func closeSheet() {
        let close = button("Close")
        close.tap()
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: close)
        wait(for: [gone], timeout: 5)
    }

    @MainActor
    private func button(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
    }

    @MainActor
    private func buttonStarting(_ text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", text)).firstMatch
    }

    @MainActor
    private func buttonContaining(_ text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @MainActor
    private func text(containing text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }
}
