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

    @MainActor
    func testTheBoardOnTheDemoDay() throws {
        let today = CalendarDay(year: 2026, month: 11, day: 24)
        let shown = NoticeBoard.current(today: today).map(\.id)
        XCTAssertFalse(shown.contains("film-hind-rajab"), "September's screening is over")
        XCTAssertEqual(shown.count, NoticeBoard.all.count - 1)

        let suite = "amcc-notice-tests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let store = NoticeReadStore(defaults: defaults)
        XCTAssertEqual(store.unreadCount(today: today), 0, "two-month-old notices are not new")
        XCTAssertEqual(store.unreadCount(today: CalendarDay(year: 2026, month: 9, day: 26)), 4,
                       "on the 26th of September all four were recent and unread")
    }
}
