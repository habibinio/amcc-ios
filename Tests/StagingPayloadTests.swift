import XCTest
@testable import AMCC

/// The bodies the STAGING project (prmqhjnjflqfixdtfdak) returned on
/// 2026-11-26 to the app's own queries, run as its linked test member under
/// Row Level Security (names replaced). If a column is renamed or a type
/// changes on the server, these stop decoding here first.
final class StagingPayloadTests: XCTestCase {
    private let memberBody = """
        [{"id":"mb_staging","fob_id":"30000003","first_name":"Staging","last_name":"Member","dob":null,
          "status":"active","expiry":"2026-12-20","balance":162,"plan_id":"pl_single_m","household_id":null}]
        """
    private let planBody = """
        [{"id":"pl_single_m","name":"Single Month to Month","price":33,"cycle":"monthly","seat_limit":1,"adult_limit":1}]
        """
    private let announcementsBody = """
        [{"id":"an_1","date":"2026-08-06","title":"Pool closed Friday","type":"urgent","audience":"all",
          "body":"The pool will be closed this Friday for maintenance. All other facilities remain open."},
         {"id":"an_2","date":"2026-08-03","title":"New seniors fitness class","type":"info","audience":"all",
          "body":"Seniors Fitness now runs Tuesdays and Thursdays at 10am in Studio B."},
         {"id":"an_3","date":"2026-07-28","title":"Membership renewal reminder","type":"event","audience":"expiring",
          "body":"If your membership expires this month, please stop by the front desk to renew."}]
        """
    /// request_account_deletion(), first call and second call.
    private let deletionFirst = #"{"id" : "dr_7e2dac8ee9634bf0a2c9e5b1b492ba86", "requested_on" : "2026-11-26", "already" : false}"#
    private let deletionAgain = #"{"id" : "dr_7e2dac8ee9634bf0a2c9e5b1b492ba86", "requested_on" : "2026-11-26", "already" : true}"#

    func testTheStagingMemberBuildsACard() throws {
        let member = try XCTUnwrap(Rows.decode([MemberRow].self, from: Data(memberBody.utf8)).first)
        let plan = try Rows.decode([PlanRow].self, from: Data(planBody.utf8)).first
        let m = MembershipSnapshot.make(member: member, household: nil, roster: [], plan: plan)
        XCTAssertEqual(m.name, "Staging Member")
        XCTAssertEqual(m.cardNumberText, "3000 0003")
        XCTAssertEqual(m.planTitle, "Single Month to Month")
        XCTAssertEqual(m.plan?.priceText, "$33/mo", "the server's price wins over the built-in list")
        XCTAssertEqual(m.standing, "$162.00 due")
        XCTAssertEqual(m.cardPlanLine, "Single · 1 person")
        XCTAssertNil(m.dob)
    }

    func testTheStagingAnnouncements() throws {
        let rows = try Rows.decode([AnnouncementRow].self, from: Data(announcementsBody.utf8))
        XCTAssertEqual(rows.count, 3)
        let member = try XCTUnwrap(Rows.decode([MemberRow].self, from: Data(memberBody.utf8)).first)
        let m = MembershipSnapshot.make(member: member, household: nil, roster: [], plan: nil)

        // A week after they were sent: both "all" notices; the renewal one only
        // goes to members whose card runs out within 30 days (this one: 20 Dec).
        let august = CalendarDay(year: 2026, month: 8, day: 10)
        let board = NoticeBoard.notices(from: rows, for: m, today: august)
        XCTAssertEqual(board.map(\.id), ["an_1", "an_2"])
        XCTAssertEqual(board.first?.kind, .urgent)

        // Today they are more than 90 days old: the board is empty, not stale.
        XCTAssertTrue(NoticeBoard.notices(from: rows, for: m, today: CalendarDay(year: 2026, month: 11, day: 26)).isEmpty)

        // Late November the renewal reminder would reach this member.
        let renewal = [AnnouncementRow(id: "r", date: "2026-11-25", title: "Renew", type: "info", audience: "expiring", body: nil)]
        XCTAssertEqual(NoticeBoard.notices(from: renewal, for: m, today: CalendarDay(year: 2026, month: 11, day: 26)).map(\.id), ["r"])
    }

