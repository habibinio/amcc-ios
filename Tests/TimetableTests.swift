import XCTest
@testable import AMCC

/// The web app's timetable self-checks, plus the week pane.
final class TimetableTests: XCTestCase {
    private let sun = 0, mon = 1, tue = 2, wed = 3, sat = 6

    private func titlesOn(_ weekday: Int, at hour: Double) -> [String] {
        Timetable.week[weekday]
            .filter { Timetable.state(of: $0, at: hour) == .on }
            .map(\.title)
    }

    func testEverySessionPlacedOnce() {
        let all = Timetable.week.flatMap { $0 }
        XCTAssertEqual(Timetable.week.count, 7)
        XCTAssertEqual(all.count, 25)
        XCTAssertEqual(all.filter { $0.title == "Women's Open Swim" }.count, 9)
        XCTAssertEqual(all.filter { $0.title == "Men's Open Swim" }.count, 5)
        XCTAssertEqual(all.filter { $0.title == "Boys' Swimming Lessons" }.count, 4)
        XCTAssertEqual(all.filter(\.once).count, 2)
        XCTAssertEqual(all.filter { $0.title == "Open to families" }.count, 2)
    }

    func testEveryDayIsSortedAndSane() {
        for day in Timetable.week {
            XCTAssertEqual(day.map(\.start), day.map(\.start).sorted())
            XCTAssertTrue(day.allSatisfy { $0.end > $0.start })
            XCTAssertEqual(Set(day.map(\.id)).count, day.count, "ids are unique within a day")
        }
    }

    /// The 12-hour bug the web app's self-check guards: "5:15pm" is not 5:15am.
    func testWhatIsOnNow() {
        XCTAssertEqual(titlesOn(tue, at: 11), ["Women's Open Swim"])
        XCTAssertEqual(titlesOn(tue, at: 5.5), [])
        XCTAssertTrue(titlesOn(tue, at: 17.5).contains("Boys' Swimming Lessons"))
        XCTAssertTrue(titlesOn(tue, at: 17.5).contains("Women's Open Swim"))
        XCTAssertTrue(titlesOn(wed, at: 12.75).contains("Aqua Fit (Water Aerobics)"))
        XCTAssertTrue(titlesOn(sun, at: 20).contains("EVOLVE"))
        XCTAssertEqual(titlesOn(tue, at: 23), [])
    }

    func testAquaFitEndsAtHalfPastOne() throws {
        let aqua = try XCTUnwrap(Timetable.week[wed].first { $0.title.hasPrefix("Aqua") })
        XCTAssertEqual(DateText.hourText(aqua.end), "1:30pm")
        XCTAssertEqual(aqua.detailMeta, "12:30pm – 1:30pm · Pool · 5 places")
    }

    func testSessionCopy() throws {
        let swim = Timetable.week[mon][0]
        XCTAssertEqual(swim.rowMeta, "Pool · until 2:00pm")
        XCTAssertEqual(swim.bandMeta, "Pool · $")
        XCTAssertEqual(swim.detailMeta, "10:00am – 2:00pm · Pool")
        XCTAssertEqual(swim.detailNote, "Swimming ends 15 minutes before closing.")
        XCTAssertEqual(swim.audience.label, "Sisters only")

        let rental = try XCTUnwrap(Timetable.week[sun].first { $0.title == "Private Rental" })
        XCTAssertEqual(rental.rowMeta, "until 9:00pm")
        XCTAssertEqual(rental.bandMeta, "At the centre")
        XCTAssertNil(rental.detailNote)
    }

    func testPostedHours() {
        XCTAssertEqual(Timetable.hours.count, 7)
        XCTAssertTrue(Timetable.hours.allSatisfy { $0.allSatisfy { $0.close > $0.open } })
        XCTAssertEqual(Timetable.hours[mon].count, 2, "weekdays close in the afternoon and reopen")
        XCTAssertEqual(Timetable.hoursText(weekday: mon), "10:00am – 2:00pm, 5:00pm – 9:00pm")
        XCTAssertEqual(Timetable.hoursText(weekday: sun), "12:00pm – 6:00pm")
        XCTAssertEqual(Timetable.hoursBlocks(weekday: mon), ["10:00am – 2:00pm", "5:00pm – 9:00pm"])
        XCTAssertEqual(Timetable.hoursBlocks(weekday: sun), ["12:00pm – 6:00pm"])
    }

