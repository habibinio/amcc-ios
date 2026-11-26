import Foundation

/// Who a session is for. Shown on every row, before anyone taps.
enum Audience: String, Hashable {
    case sisters, brothers, everyone, privateBooking

    var label: String {
        switch self {
        case .sisters: return "Sisters only"
        case .brothers: return "Brothers only"
        case .everyone: return "Open to everyone"
        case .privateBooking: return "Private booking"
        }
    }
}

/// One row of the centre's weekly timetable.
struct Session: Hashable, Identifiable {
    /// What a member reads, e.g. "5:15pm".
    let time: String
    /// Real 24-hour start and end (17.25 = 5:15pm). Stored, never parsed from
    /// `time`: "6:30" and "6:00" cannot be told apart by any rule.
    let start: Double
    let end: Double
    let title: String
    let place: String
    let audience: Audience
    /// "$" when there is a charge.
    let price: String
    /// A one-off, not part of the repeating week. It is not shown in future weeks.
    let once: Bool

    var id: String { "\(title)|\(start)|\(place)" }

    init(_ time: String, _ start: Double, _ end: Double, _ title: String, _ place: String,
         _ audience: Audience, price: String = "", once: Bool = false) {
        self.time = time
        self.start = start
        self.end = end
        self.title = title
        self.place = place
        self.audience = audience
        self.price = price
        self.once = once
    }

    /// Second line of a row: "Pool · until 2:00pm".
    var rowMeta: String {
        [place, "until " + DateText.hourText(end)].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Under the title in the "now" band: "Pool · $", or "At the centre".
    var bandMeta: String {
        let parts = [place, price].filter { !$0.isEmpty }
        return parts.isEmpty ? "At the centre" : parts.joined(separator: " · ")
    }

    /// The detail sheet: "10:00am – 2:00pm · Pool".
    var detailMeta: String {
        "\(time) – \(DateText.hourText(end))" + (place.isEmpty ? "" : " · \(place)")
    }

    /// The pool rule, on every pool session's detail sheet.
    var detailNote: String? {
        place == "Pool" ? Timetable.poolNote : nil
    }
}

enum SessionState: Hashable { case past, on, upcoming }

/// One line of Home's "The day" rail.
enum RailItem: Hashable, Identifiable {
    case band(name: String, done: Bool)
    case nowLine
    case session(Session, SessionState)

    var id: String {
        switch self {
        case .band(let name, _): return "band-\(name)"
        case .nowLine: return "now"
        case .session(let s, _): return "s-\(s.id)"
        }
    }
}

struct DaySummary: Equatable {
    let items: [RailItem]
    /// The first session running now.
    let live: Session?
    /// The first session still to start.
    let next: Session?
    let sessionCount: Int
}

struct OpenStatus: Equatable {
    let text: String
    let isOpen: Bool
}

/// The centre's real timetable and hours, as published in the web app.
/// Index 0 is Sunday. One source: Home and Schedule both read from here.
enum Timetable {
    static let poolNote = "Swimming ends 15 minutes before closing."
    static let maxWeeksAhead = 8

    /// Open blocks per day. Weekdays close between 2 and 5 and reopen.
    static let hours: [[(open: Double, close: Double)]] = [
        /* Sun */ [(12, 18)],
        /* Mon */ [(10, 14), (17, 21)],
        /* Tue */ [(10, 14), (17, 21)],
        /* Wed */ [(10, 14), (17, 21)],
        /* Thu */ [(10, 14), (17, 21)],
        /* Fri */ [(10, 14), (17, 21)],
        /* Sat */ [(12, 20)],
    ]

    static let bands: [(name: String, from: Double, to: Double)] = [
        ("Morning", 0, 12),
        ("Afternoon", 12, 17),
        ("Evening", 17, 24),
    ]

    private static let ladiesAM = Session("10:00am", 10, 14, "Women's Open Swim", "Pool", .sisters, price: "$")
    private static let menPM = Session("5:00pm", 17, 21, "Men's Open Swim", "Pool", .brothers, price: "$")
    private static let ladiesPM = Session("5:00pm", 17, 21, "Women's Open Swim", "Pool", .sisters, price: "$")
    private static let boys515 = Session("5:15pm", 17.25, 18, "Boys' Swimming Lessons", "Pool", .brothers)
    private static let boys615 = Session("6:15pm", 18.25, 19, "Boys' Swimming Lessons", "Pool", .brothers)

