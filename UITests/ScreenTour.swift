import XCTest

/// Walks every screen and state of the app in demo mode (sample data, no
/// network) and keeps a screenshot of each, named "NN-screen". The app is
/// light-only, so there is one pass, on a current iPhone; CI can add a
/// shorter pass on an iPhone SE, and the App Store set on the largest iPhone.
///
/// It reads these from the test runner's environment (xcodebuild passes
/// TEST_RUNNER_<NAME> through as <NAME>):
///
///     AMCC_TOUR             "full" (default), "short" for the small-screen
///                           subset, "store" for the App Store screenshots only
///     AMCC_DEVICE_TAG       added to every name, e.g. "se"
///     AMCC_SCREENSHOT_DIR   also write each PNG (and the accessibility
///                           report) straight into this folder
final class ScreenTour: XCTestCase {
    private var app: XCUIApplication!
    private let env = ProcessInfo.processInfo.environment

    private var isShortTour: Bool { env["AMCC_TOUR"] == "short" }
    private var isStoreTour: Bool { env["AMCC_TOUR"] == "store" }

    /// The largest accessibility text size, for the Dynamic Type pass.
    private let largeText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - One launch per test

    @MainActor
    func test01SignIn() throws {
        try XCTSkipIf(isStoreTour, "not in the store set")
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
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("notLinked")
        XCTAssert(text(containing: "linked to a membership").waitForExistence(timeout: 20), "the not-linked screen")
        shot("03-not-linked")
    }

    @MainActor
    func test03MemberTour() throws {
        try XCTSkipIf(isStoreTour, "not in the store set")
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
            app.swipeUp()
            shot("15b-about-links")
            app.swipeUp()
            shot("15c-about-bottom")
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
        XCTAssertFalse(buttonContaining("Staff rota").exists, "a staff-only notice never reaches a member")
        shot("17-notices")
        openSheet(notice)
        shot("18-notice-open")
    }