    func testTheDeletionReceipts() throws {
        let first = try Rows.decode(DeletionReceipt.self, from: Data(deletionFirst.utf8))
        XCTAssertEqual(first.id, "dr_7e2dac8ee9634bf0a2c9e5b1b492ba86")
        XCTAssertEqual(CalendarDay(iso: first.requestedOn), CalendarDay(year: 2026, month: 11, day: 26))
        XCTAssertFalse(first.already)
        XCTAssertTrue(try Rows.decode(DeletionReceipt.self, from: Data(deletionAgain.utf8)).already)
    }

    /// PostgREST's answer to a function it does not have (what production
    /// says until the deletion migration is applied there).
    func testAMissingFunctionIsRecognised() {
        XCTAssertTrue(ServerErrors.isMissingFunction(code: "PGRST202", httpStatus: nil))
        XCTAssertTrue(ServerErrors.isMissingFunction(code: "42883", httpStatus: nil))
        XCTAssertTrue(ServerErrors.isMissingFunction(code: nil, httpStatus: 404))
        XCTAssertFalse(ServerErrors.isMissingFunction(code: "42501", httpStatus: nil), "permission denied is not missing")
        XCTAssertFalse(ServerErrors.isMissingFunction(code: nil, httpStatus: 401))
    }
}

final class LinkTests: XCTestCase {
    func testThePolicyPages() {
        XCTAssertEqual(WebPage.privacy.url.absoluteString, "https://amcc-portal.netlify.app/legal/privacy/")
        XCTAssertEqual(WebPage.terms.url.absoluteString, "https://amcc-portal.netlify.app/legal/terms/")
        XCTAssertEqual(WebPage.help.url.absoluteString, "https://amcc-portal.netlify.app/help/")
        XCTAssertEqual(WebPage.contact.url.absoluteString, "https://amcc-portal.netlify.app/contact/")
        XCTAssertEqual(WebPage.privacyChoices.url.absoluteString, "https://amcc-portal.netlify.app/privacy-choices/")
        XCTAssertEqual(Set(WebPage.allCases.map(\.title)).count, WebPage.allCases.count, "every row has its own title")
    }

    func testTheCentreContact() {
        XCTAssertEqual(Centre.phoneURL.absoluteString, "tel:+14197761933")
        XCTAssertEqual(Centre.emailURL.absoluteString, "mailto:info@al-madinahcc.com")
        XCTAssertEqual(Centre.mapsURL.host, "maps.apple.com")
    }

    func testMailLinksEncodeEverything() throws {
        XCTAssertEqual(MailLink.encode("A&B = C+D?"), "A%26B%20%3D%20C%2BD%3F")
        XCTAssertEqual(MailLink.encode("é"), "%C3%A9")
        XCTAssertEqual(MailLink.encode("a\nb"), "a%0Ab")

        let url = try XCTUnwrap(MailLink.deletionRequest(name: "Sample & Member", cardNumber: "1234 5678"))
        XCTAssertTrue(url.absoluteString.hasPrefix("mailto:info@al-madinahcc.com?subject=Please%20delete%20my%20AMCC%20account&body="))
        let body = try XCTUnwrap(url.absoluteString.components(separatedBy: "&body=").last?.removingPercentEncoding)
        XCTAssertTrue(body.contains("Name: Sample & Member"))
        XCTAssertTrue(body.contains("Member number: 1234 5678"))

        let bare = try XCTUnwrap(MailLink.deletionRequest(name: nil, cardNumber: nil)?.absoluteString.removingPercentEncoding)
        XCTAssertFalse(bare.contains("Name:"))
        XCTAssertFalse(bare.contains("Member number:"))
    }

    func testServerName() {
        XCTAssertEqual(AppConfig.serverName(), "Staging", "Debug builds (the tests' host) talk to staging")
    }
}
