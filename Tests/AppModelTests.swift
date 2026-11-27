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
        XCTAssertFalse(m.noticesFailed)
    }

    @MainActor
    func testNoSessionShowsTheSignInForm() async {
        let service = FakeService()
        service.session = .success(false)
        let m = model(service)
        await m.start()
        XCTAssertEqual(m.phase, .signedOut)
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
        XCTAssertTrue(m.noticesFailed)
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
        XCTAssertEqual(m.phase, .signedOut)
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
}
