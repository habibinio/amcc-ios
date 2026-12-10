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

    // MARK: - Signed out

    @MainActor
    func test01Welcome() throws {
        try XCTSkipIf(isStoreTour, "not in the store set")
        launch("signIn")
        let email = app.textFields["signin-email"]
        XCTAssert(email.waitForExistence(timeout: 20), "the sign-in page")
        XCTAssertEqual(email.label, "Email address", "VoiceOver names the field")
        shot("01-welcome")
        if isShortTour { return }

        // An empty form: the red message above the fields.
        let signIn = button("Sign in")
        scrollUntilHittable(signIn)
        signIn.tap()
        XCTAssert(text(containing: "Enter your email").waitForExistence(timeout: 5), "the empty-form error")
        shot("02-signin-error")

        // Typed in, with the password shown.
        type("member@example.com", into: email)
        let secret = app.secureTextFields["signin-password"]
        type("sample-pass", into: secret)
        XCTAssertEqual(secret.label, "Password", "VoiceOver names the field")
        button("Show password").tap()
        XCTAssert(app.textFields["signin-password"].waitForExistence(timeout: 5), "the password, shown")
        shot("02b-signin-filled")

        // Forgot password: the reset email, then "Reset link sent".
        let forgot = button("Forgot password?")
        scrollUntilHittable(forgot)
        forgot.tap()
        XCTAssert(text(containing: "Reset your password").waitForExistence(timeout: 5), "the reset sheet")
        shot("03-forgot-password")
        button("Send reset link").tap()
        XCTAssert(text(containing: "Reset link sent").waitForExistence(timeout: 5), "the link-sent message")
        shot("03b-reset-sent")
    }

    @MainActor
    func test02Guest() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("signIn")
        let lookAround = button("Look around first")
        XCTAssert(lookAround.waitForExistence(timeout: 20), "the welcome screen")
        scrollUntilHittable(lookAround)
        lookAround.tap()
        XCTAssert(tabBar.waitForExistence(timeout: 10), "the tabs")
        XCTAssert(text(containing: "Not a member yet").waitForExistence(timeout: 5), "the guest's Home")
        shot("04-guest-home")
        tab("Schedule")
        shot("05-guest-schedule")
        tab("Account")
        XCTAssert(text(containing: "looking around as a guest").waitForExistence(timeout: 5), "the guest's Account")
        shot("06-guest-account")

        // Sign in from Account: the same sign-in page, as a sheet.
        button("Sign in").tap()
        XCTAssert(app.textFields["signin-email"].waitForExistence(timeout: 5), "the sign-in sheet")
        shot("07-guest-signin-sheet")
        button("Cancel").tap()
        XCTAssert(text(containing: "looking around as a guest").waitForExistence(timeout: 5), "back on Account")
    }

    // MARK: - A member

    @MainActor
    func test03MemberTour() throws {
        try XCTSkipIf(isStoreTour, "not in the store set")
        launch("home")
        XCTAssert(tabBar.waitForExistence(timeout: 20), "the tab bar")
        noteSampleMarker()

        // Home and the card
        XCTAssert(text(containing: "Good evening").waitForExistence(timeout: 5), "Home")
        shot("10-home")
        app.swipeUp()
        shot("11-home-bottom")
        app.swipeDown()
        buttonContaining("Your card").tap()
        XCTAssert(button("Done").waitForExistence(timeout: 5), "the card")
        shot("12-card")
        button("Done").tap()

        // Schedule
        tab("Schedule")
        XCTAssert(text(containing: "Today").waitForExistence(timeout: 5), "the schedule")
        shot("13-schedule")
        if !isShortTour {
            app.buttons["For sisters"].tap()
            shot("14-schedule-sisters")
            app.buttons["Everyone"].tap()
            let swim = buttonContaining("Women's Open Swim")
            XCTAssert(swim.waitForExistence(timeout: 5), "a session")
            swim.tap()
            XCTAssert(button("Add to Calendar").waitForExistence(timeout: 5), "the session detail")
            shot("15-session-detail")
            back()
        }

        // News
        tab("News")
        let notice = buttonContaining("Aqua Fit is filling up")
        XCTAssert(notice.waitForExistence(timeout: 5), "the news")
        XCTAssertFalse(buttonContaining("Staff rota").exists, "a staff-only notice never reaches a member")
        shot("16-news")
        if !isShortTour {
            notice.tap()
            XCTAssert(text(containing: "Two of five places").waitForExistence(timeout: 5), "a notice")
            shot("17-news-detail")
            back()
        }

        // Account and what it opens
        tab("Account")
        XCTAssert(buttonContaining("Plan and payments").waitForExistence(timeout: 5), "Account")
        shot("18-account")
        if isShortTour { return }
        let screens = [("Plan and payments", "19-plan"), ("Household", "20-household"),
                       ("Your visits", "21-visits"), ("Contact details", "22-contact-details"),
                       ("Messages from the centre", "23-messages"), ("Change password", "24-password"),
                       ("Hours, address and phone", "25-centre")]
        for screen in screens {
            let row = buttonContaining(screen.0)
            scrollUntilHittable(row)
            row.tap()
            XCTAssert(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 5), screen.0)
            Thread.sleep(forTimeInterval: 0.8)
            shot(screen.1)
            back()
        }
    }

    @MainActor
    func test04OfflineCard() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("offline")
        XCTAssert(text(containing: "No signal").waitForExistence(timeout: 20), "the saved card opens by itself")
        shot("26-card-offline")
    }

    @MainActor
    func test05NoCardNumber() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("noCard")
        XCTAssert(tabBar.waitForExistence(timeout: 20), "the tab bar")
        buttonContaining("Your card").tap()
        XCTAssert(button("Get my card number").waitForExistence(timeout: 5), "the card-number button")
        shot("27-card-no-number")
    }

    /// Account -> Delete my account -> confirm -> "Request sent" -> Done signs out.
    @MainActor
    func test06DeleteAccount() throws {
        try XCTSkipIf(isStoreTour, "not in the store set")
        launch("home")
        XCTAssert(tabBar.waitForExistence(timeout: 20), "the tab bar")
        tab("Account")
        // The row is at the foot of a list: it exists only once scrolled to.
        let row = button("Delete my account")
        scrollUntilHittable(row)
        XCTAssert(row.waitForExistence(timeout: 5), "the Delete my account row")
        row.tap()

        XCTAssert(text(containing: "This asks the centre").waitForExistence(timeout: 5), "the explanation")
        shot("28-delete-account")
        let send = app.buttons["delete-account-send"]
        XCTAssert(send.waitForExistence(timeout: 5), "the red button")
        scrollUntilHittable(send)
        send.tap()

        XCTAssert(text(containing: "Delete your AMCC account?").waitForExistence(timeout: 5), "the confirmation")
        let confirm = app.sheets.buttons["Delete my account"].exists
            ? app.sheets.buttons["Delete my account"]
            : (app.buttons.matching(NSPredicate(format: "label ==[c] %@", "Delete my account")).allElementsBoundByIndex.last ?? button("Delete my account"))
        confirm.tap()

        XCTAssert(text(containing: "Request sent").waitForExistence(timeout: 10), "the confirmation screen")
        shot("29-delete-sent")
        if isShortTour { return }
        button("Done").tap()
        XCTAssert(button("Look around first").waitForExistence(timeout: 10), "signed out: Welcome")
    }

    @MainActor
    func test07LoadFailed() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("loadFailed")
        XCTAssert(text(containing: "Could not load your membership").waitForExistence(timeout: 20), "the could-not-load screen")
        shot("30-load-failed")
        button("Try again").tap()
        XCTAssert(tabBar.waitForExistence(timeout: 10), "Try again opens the app")
    }

    @MainActor
    func test08NotLinked() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("notLinked")
        XCTAssert(text(containing: "isn't linked to a membership").waitForExistence(timeout: 20), "the not-linked screen")
        shot("31-not-linked")
    }

    /// Become a member, all five steps, on the demo's sample plans and forms.
    @MainActor
    func test09Join() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("signIn")
        let become = button("Become a member")
        XCTAssert(become.waitForExistence(timeout: 20), "the welcome screen")
        scrollUntilHittable(become)
        become.tap()
        XCTAssert(text(containing: "Step 1 of 5").waitForExistence(timeout: 10), "step 1")
        shot("40-join-you")

        type("Sample", into: app.textFields["First name"])
        type("Joiner", into: app.textFields["Last name"])
        type("3/14/1988", into: app.textFields["Date of birth (MM/DD/YYYY)"])
        type("4195550100", into: app.textFields["Phone"])
        shot("40b-join-you-filled")
        next()
        XCTAssert(text(containing: "Step 2 of 5").waitForExistence(timeout: 5), "step 2")
        shot("41-join-family")
        next()

        XCTAssert(text(containing: "Step 3 of 5").waitForExistence(timeout: 5), "step 3")
        let plan = buttonContaining("Single Month to Month")
        XCTAssert(plan.waitForExistence(timeout: 5), "a plan")
        plan.tap()
        shot("42-join-plan")
        next()

        XCTAssert(text(containing: "Step 4 of 5").waitForExistence(timeout: 5), "step 4")
        shot("43-join-forms")
        for label in ["Membership Authorization Release Form", "Swimming Pool Waiver"] {
            let toggle = app.switches.matching(NSPredicate(format: "label CONTAINS[c] %@", "agree to the " + label)).firstMatch
            XCTAssert(toggle.waitForExistence(timeout: 5), label)
            scrollUntilHittable(toggle)
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        }
        let name = app.textFields["Type your full name to sign"]
        scrollUntilHittable(name)
        type("Sample Joiner", into: name)
        shot("43b-join-forms-signed")
        next()

        XCTAssert(text(containing: "Step 5 of 5").waitForExistence(timeout: 5), "step 5")
        shot("44-join-review")
        dismissKeyboard()
        let sendButton = button("Send my sign-up")
        scrollUntilHittable(sendButton)
        sendButton.tap()
        // The code is read out letter by letter ("A M C C - D E M O 0 0").
        XCTAssert(text(containing: "Sent. Thank you").waitForExistence(timeout: 10), "sent")
        XCTAssert(text(containing: "D E M O 0 0").exists, "the code")
        shot("45-join-sent")
    }

    /// The main screens at the largest accessibility text size.
    @MainActor
    func test10LargeText() throws {
        try XCTSkipIf(isShortTour || isStoreTour, "not in this tour")
        launch("home", extra: largeText)
        XCTAssert(tabBar.waitForExistence(timeout: 20), "the tab bar")
        shot("50-large-home")
        tab("Schedule")
        shot("51-large-schedule")
        tab("News")
        shot("52-large-news")
        tab("Account")
        shot("53-large-account")

        launch("signIn", extra: largeText)
        XCTAssert(button("Sign in").waitForExistence(timeout: 20), "the welcome screen")
        shot("54-large-welcome")
    }

    /// Xcode's accessibility audit on every tab and the welcome screen. It
    /// never fails the tour: every issue goes into accessibility-audit.txt
    /// (in the screenshots artifact), to be read and fixed.
    @MainActor
    func test11AccessibilityAudit() throws {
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
        XCTAssert(button("Sign in").waitForExistence(timeout: 20), "the welcome screen")
        audit("welcome")

        launch("home")
        XCTAssert(tabBar.waitForExistence(timeout: 20), "the tab bar")
        Thread.sleep(forTimeInterval: 1.5)
        audit("home")
        for name in ["Schedule", "News", "Account"] {
            tab(name)
            Thread.sleep(forTimeInterval: 1.5)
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
    func test12StoreScreens() throws {
        try XCTSkipUnless(isStoreTour, "store set only")
        launch("home", extra: ["-AMCCDemoTag", "NO"])
        XCTAssert(tabBar.waitForExistence(timeout: 20), "the tab bar")
        shot("store-1-home")
        buttonContaining("Your card").tap()
        XCTAssert(button("Done").waitForExistence(timeout: 5), "the card")
        shot("store-2-card")
        button("Done").tap()
        tab("Schedule")
        shot("store-3-schedule")
        tab("News")
        XCTAssert(buttonContaining("Aqua Fit").waitForExistence(timeout: 5), "the news")
        shot("store-4-news")
        tab("Account")
        shot("store-5-account")

        launch("signIn", extra: ["-AMCCDemoTag", "NO"])
        XCTAssert(button("Sign in").waitForExistence(timeout: 20), "the welcome screen")
        shot("store-6-welcome")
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

    /// The glass tab bar (GlassTabBar), found by its Home button.
    @MainActor
    private var tabBar: XCUIElement { app.buttons["tab-home"] }

    @MainActor
    private func tab(_ name: String) {
        let item = app.buttons["tab-\(name.lowercased())"]
        XCTAssert(item.waitForExistence(timeout: 5), "the \(name) tab")
        item.tap()
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssert(item.isSelected, "the \(name) tab is selected after a tap")
    }

    /// The navigation bar's back button.
    @MainActor
    private func back() {
        let backButton = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssert(backButton.waitForExistence(timeout: 5), "the back button")
        backButton.tap()
        Thread.sleep(forTimeInterval: 0.5)
    }

    /// Closes the keyboard with the Done button above it (the number pads
    /// have no key of their own), so it cannot cover the buttons below.
    @MainActor
    private func dismissKeyboard() {
        guard app.keyboards.count > 0 else { return }
        let done = app.toolbars.buttons["Done"]
        if done.exists {
            done.tap()
        } else {
            app.swipeDown()
        }
        Thread.sleep(forTimeInterval: 0.5)
    }

    /// "Next" at the foot of a join step.
    @MainActor
    private func next() {
        dismissKeyboard()
        let nextButton = button("Next")
        scrollUntilHittable(nextButton)
        nextButton.tap()
    }

    @MainActor
    private func type(_ value: String, into field: XCUIElement) {
        XCTAssert(field.waitForExistence(timeout: 5), "\(field)")
        scrollUntilHittable(field)
        field.tap()
        field.typeText(value)
    }

    /// Swipes up (at most six times) until `element` can be tapped.
    @MainActor
    private func scrollUntilHittable(_ element: XCUIElement) {
        for _ in 0..<6 {
            if element.exists && element.isHittable { return }
            app.swipeUp()
        }
    }

    @MainActor
    private func button(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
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
