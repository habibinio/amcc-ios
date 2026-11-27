import XCTest
@testable import AMCC

final class NoticeTests: XCTestCase {
    private let posted = CalendarDay(year: 2026, month: 9, day: 24)

    func testAPastEventIsHidden() {
        let film = Notice(id: "f", posted: posted, title: "Film", body: "",
                          until: CalendarDay(year: 2026, month: 9, day: 26))
        XCTAssertFalse(film.isOver(today: CalendarDay(year: 2026, month: 9, day: 26)), "shown on the day")
        XCTAssertTrue(film.isOver(today: CalendarDay(year: 2026, month: 9, day: 27)))

        let ongoing = Notice(id: "o", posted: posted, title: "Lessons", body: "")
        XCTAssertFalse(ongoing.isOver(today: CalendarDay(year: 2027, month: 1, day: 1)), "no event date, never over")
    }

    func testOnlyARecentNoticeLooksNew() {
        let n = Notice(id: "n", posted: posted, title: "T", body: "")
        XCTAssertTrue(n.isNew(today: posted))
        XCTAssertTrue(n.isNew(today: posted.adding(days: Notice.newForDays - 1)))
        XCTAssertFalse(n.isNew(today: posted.adding(days: Notice.newForDays)))
    }

    func testKindFromTheAnnouncementType() {
        XCTAssertEqual(Notice.Kind(type: "urgent"), .urgent)
        XCTAssertEqual(Notice.Kind(type: " Event "), .event)
        XCTAssertEqual(Notice.Kind(type: "info"), .info)
        XCTAssertEqual(Notice.Kind(type: ""), .info)
        XCTAssertEqual(Notice.Kind(type: nil), .info)
        XCTAssertEqual(Notice.Kind(type: "something new"), .info)
    }

    // MARK: - Who sees what (the portal's announcementForMember)

    private func member(status: String = "active", expiry: CalendarDay?) -> MembershipSnapshot {
        MembershipSnapshot(memberID: "m", name: "Test Member", cardCode: nil, dob: nil, plan: nil,
                           expiry: expiry, balance: 0, status: status, others: [], householdKnown: true)
    }

    private func row(_ id: String, _ date: String, audience: String? = "all",
                     type: String? = "info", title: String? = "Title") -> AnnouncementRow {
        AnnouncementRow(id: id, date: date, title: title, type: type, audience: audience, body: " Body \n")
    }

    func testAudiences() {
        let today = CalendarDay(year: 2026, month: 11, day: 24)
        let active = member(expiry: today.adding(days: 20))
        XCTAssertTrue(NoticeBoard.isFor(audience: "all", membership: active, today: today))
        XCTAssertTrue(NoticeBoard.isFor(audience: nil, membership: active, today: today), "no audience = all")
        XCTAssertTrue(NoticeBoard.isFor(audience: "", membership: active, today: today))
        XCTAssertFalse(NoticeBoard.isFor(audience: "staff", membership: active, today: today), "staff-only never")
        XCTAssertFalse(NoticeBoard.isFor(audience: "STAFF", membership: active, today: today))
        XCTAssertTrue(NoticeBoard.isFor(audience: "active", membership: active, today: today))
        XCTAssertFalse(NoticeBoard.isFor(audience: "active", membership: member(status: "expired", expiry: nil), today: today))
        XCTAssertTrue(NoticeBoard.isFor(audience: "expiring", membership: active, today: today), "20 days left")
        XCTAssertTrue(NoticeBoard.isFor(audience: "expiring", membership: member(expiry: today.adding(days: 30)), today: today))
        XCTAssertFalse(NoticeBoard.isFor(audience: "expiring", membership: member(expiry: today.adding(days: 31)), today: today))
        XCTAssertFalse(NoticeBoard.isFor(audience: "expiring", membership: member(expiry: today.adding(days: -1)), today: today), "already expired")
        XCTAssertFalse(NoticeBoard.isFor(audience: "expiring", membership: member(expiry: nil), today: today))
        XCTAssertTrue(NoticeBoard.isFor(audience: "all", membership: nil, today: today), "a guest sees what is for everyone")
        XCTAssertTrue(NoticeBoard.isFor(audience: nil, membership: nil, today: today))
        XCTAssertFalse(NoticeBoard.isFor(audience: "active", membership: nil, today: today), "members only")
        XCTAssertFalse(NoticeBoard.isFor(audience: "expiring", membership: nil, today: today))
        XCTAssertFalse(NoticeBoard.isFor(audience: "staff", membership: nil, today: today))
    }

    func testTheBoardPicksSortsAndTrims() {
        let today = CalendarDay(year: 2026, month: 11, day: 24)
        let m = member(expiry: CalendarDay(year: 2027, month: 6, day: 1))
        let rows = [
            row("old", today.adding(days: -NoticeBoard.maxAgeDays - 1).iso),
            row("edge", today.adding(days: -NoticeBoard.maxAgeDays).iso),
            row("b", today.adding(days: -2).iso, type: "urgent"),
            row("a", today.adding(days: -2).iso),
            row("new", today.iso),
            row("staff", today.iso, audience: "staff"),
            row("expiring", today.iso, audience: "expiring"),
            row("no-date", ""),
            row("bad-date", "2026-02-30"),
            row("no-title", today.iso, title: "  "),
        ]
        let board = NoticeBoard.notices(from: rows, for: m, today: today)
        XCTAssertEqual(board.map(\.id), ["new", "a", "b", "edge"], "newest first, same day by id")
        XCTAssertEqual(board.first?.body, "Body", "trimmed")
        XCTAssertEqual(board.first { $0.id == "b" }?.kind, .urgent)
    }

    @MainActor
    func testUnreadCount() throws {
        let today = CalendarDay(year: 2026, month: 11, day: 24)
        let notices = [
            Notice(id: "fresh", posted: today.adding(days: -1), title: "T", body: ""),
            Notice(id: "older", posted: today.adding(days: -Notice.newForDays), title: "T", body: ""),
        ]
        let suite = "amcc-notice-tests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let store = NoticeReadStore(defaults: defaults)
        XCTAssertEqual(store.unreadCount(notices, today: today), 1, "only the recent one looks new")
        store.markRead(notices[0])
        XCTAssertEqual(store.unreadCount(notices, today: today), 0)
        XCTAssertEqual(NoticeReadStore(defaults: defaults).unreadCount(notices, today: today), 0, "remembered")
        defaults.removePersistentDomain(forName: suite)
    }

    func testTheDemoBoardOnTheDemoDay() throws {
        let today = DemoLaunch.pinnedToday
        let m = try DemoService.sampleMembership(cardIssued: true)
        let board = NoticeBoard.notices(from: try DemoService.sampleAnnouncements(today: today), for: m, today: today)
        XCTAssertEqual(board.first?.title, "Aqua Fit is filling up")
        XCTAssertFalse(board.contains { $0.id == "demo-staff-only" }, "the staff-only sample is filtered out")
        XCTAssertTrue(board.contains { $0.id == "demo-renewal" }, "the sample card expires within 30 days")
        XCTAssertTrue(board.allSatisfy { $0.id.hasPrefix("demo-") })
    }
}
