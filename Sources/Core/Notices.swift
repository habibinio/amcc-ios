import Foundation

struct Notice: Identifiable, Hashable {
    let id: String
    let posted: CalendarDay
    let title: String
    let body: String
    /// The last day the notice is about, for a one-off event (the day of a
    /// screening). After it the notice is not shown at all.
    var until: CalendarDay?

    /// How long a notice keeps the "new" look (gold edge, red dot, a count on
    /// the tab) until it is opened. After that it is shown plainly.
    static let newForDays = 14

    func isOver(today: CalendarDay) -> Bool {
        guard let until else { return false }
        return until < today
    }

    func isNew(today: CalendarDay) -> Bool {
        posted.days(until: today) < Self.newForDays
    }
}

/// The centre's announcements. Hard-coded in the web app too (sample copy
/// there, per its README); move both to a table when the centre wants to post
/// its own. The web app shows every notice for good and marks each unread
/// until opened, however old; here a past event is hidden and an old notice
/// is not dressed as new.
enum NoticeBoard {
    static let all: [Notice] = [
        Notice(id: "aquafit-filling",
               posted: CalendarDay(year: 2026, month: 9, day: 26),
               title: "Aqua Fit is filling up",
               body: "Two of five places are reserved for Wednesday, 12:30pm."),
        Notice(id: "film-hind-rajab",
               posted: CalendarDay(year: 2026, month: 9, day: 24),
               title: "Film screening — Hind Rajab",
               body: "Saturday, 3:00pm in the Lecture Hall. Open to everyone, member or not.",
               until: CalendarDay(year: 2026, month: 9, day: 26)),
        Notice(id: "boys-lessons",
               posted: CalendarDay(year: 2026, month: 9, day: 17),
               title: "Boys' swimming lessons — two slots",
               body: "Tuesdays and Thursdays, 5:15pm and 6:15pm in the pool."),
        Notice(id: "evolve-sundays",
               posted: CalendarDay(year: 2026, month: 9, day: 16),
               title: "EVOLVE meets Sunday evenings",
               body: "7:00pm in the Lecture Hall. Everyone is welcome."),
    ]

    /// The notices to show on `today`: every one whose event has not passed.
    static func current(today: CalendarDay) -> [Notice] {
        all.filter { !$0.isOver(today: today) }
    }
}
