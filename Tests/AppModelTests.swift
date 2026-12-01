import XCTest
@testable import AMCC

/// A stand-in server: each call answers from what the test set.
private final class FakeService: MemberService {
    var session: Result<Bool, Error> = .success(true)
    var signInResult: Result<Void, Error> = .success(())
    var membership: [Result<MembershipLoad, Error>] = []
    var announcements: Result<[AnnouncementRow], Error> = .success([])
    var deletion: Result<DeletionReceipt, Error> = .success(DeletionReceipt(id: "dr_1", requestedOn: "2026-11-24", already: false))
    private(set) var signedOut = false
    private(set) var deletionCalls = 0

    func hasSession() async throws -> Bool { try session.get() }
    func signIn(email: String, password: String) async throws { try signInResult.get() }
    func signOut() async { signedOut = true }

    func loadMembership() async throws -> MembershipLoad {
        // Answers in order; the last answer repeats.
        let next = membership.count > 1 ? membership.removeFirst() : membership.first
        guard let next else { throw URLError(.badServerResponse) }
        return try next.get()
    }

    func loadAnnouncements() async throws -> [AnnouncementRow] { try announcements.get() }
    func issueMyCard() async throws {}

    func requestAccountDeletion() async throws -> DeletionReceipt {
        deletionCalls += 1
        return try deletion.get()
    }

    var calendar: Result<CalendarData, Error> = .success(CalendarData())
    private(set) var calendarSignedIn: [Bool] = []
    var features = AppFeatures()
    var claimResult: Result<Void, Error> = .success(())

    func loadCalendar(from: CalendarDay, to: CalendarDay, signedIn: Bool) async throws -> CalendarData {
        calendarSignedIn.append(signedIn)
        return try calendar.get()
    }

    func loadFeatures() async -> AppFeatures { features }
    func changePassword(_ newPassword: String) async throws {}
    var resetEmails: [String] = []
    func sendPasswordReset(email: String) async throws { resetEmails.append(email) }
    func createLogin(email: String, password: String) async throws -> Bool { false }
    func loadVisits() async throws -> [CheckinRow] { [] }
    func loadProfile() async throws -> ProfileRow { ProfileRow() }
    func saveProfile(_ profile: ProfileRow, memberID: String) async throws {}
    func loadContactPrefs(memberID: String) async throws -> ContactPrefs? { nil }
    func saveContactPrefs(_ prefs: ContactPrefs, memberID: String) async throws {}
    func claimMembership(cardNumber: String, dob: CalendarDay) async throws { try claimResult.get() }
    func loadJoinOptions() async throws -> JoinOptions { DemoService.sampleJoinOptions() }
    func submitSignup(_ payload: SignupPayload) async throws -> SignupReceipt {
        SignupReceipt(code: "TEST00", expires: nil)
    }
}

final class AppModelTests: XCTestCase {
    private var tag = ""

    override func setUp() {
        super.setUp()
        tag = "test-\(UUID().uuidString.prefix(8))"
    }

    override func tearDown() {
        CardCache(fileName: "\(tag)-card.json").clear()
        NoticeCache(fileName: "\(tag)-notices.json").clear()
        CalendarCache(fileName: "\(tag)-calendar.json").clear()
        UserDefaults().removePersistentDomain(forName: "amcc-\(tag)")
        super.tearDown()
    }

    private func linked() throws -> MembershipLoad {
        .linked(try DemoService.sampleMembership(cardIssued: true))
    }

    @MainActor
    private func model(_ service: FakeService) -> AppModel {
        AppModel(service: service, fileTag: tag)
    }

    private let today = CentreClock(date: Date()).today

    private func announcement(_ id: String, audience: String = "all") -> AnnouncementRow {
        AnnouncementRow(id: id, date: today.iso, title: "Notice \(id)", type: "info", audience: audience, body: "")
    }

    // MARK: - Launch