    /// Each day already in start order (a test holds it to that).
    static let week: [[Session]] = [
        /* Sun */ [
            Session("12:00pm", 12, 18, "Open to families", "Whole centre", .everyone),
            Session("12:00pm", 12, 14, "Women's Open Swim", "Pool", .sisters, price: "$"),
            Session("3:00pm", 15, 17, "Men's Open Swim", "Pool", .brothers, price: "$"),
            Session("5:00pm", 17, 21, "Private Rental", "", .privateBooking, once: true),
            Session("7:00pm", 19, 21, "EVOLVE", "Lecture Hall", .everyone),
        ],
        /* Mon */ [ladiesAM, menPM],
        /* Tue */ [ladiesAM, ladiesPM, boys515, boys615],
        /* Wed */ [
            ladiesAM,
            Session("12:30pm", 12.5, 13.5, "Aqua Fit (Water Aerobics)", "Pool · 5 places", .sisters, price: "$"),
            menPM,
        ],
        /* Thu */ [ladiesAM, ladiesPM, boys515, boys615],
        /* Fri */ [
            ladiesAM,
            menPM,
            Session("6:00pm", 18, 19.5, "MENA Children's Program", "Youth Lounge", .everyone),
        ],
        /* Sat */ [
            Session("12:00pm", 12, 20, "Open to families", "Whole centre", .everyone),
            Session("12:00pm", 12, 14, "Women's Open Swim", "Pool", .sisters, price: "$"),
            Session("3:00pm", 15, 18, "Men's Open Swim", "Pool", .brothers, price: "$"),
            Session("3:00pm", 15, 18, "Film Screening (Hind Rajab)", "Lecture Hall", .everyone, once: true),
        ],
    ]

    static func state(of session: Session, at hour: Double) -> SessionState {
        if hour >= session.end { return .past }
        if hour >= session.start { return .on }
        return .upcoming
    }

    /// Home's rail for one day: band headers, every session with its state,
    /// and a single "Now" line before the first session still to start.
    static func day(weekday: Int, hour: Double) -> DaySummary {
        let rows = week[weekday]
        var items: [RailItem] = []
        var lineDone = false
        var live: Session?
        var next: Session?

        for band in bands {
            let inBand = rows.filter { $0.start >= band.from && $0.start < band.to }
            if inBand.isEmpty { continue }
            items.append(.band(name: band.name, done: hour >= band.to))
            for session in inBand {
                let current = Self.state(of: session, at: hour)
                if current == .on && live == nil { live = session }
                if current == .upcoming && next == nil { next = session }
                if !lineDone && hour < session.start {
                    items.append(.nowLine)
                    lineDone = true
                }
                items.append(.session(session, current))
            }
        }
        if !lineDone { items.append(.nowLine) }
        return DaySummary(items: items, live: live, next: next, sessionCount: rows.count)
    }

    /// The masthead chip: "Open until 9:00pm", "Opens 5:00pm" or
    /// "Closed · opens 10:00am" (tomorrow's first opening).
    static func openStatus(weekday: Int, hour: Double) -> OpenStatus {
        let today = hours[weekday]
        if let block = today.first(where: { hour >= $0.open && hour < $0.close }) {
            return OpenStatus(text: "Open until " + DateText.hourText(block.close), isOpen: true)
        }
        if let later = today.first(where: { hour < $0.open }) {
            return OpenStatus(text: "Opens " + DateText.hourText(later.open), isOpen: false)
        }
        let tomorrow = hours[(weekday + 1) % 7]
        let opens = tomorrow.first.map { DateText.hourText($0.open) } ?? ""
        return OpenStatus(text: "Closed · opens " + opens, isOpen: false)
    }

    /// "10:00am – 2:00pm, 5:00pm – 9:00pm": the day's opening blocks on one line.
    static func hoursText(weekday: Int) -> String {
        hoursBlocks(weekday: weekday).joined(separator: ", ")
    }

    /// Each opening block of the day, e.g. ["10:00am – 2:00pm", "5:00pm – 9:00pm"].
    /// The About screen puts one per line, so every weekday row lays out alike.
    static func hoursBlocks(weekday: Int) -> [String] {
        hours[weekday].map { "\(DateText.hourText($0.open)) – \(DateText.hourText($0.close))" }
    }

    // MARK: - The week pane

    /// Sessions on `weekday` in the week `weekOffset` weeks from now.
    /// One-offs belong to this week only; later weeks show the repeating timetable.
    static func sessions(weekday: Int, weekOffset: Int) -> [Session] {
        week[weekday].filter { weekOffset == 0 || !$0.once }
    }

    /// The Sunday that starts the week `offset` weeks from `today`.
    static func weekStart(offset: Int, today: CalendarDay) -> CalendarDay {
        today.adding(days: -today.weekday + offset * 7)
    }

    static func date(offset: Int, weekday: Int, today: CalendarDay) -> CalendarDay {
        weekStart(offset: offset, today: today).adding(days: weekday)
    }

    /// "This week", "Next week", "In 3 weeks".
    static func weekLabel(offset: Int) -> String {
        switch offset {
        case 0: return "This week"
        case 1: return "Next week"
        default: return "In \(offset) weeks"
        }
    }

    /// "23 – 29 Nov", or "30 Nov – 6 Dec" across a month end.
    static func weekRange(offset: Int, today: CalendarDay) -> String {
        let a = weekStart(offset: offset, today: today)
        let b = a.adding(days: 6)
        if a.month == b.month {
            return "\(a.day) – \(b.day) \(DateText.monthName(b))"
        }
        return "\(a.day) \(DateText.monthName(a)) – \(b.day) \(DateText.monthName(b))"
    }
}