    @MainActor
    func test04OfflineCard() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("offline")
        XCTAssert(text(containing: "No signal").waitForExistence(timeout: 20), "the saved card")
        shot("19-card-offline")
    }

    @MainActor
    func test05NoCardNumber() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("noCard")
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 20), "the tab bar")
        tab("Card")
        XCTAssert(button("Get my card number").waitForExistence(timeout: 5), "the card-number button")
        shot("20-card-no-number")
    }

    /// Card -> Delete my account -> confirm -> "Request sent" -> Done signs out.
    @MainActor
    func test06DeleteAccount() throws {
        try XCTSkipIf(isStoreTour, "not in the store set")
        launch("home")
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 20), "the tab bar")
        tab("Card")
        let row = buttonContaining("Delete my account")
        XCTAssert(row.waitForExistence(timeout: 5), "the Delete my account row")
        scrollUntilHittable(row)
        row.tap()

        XCTAssert(text(containing: "This asks the centre").waitForExistence(timeout: 5), "the explanation")
        shot("21-delete-account")
        let send = app.buttons["delete-account-send"]
        XCTAssert(send.waitForExistence(timeout: 5), "the red button")
        scrollUntilHittable(send)
        send.tap()

        XCTAssert(text(containing: "Delete your AMCC account?").waitForExistence(timeout: 5), "the confirmation")
        shot("22-delete-confirm")
        let confirm = app.sheets.buttons["Delete my account"].exists
            ? app.sheets.buttons["Delete my account"]
            : (app.buttons.matching(NSPredicate(format: "label ==[c] %@", "Delete my account")).allElementsBoundByIndex.last ?? button("Delete my account"))
        confirm.tap()

        XCTAssert(text(containing: "Request sent").waitForExistence(timeout: 10), "the confirmation screen")
        shot("23-delete-sent")
        if isShortTour { return }
        button("Done").tap()
        XCTAssert(app.textFields.firstMatch.waitForExistence(timeout: 10), "signed out: the sign-in form")
        shot("24-after-delete")
    }

    @MainActor
    func test07LoadFailed() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("loadFailed")
        XCTAssert(text(containing: "Could not load your membership").waitForExistence(timeout: 20), "the could-not-load screen")
        shot("25-load-failed")
        button("Try again").tap()
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 10), "Try again opens the app")
    }

    /// A policy page in the in-app browser (needs the runner's network).
    @MainActor
    func test08PolicyPage() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("signIn")
        let privacy = button("Privacy Policy")
        XCTAssert(privacy.waitForExistence(timeout: 20), "the footer link")
        privacy.tap()
        // Safari's view loads the live page; give it a moment, then photograph
        // whatever it shows (a failure to load would show in the picture).
        _ = app.webViews.firstMatch.waitForExistence(timeout: 15)
        Thread.sleep(forTimeInterval: 3)
        shot("26-privacy-policy")
    }

    /// The main screens at the largest accessibility text size.
    @MainActor
    func test09LargeText() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("home", extra: largeText)
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 20), "the tab bar")
        shot("30-large-home")
        tab("Schedule")
        shot("31-large-schedule")
        tab("Card")
        shot("32-large-card")
        app.swipeUp()
        app.swipeUp()
        shot("33-large-card-account")
        tab("Notices")
        shot("34-large-notices")

        launch("signIn", extra: largeText)
        XCTAssert(app.textFields.firstMatch.waitForExistence(timeout: 20), "the sign-in form")
        shot("35-large-signin")
    }

    /// Xcode's accessibility audit on every tab and the sign-in form. It never
    /// fails the tour: every issue goes into accessibility-audit.txt (in the
    /// screenshots artifact), to be read and fixed.
    @MainActor
    func test10AccessibilityAudit() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        var report: [String] = []
        func audit(_ screen: String) {
            do {
                try app.performAccessibilityAudit { issue in
                    let element = issue.element.map { "\($0.elementType.rawValue) '\($0.label)'" } ?? "-"
                    report.append("\(screen)\t\(issue.auditType.rawValue)\t\(issue.compactDescription)\t\(element)")
                    return true // recorded, not a failure
                }
            } catch {
                report.append("\(screen)\taudit could not run: \(error)")
            }
        }

        launch("signIn")
        XCTAssert(app.textFields.firstMatch.waitForExistence(timeout: 20), "the sign-in form")
        audit("sign-in")

        launch("home")
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 20), "the tab bar")
        audit("home")
        for name in ["Schedule", "Card", "Notices"] {
            tab(name)
            Thread.sleep(forTimeInterval: 0.6)
            audit(name.lowercased())
        }

        let text = (["screen\taudit type\tissue\telement"] + report).joined(separator: "\n")
        print("Accessibility audit: \(report.count) issue(s)\n\(text)")
        let attachment = XCTAttachment(string: text)
        attachment.name = "accessibility-audit.txt"
        attachment.lifetime = .keepAlways
        add(attachment)
        if let folder = env["AMCC_SCREENSHOT_DIR"], !folder.isEmpty {
            try? text.write(to: URL(fileURLWithPath: folder).appendingPathComponent("accessibility-audit.txt"),
                            atomically: true, encoding: .utf8)
        }
    }

    /// The App Store set: no "Sample data" tag (the names still say Sample),
    /// on the largest iPhone, so the PNGs are the size App Store Connect asks for.
    @MainActor
    func test11StoreScreens() throws {
        try XCTSkipUnless(isStoreTour, "store set only")
        launch("home", extra: ["-AMCCDemoTag", "NO"])
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 20), "the tab bar")
        shot("store-1-home")
        tab("Schedule")
        XCTAssert(button("Next week").waitForExistence(timeout: 5), "the week stepper")
        shot("store-2-schedule")
        tab("Card")
        XCTAssert(text(containing: "Sample Member").waitForExistence(timeout: 5), "the member card")
        shot("store-3-card")
        buttonStarting("Everyone on this card").tap()
        app.swipeUp(velocity: .slow)
        shot("store-4-family")
        tab("Notices")
        XCTAssert(buttonContaining("Aqua Fit").waitForExistence(timeout: 5), "the notices")
        shot("store-5-notices")

        launch("signIn", extra: ["-AMCCDemoTag", "NO"])
        XCTAssert(app.textFields.firstMatch.waitForExistence(timeout: 20), "the sign-in form")
        shot("store-6-signin")
    }

    // MARK: - Helpers

    @MainActor
    private func launch(_ screen: String, extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-AMCCDemo", "YES", "-AMCCDemoScreen", screen] + extra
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

    /// Swipes up (at most five times) until element can be tapped.
    @MainActor
    private func scrollUntilHittable(_ element: XCUIElement) {
        for _ in 0..<5 {
            if element.exists && element.isHittable { return }
            app.swipeUp()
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
