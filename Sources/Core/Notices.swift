import Foundation

struct Notice: Identifiable, Hashable {
    let id: String
    let posted: CalendarDay
    let title: String
    let body: String
}

/// The centre's announcements. Hard-coded in the web app too (sample copy
/// there, per its README); move both to a table when the centre wants to post
/// its own.
enum NoticeBoard {
    static let all: [Notice] = [
        Notice(id: "aquafit-filling",
               posted: CalendarDay(year: 2026, month: 9, day: 26),
               title: "Aqua Fit is filling up",
               body: "Two of five places are reserved for Wednesday, 12:30pm."),
        Notice(id: "film-hind-rajab",
               posted: CalendarDay(year: 2026, month: 9, day: 24),
               title: "Film screening — Hind Rajab",
               body: "Saturday, 3:00pm in the Lecture Hall. Open to everyone, member or not."),
        Notice(id: "boys-lessons",
               posted: CalendarDay(year: 2026, month: 9, day: 17),
               title: "Boys' swimming lessons — two slots",
               body: "Tuesdays and Thursdays, 5:15pm and 6:15pm in the pool."),
        Notice(id: "evolve-sundays",
               posted: CalendarDay(year: 2026, month: 9, day: 16),
               title: "EVOLVE meets Sunday evenings",
               body: "7:00pm in the Lecture Hall. Everyone is welcome."),
    ]
}