    @MainActor
    func testAStoredSessionOpensTheCardAndNotices() async throws {
        let service = FakeService()
        service.membership = [.success(try linked())]
        service.announcements = .success([announcement("a"), announcement("s", audience: "staff")])
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .ready)
        XCTAssertEqual(m.membership?.name, "Sample Member")
        XCTAssertEqual(m.notices.map(\.id), ["a"], "staff-only filtered out")
        XCTAssertEqual(m.noticesState, .loaded)
    }

    @MainActor
    func testNoSessionShowsWelcome() async {
        let service = FakeService()
        service.session = .success(false)
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .welcome)
    }

    @MainActor
    func testForgotPasswordSendsTheTrimmedEmailAndStaysSignedOut() async throws {
        let service = FakeService()
        service.session = .success(false)
        let m = model(service)
        await m.start()
        try await m.sendPasswordReset(email: "  member@example.com \n")
        XCTAssertEqual(service.resetEmails, ["member@example.com"])
        XCTAssertEqual(m.phase, .welcome, "asking for a reset email signs nobody in")
    }

    @MainActor
    func testAServerErrorDoesNotSendTheMemberBackToSignIn() async throws {
        let service = FakeService()
        service.membership = [.failure(URLError(.badServerResponse)), .success(try linked())]
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .loadFailed(ErrorText.couldNotLoad))
        await m.retry()
        XCTAssertEqual(m.phase, .ready, "Try again works")
    }

    /// Coming back to the app retries on its own, but not straight after the
    /// failure the screen is showing (the launch itself counts as coming back).
    @MainActor
    func testNoAutomaticRetryStraightAfterAFailure() async throws {
        let service = FakeService()
        service.membership = [.failure(URLError(.badServerResponse)), .success(try linked())]
        let m = model(service)
        await m.start()
        await m.refreshIfStale()
        XCTAssertEqual(m.phase, .loadFailed(ErrorText.couldNotLoad), "the screen stays until Try again")
        await m.retry()
        XCTAssertEqual(m.phase, .ready)
    }

    @MainActor
    func testOfflineWithNoSavedCardSaysSo() async {
        let service = FakeService()
        service.session = .failure(URLError(.notConnectedToInternet))
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .loadFailed(ErrorText.offline))
    }

    @MainActor
    func testOfflineWithASavedCardShowsIt() async throws {
        let snapshot = try DemoService.sampleMembership(cardIssued: true)
        CardCache(fileName: "\(tag)-card.json").save(snapshot)
        NoticeCache(fileName: "\(tag)-notices.json").save([Notice(id: "kept", posted: today, title: "Kept", body: "")])
        let service = FakeService()
        service.session = .failure(URLError(.notConnectedToInternet))
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .ready)
        XCTAssertTrue(m.showingSavedCard)
        XCTAssertEqual(m.membership, snapshot)
        XCTAssertEqual(m.notices.map(\.id), ["kept"], "the saved notices come back too")
    }

    @MainActor
    func testNoticesThatFailToLoadNeverBlockTheCard() async throws {
        let service = FakeService()
        service.membership = [.success(try linked())]
        service.announcements = .failure(URLError(.badServerResponse))
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .ready)
        XCTAssertTrue(m.notices.isEmpty)
        XCTAssertEqual(m.noticesState, .failed)
    }

    @MainActor
    func testSignedInButNotLoadedIsNotAWrongPassword() async throws {
        let service = FakeService()
        service.session = .success(false)
        service.membership = [.failure(URLError(.badServerResponse))]
        let m = model(service)
        await m.start()
        await m.signIn(email: "member@example.com", password: "x")
        XCTAssertNil(m.signInError)
        XCTAssertEqual(m.phase, .loadFailed(ErrorText.couldNotLoad))
    }

    // MARK: - Delete my account

    @MainActor
    private func readyModel(_ service: FakeService) async throws -> AppModel {
        service.membership = [.success(try linked())]
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .ready)
        return m
    }

    @MainActor
    func testDeletionRequestIsSentThenDoneSignsOut() async throws {
        let service = FakeService()
        let m = try await readyModel(service)
        await m.requestAccountDeletion()
        XCTAssertEqual(m.deletion, .sent(on: CalendarDay(year: 2026, month: 11, day: 24), already: false))
        XCTAssertEqual(m.phase, .ready, "nothing changes until Done")
        XCTAssertNotNil(CardCache(fileName: "\(tag)-card.json").load())

        await m.finishDeletion()
        XCTAssertEqual(m.phase, .welcome)
        XCTAssertTrue(service.signedOut)
        XCTAssertNil(m.membership)
        XCTAssertEqual(m.deletion, .idle)
        XCTAssertNil(CardCache(fileName: "\(tag)-card.json").load(), "the saved card is gone")
    }

    @MainActor
    func testAnEarlierRequestIsReported() async throws {
        let service = FakeService()
        service.deletion = .success(DeletionReceipt(id: "dr_1", requestedOn: "2026-11-20", already: true))
        let m = try await readyModel(service)
        await m.requestAccountDeletion()
        XCTAssertEqual(m.deletion, .sent(on: CalendarDay(year: 2026, month: 11, day: 20), already: true))
    }

    @MainActor
    func testDeletionFailures() async throws {
        let service = FakeService()
        let m = try await readyModel(service)

        service.deletion = .failure(ServiceError.notOnServer)
        await m.requestAccountDeletion()
        XCTAssertEqual(m.deletion, .failed(emailOnly: true), "no function on the server: email instead")

        service.deletion = .failure(URLError(.notConnectedToInternet))
        await m.requestAccountDeletion()
        XCTAssertEqual(m.deletion, .offline)

        service.deletion = .failure(URLError(.badServerResponse))
        await m.requestAccountDeletion()
        XCTAssertEqual(m.deletion, .failed(emailOnly: false))
        XCTAssertEqual(m.phase, .ready, "a failed request never signs anyone out")

        m.resetDeletionIfNotSent()
        XCTAssertEqual(m.deletion, .idle)
    }

    @MainActor
    func testASentRequestSurvivesReopeningTheScreen() async throws {
        let service = FakeService()
        let m = try await readyModel(service)
        await m.requestAccountDeletion()
        m.resetDeletionIfNotSent()
        if case .sent = m.deletion {} else { XCTFail("the confirmation stays until Done") }
    }

    @MainActor
    func testANotLinkedLoginCanAskToo() async throws {
        let service = FakeService()
        service.membership = [.success(.notLinked)]
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .notLinked)
        await m.requestAccountDeletion()
        XCTAssertEqual(service.deletionCalls, 1)
        if case .sent = m.deletion {} else { XCTFail("sent") }
    }

    // MARK: - Guests and the calendar

    @MainActor
    func testAGuestSeesTheCalendarAndOnlyNewsForEveryone() async throws {
        let service = FakeService()
        service.session = .success(false)
        service.calendar = .success(DemoService.sampleCalendar(today: today))
        service.announcements = .success([announcement("all"), announcement("members", audience: "active"),
                                          announcement("staff", audience: "staff")])
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .welcome)
        await m.browseAsGuest()
        XCTAssertEqual(m.phase, .guest)
        XCTAssertFalse(m.isMember)
        XCTAssertNil(m.membership)
        XCTAssertEqual(m.calendarState, .loaded)
        XCTAssertFalse(m.calendar.isEmpty)
        XCTAssertEqual(service.calendarSignedIn, [false], "a guest asks for the public columns only")
        XCTAssertEqual(m.notices.map(\.id), ["all"])
    }

    @MainActor
    func testTheGuestChoiceIsRememberedAndSigningOutForgetsIt() async throws {
        let service = FakeService()
        service.session = .success(false)
        let first = model(service)
        await first.start()
        await first.browseAsGuest()

        let again = model(service)
        await again.start()
        XCTAssertEqual(again.phase, .guest, "a guest goes straight back to looking around")

        again.showWelcome()
        let third = model(service)
        await third.start()
        XCTAssertEqual(third.phase, .welcome)
    }

    @MainActor
    func testAMemberAsksForSessionNotesAndEventDetails() async throws {
        let service = FakeService()
        service.membership = [.success(try linked())]
        let m = model(service)
        await m.start()
        XCTAssertEqual(service.calendarSignedIn, [true])
    }

    @MainActor
    func testACalendarThatFailsFallsBackToTheSavedCopy() async throws {
        let saved = DemoService.sampleCalendar(today: today)
        CalendarCache(fileName: "\(tag)-calendar.json").save(saved)
        let service = FakeService()
        service.membership = [.success(try linked())]
        service.calendar = .failure(URLError(.notConnectedToInternet))
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .ready, "the card still shows")
        XCTAssertEqual(m.calendarState, .failed)
        XCTAssertEqual(m.calendar.sessions.count, saved.sessions.count, "the saved schedule is shown")
    }

    @MainActor
    func testSignOutGoesToWelcome() async throws {
        let service = FakeService()
        service.membership = [.success(try linked())]
        let m = model(service)
        await m.start()
        await m.signOut()
        XCTAssertEqual(m.phase, .welcome)
        XCTAssertNil(m.membership)
        XCTAssertTrue(m.notices.isEmpty)
    }

    @MainActor
    func testOwnLoginsAreOffUnlessTheServerSaysSo() async throws {
        let service = FakeService()
        service.membership = [.success(.notLinked)]
        let m = model(service)
        await m.start()
        XCTAssertFalse(m.features.selfLogin)
        do {
            try await m.claimMembership(cardNumber: "30000003", dob: CalendarDay(year: 1990, month: 1, day: 1))
            XCTFail("refused while off")
        } catch {
            XCTAssertEqual(error as? ServiceError, .notOnServer)
        }

        let on = FakeService()
        on.features = AppFeatures(selfLogin: true)
        on.membership = [.success(.notLinked), .success(try linked())]
        let m2 = model(on)
        await m2.start()
        try await m2.claimMembership(cardNumber: "30000003", dob: CalendarDay(year: 1990, month: 1, day: 1))
        XCTAssertEqual(m2.phase, .ready, "linked: the card loads")
    }
}