    func testOpenStatus() {
        XCTAssertEqual(Timetable.openStatus(weekday: mon, hour: 11),
                       OpenStatus(text: "Open until 2:00pm", isOpen: true))
        XCTAssertEqual(Timetable.openStatus(weekday: mon, hour: 15),
                       OpenStatus(text: "Opens 5:00pm", isOpen: false))
        XCTAssertEqual(Timetable.openStatus(weekday: mon, hour: 22),
                       OpenStatus(text: "Closed · opens 10:00am", isOpen: false))
        XCTAssertEqual(Timetable.openStatus(weekday: sat, hour: 21),
                       OpenStatus(text: "Closed · opens 12:00pm", isOpen: false), "Saturday night looks to Sunday")
        XCTAssertEqual(Timetable.openStatus(weekday: sun, hour: 9),
                       OpenStatus(text: "Opens 12:00pm", isOpen: false))
    }

    func testHomeRailMidMorning() throws {
        let day = Timetable.day(weekday: tue, hour: 11)
        let ladiesAM = Timetable.week[tue][0], ladiesPM = Timetable.week[tue][1]
        XCTAssertEqual(day.items, [
            .band(name: "Morning", done: false),
            .session(ladiesAM, .on),
            .band(name: "Evening", done: false),
            .nowLine,
            .session(ladiesPM, .upcoming),
            .session(Timetable.week[tue][2], .upcoming),
            .session(Timetable.week[tue][3], .upcoming),
        ])
        XCTAssertEqual(day.live, ladiesAM)
        XCTAssertEqual(day.next, ladiesPM)
        XCTAssertEqual(day.sessionCount, 4)
    }

    func testHomeRailBeforeOpeningAndAfterClosing() {
        let early = Timetable.day(weekday: tue, hour: 9)
        XCTAssertEqual(Array(early.items.prefix(2)), [.band(name: "Morning", done: false), .nowLine])
        XCTAssertNil(early.live)
        XCTAssertEqual(early.next?.title, "Women's Open Swim")

        let late = Timetable.day(weekday: tue, hour: 23)
        XCTAssertEqual(late.items.last, .nowLine, "the line drops to the end of a finished day")
        XCTAssertEqual(late.items.first, .band(name: "Morning", done: true))
        XCTAssertNil(late.live)
        XCTAssertNil(late.next)
        XCTAssertEqual(late.items.filter { $0 == .nowLine }.count, 1)
    }

    // MARK: - The week pane

    func testWeekStartsOnSunday() {
        let wednesday = CalendarDay(year: 2026, month: 11, day: 25)
        XCTAssertEqual(Timetable.weekStart(offset: 0, today: wednesday), CalendarDay(year: 2026, month: 11, day: 22))
        XCTAssertEqual(Timetable.weekStart(offset: 1, today: wednesday), CalendarDay(year: 2026, month: 11, day: 29))
        XCTAssertEqual(Timetable.date(offset: 0, weekday: 3, today: wednesday), wednesday, "today lands on today")
        let sunday = CalendarDay(year: 2026, month: 11, day: 22)
        XCTAssertEqual(Timetable.weekStart(offset: 0, today: sunday), sunday)
    }

    func testWeekLabelsAndRanges() {
        let today = CalendarDay(year: 2026, month: 11, day: 25)
        XCTAssertEqual(Timetable.weekLabel(offset: 0), "This week")
        XCTAssertEqual(Timetable.weekLabel(offset: 1), "Next week")
        XCTAssertEqual(Timetable.weekLabel(offset: 3), "In 3 weeks")
        XCTAssertEqual(Timetable.weekRange(offset: 0, today: today), "22 – 28 Nov")
        XCTAssertEqual(Timetable.weekRange(offset: 1, today: today), "29 Nov – 5 Dec")
    }

    func testOneOffsOnlyShowThisWeek() {
        XCTAssertEqual(Timetable.sessions(weekday: sat, weekOffset: 0).count, 4)
        XCTAssertEqual(Timetable.sessions(weekday: sat, weekOffset: 1).count, 3, "Saturday sheds the film ahead")
        XCTAssertFalse(Timetable.sessions(weekday: sun, weekOffset: 2).contains { $0.title == "Private Rental" })
        XCTAssertEqual(Timetable.sessions(weekday: tue, weekOffset: 5).count, 4, "the repeating week carries forward")
    }
}
