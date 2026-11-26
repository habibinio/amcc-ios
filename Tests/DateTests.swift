import XCTest
@testable import AMCC

final class CalendarDayTests: XCTestCase {
    func testParsesPostgresDates() {
        XCTAssertEqual(CalendarDay(iso: "2026-10-14"), CalendarDay(year: 2026, month: 10, day: 14))
        XCTAssertEqual(CalendarDay(iso: " 2026-10-14 "), CalendarDay(year: 2026, month: 10, day: 14))
        XCTAssertEqual(CalendarDay(iso: "2026-10-14T05:00:00+00:00"),
                       CalendarDay(year: 2026, month: 10, day: 14), "a timestamp keeps its date part")
    }

    func testRejectsNonDates() {
        XCTAssertNil(CalendarDay(iso: nil))
        XCTAssertNil(CalendarDay(iso: ""))
        XCTAssertNil(CalendarDay(iso: "2026-02-30"))
        XCTAssertNil(CalendarDay(iso: "2026-13-01"))
        XCTAssertNil(CalendarDay(iso: "14/10/2026"))
        XCTAssertNil(CalendarDay(iso: "2026-1-14"))
    }

    func testLeapYears() {
        XCTAssertNotNil(CalendarDay(iso: "2028-02-29"))
        XCTAssertNil(CalendarDay(iso: "2026-02-29"))
        XCTAssertNil(CalendarDay(iso: "2100-02-29"))
        XCTAssertNotNil(CalendarDay(iso: "2000-02-29"))
    }

    func testDayArithmetic() {
        XCTAssertEqual(CalendarDay(year: 1970, month: 1, day: 1).ordinal, 0)
        XCTAssertEqual(CalendarDay(year: 2000, month: 3, day: 1).ordinal, 11_017)
        let d = CalendarDay(year: 2026, month: 11, day: 29)
        XCTAssertEqual(d.adding(days: 3), CalendarDay(year: 2026, month: 12, day: 2))
        XCTAssertEqual(d.adding(days: 33), CalendarDay(year: 2027, month: 1, day: 1))
        XCTAssertEqual(d.adding(days: -29), CalendarDay(year: 2026, month: 10, day: 31))
        XCTAssertEqual(CalendarDay(ordinal: d.ordinal), d)
        XCTAssertEqual(d.days(until: CalendarDay(year: 2026, month: 12, day: 6)), 7)
    }

    func testWeekdays() {
        XCTAssertEqual(CalendarDay(year: 1970, month: 1, day: 1).weekday, 4, "a Thursday")
        XCTAssertEqual(CalendarDay(year: 2026, month: 11, day: 25).weekday, 3, "a Wednesday")
        XCTAssertEqual(CalendarDay(year: 2026, month: 11, day: 22).weekday, 0, "a Sunday")
        XCTAssertEqual(CalendarDay(year: 1969, month: 12, day: 31).weekday, 3, "before 1970 too")
    }

    func testOrderingAndISO() {
        XCTAssertLessThan(CalendarDay(year: 2026, month: 9, day: 30), CalendarDay(year: 2026, month: 10, day: 1))
        XCTAssertEqual(CalendarDay(year: 2026, month: 1, day: 5).iso, "2026-01-05")
    }
}

final class DateTextTests: XCTestCase {
    private let today = CalendarDay(year: 2026, month: 11, day: 25)

    func testHourText() {
        XCTAssertEqual(DateText.hourText(13.5), "1:30pm")
        XCTAssertEqual(DateText.hourText(21), "9:00pm", "weekday close reads 9pm, not 9am")
        XCTAssertEqual(DateText.hourText(12), "12:00pm")
        XCTAssertEqual(DateText.hourText(17.25), "5:15pm", "5:15pm is not 5:15am")
        XCTAssertEqual(DateText.hourText(10), "10:00am")
        XCTAssertEqual(DateText.hourText(0), "12:00am")
        XCTAssertEqual(DateText.hourText(18.25), "6:15pm")
    }

    func testShortDay() {
        XCTAssertEqual(DateText.shortDay(CalendarDay(year: 2026, month: 10, day: 14), today: today), "14 Oct")
        XCTAssertEqual(DateText.shortDay(CalendarDay(year: 2027, month: 1, day: 3), today: today), "3 Jan 2027")
    }

    func testPostedText() {
        XCTAssertEqual(DateText.postedText(today, today: today), "Today")
        XCTAssertEqual(DateText.postedText(today.adding(days: -1), today: today), "Yesterday")
        XCTAssertEqual(DateText.postedText(today.adding(days: -3), today: today), "3 days ago")
        XCTAssertEqual(DateText.postedText(today.adding(days: -6), today: today), "6 days ago")
        XCTAssertEqual(DateText.postedText(today.adding(days: -7), today: today), "18 Nov")
        XCTAssertEqual(DateText.postedText(today.adding(days: 2), today: today), "Today", "a future date is not 'ago'")
        XCTAssertEqual(DateText.postedText(CalendarDay(year: 2026, month: 9, day: 26), today: today), "26 Sep")
    }

    func testAge() {
        XCTAssertEqual(DateText.age(dob: CalendarDay(year: 1988, month: 3, day: 14), today: today), 38)
        XCTAssertEqual(DateText.age(dob: CalendarDay(year: 2000, month: 11, day: 26), today: today), 25, "birthday tomorrow")
        XCTAssertEqual(DateText.age(dob: CalendarDay(year: 2000, month: 11, day: 25), today: today), 26, "birthday today")
        XCTAssertNil(DateText.age(dob: CalendarDay(year: 2030, month: 1, day: 1), today: today))
    }

    func testMoney() {
        XCTAssertEqual(DateText.money(96), "$96.00")
        XCTAssertEqual(DateText.money(12.5), "$12.50")
    }

    func testClockAndLongDateReadTheCentresTimeZone() throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        // 20:42 UTC on 25 Nov is 3:42pm in Toledo (EST, UTC-5).
        let date = try XCTUnwrap(utc.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 20, minute: 42)))
        XCTAssertEqual(DateText.clock(date), "3:42 PM")
        XCTAssertEqual(DateText.longDate(date), "Wednesday, November 25")
        XCTAssertEqual(DateText.shortDate(date), "Wed, Nov 25", "Home's header on a small phone")
    }

    func testCentreClock() throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        // 03:30 UTC on the 26th is still 10:30pm on the 25th in Toledo.
        let late = try XCTUnwrap(utc.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 3, minute: 30)))
        let clock = CentreClock(date: late)
        XCTAssertEqual(clock.today, today)
        XCTAssertEqual(clock.weekday, 3)
        XCTAssertEqual(clock.hour, 22.5, accuracy: 0.0001)

        // Summer time: 21:15 UTC on 14 Jul is 5:15pm EDT (UTC-4).
        let summer = try XCTUnwrap(utc.date(from: DateComponents(year: 2026, month: 7, day: 14, hour: 21, minute: 15)))
        XCTAssertEqual(CentreClock(date: summer).hour, 17.25, accuracy: 0.0001)
    }
}
