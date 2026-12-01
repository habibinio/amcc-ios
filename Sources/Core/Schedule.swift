import Foundation

// The centre's calendar as the portal keeps it (migrations 001 and 031):
// `classes` (what is offered), `class_sessions` (when a class meets: on a date,
// or weekly on a weekday, optionally only some weeks of the month), and
// `events` (one-off things on a date). Staff and the desk assistant keep them;
// the app only reads. Anyone may read them (RLS *_public_read); a guest gets
// fewer columns (no session notes, no event descriptions).

/// `classes`
struct ClassRow: Codable, Equatable {
    let id: String
    let name: String
    let instructor: String?
    let room: String?
    let gender: String?
    let age: String?
    let priceMember: FlexibleNumber?

    static let columns = "id,name,instructor,room,gender,age,price_member"

    enum CodingKeys: String, CodingKey {
        case id, name, instructor, room, gender, age
        case priceMember = "price_member"
    }
}

/// `class_sessions`
struct ClassSessionRow: Codable, Equatable {
    let id: String
    let classID: String
    let kind: String?
    let weekday: Int?
    let weeks: String?
    let date: String?
    let startTime: String?
    let endTime: String?
    let room: String?
    let note: String?
    let startsOn: String?
    let endsOn: String?

    static let publicColumns = "id,class_id,kind,weekday,weeks,date,start_time,end_time,room,starts_on,ends_on"
    static let memberColumns = publicColumns + ",note"

    enum CodingKeys: String, CodingKey {
        case id, kind, weekday, weeks, date, room, note
        case classID = "class_id"
        case startTime = "start_time"
        case endTime = "end_time"
        case startsOn = "starts_on"
        case endsOn = "ends_on"
    }
}

/// `events` (meetings are staff-only; RLS leaves them out)
struct EventRow: Codable, Equatable {
    let id: String
    let date: String?
    let title: String?
    let type: String?
    let time: String?
    let endTime: String?
    let descr: String?

    static let publicColumns = "id,date,title,type,time,end_time"
    static let memberColumns = publicColumns + ",descr"

    enum CodingKeys: String, CodingKey {
        case id, date, title, type, time, descr
        case endTime = "end_time"
    }
}

/// Everything the calendar needs, as loaded (and saved for no signal).
struct CalendarData: Codable, Equatable {
    var classes: [ClassRow] = []
    var sessions: [ClassSessionRow] = []
    var events: [EventRow] = []
    /// When it was loaded, for "Updated 5:30 PM" when it is the saved copy.
    var loadedAt: Date?

    var isEmpty: Bool { sessions.isEmpty && events.isEmpty }
}

/// One thing on one day of the calendar.
struct CalendarItem: Identifiable, Hashable {
    enum Category: String, CaseIterable, Hashable {
        case pool, classes, events

        var label: String {
            switch self {
            case .pool: return "Pool"
            case .classes: return "Classes"
            case .events: return "Events"
            }
        }
    }

    let id: String
    let day: CalendarDay
    /// Hours since midnight (17.25 = 5:15pm); nil when the time is not known.
    let start: Double?
    let end: Double?
    let title: String
    let place: String
    let audience: Audience
    let category: Category
    /// The members' price, when there is one.
    let price: Double?
    let instructor: String
    let note: String

    /// "5:15pm", or "All day".
    var timeText: String { start.map(DateText.hourText) ?? "All day" }

    /// "5:15pm – 6:00pm", "From 5:15pm", or "All day".
    var timeRangeText: String {
        guard let start else { return "All day" }
        guard let end, end > start else { return "From " + DateText.hourText(start) }
        return "\(DateText.hourText(start)) – \(DateText.hourText(end))"
    }

    /// "Pool · $5 for members".
    var detailLine: String {
        var parts: [String] = []
        if !place.isEmpty { parts.append(place) }
        if let price, price > 0 { parts.append(DateText.price(price) + " for members") }
        return parts.joined(separator: " · ")
    }

    /// Whether it is on, over or still to come at `hour` on its own day.
    func state(at hour: Double) -> State {
        guard let start else { return .upcoming }
        let finish = end ?? start + 1
        if hour >= finish { return .past }
        if hour >= start { return .on }
        return .upcoming
    }

    enum State: Hashable { case past, on, upcoming }
}

/// The filters at the top of Schedule.
struct ScheduleFilter: Equatable {
    enum Who: String, CaseIterable, Hashable {
        case all, sisters, brothers

        var label: String {
            switch self {
            case .all: return "Everyone"
            case .sisters: return "For sisters"
            case .brothers: return "For brothers"
            }
        }
    }

    var who: Who = .all
    /// Nil means every category.
    var category: CalendarItem.Category?

    var isActive: Bool { who != .all || category != nil }

    /// "For sisters" keeps what sisters may go to: sisters-only and open to everyone.
    func keeps(_ item: CalendarItem) -> Bool {
        if let category, item.category != category { return false }
        switch who {
        case .all: return true
        case .sisters: return item.audience != .brothers
        case .brothers: return item.audience != .sisters
        }
    }
}

enum Schedule {
    /// How far ahead the calendar reaches.
    static let daysAhead = 56

    /// "10:00", "10:00:00" or "17:30" -> 10.0 / 17.5. Nil for anything else.
    static func hours(_ text: String?) -> Double? {
        guard let raw = text?.trimmingCharacters(in: .whitespaces), !raw.isEmpty else { return nil }
        let parts = raw.split(separator: ":")
        guard parts.count >= 2, let h = Int(parts[0]), let m = Int(parts[1]),
              (0...24).contains(h), (0...59).contains(m) else { return nil }
        return Double(h) + Double(m) / 60
    }

    /// The portal's sessionRuns(): a dated session on its date; a weekly one on
    /// its weekday, between its first and last day, in the weeks of the month
    /// it names ("1,3" = the 1st and 3rd), or every week ("all" or empty).
    static func runs(_ s: ClassSessionRow, on day: CalendarDay) -> Bool {
        if (s.kind ?? "date") == "date" {
            return CalendarDay(iso: s.date) == day
        }
        guard let weekday = s.weekday, weekday == day.weekday else { return false }
        if let from = CalendarDay(iso: s.startsOn), day < from { return false }
        if let to = CalendarDay(iso: s.endsOn), day > to { return false }
        let weeks = (s.weeks ?? "").trimmingCharacters(in: .whitespaces)
        if weeks.isEmpty || weeks == "all" { return true }
        let weekOfMonth = String((day.day + 6) / 7)
        return weeks.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.contains(weekOfMonth)
    }

    /// Everything on `day`, by time (all-day things first).
    static func items(on day: CalendarDay, in data: CalendarData) -> [CalendarItem] {
        let classes = Dictionary(data.classes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var out: [CalendarItem] = []

        for s in data.sessions where runs(s, on: day) {
            guard let c = classes[s.classID] else { continue }
            let room = nonEmpty(s.room) ?? nonEmpty(c.room) ?? ""
            let place = room.prefix(1).uppercased() + room.dropFirst()
            out.append(CalendarItem(
                id: "s:\(s.id):\(day.iso)",
                day: day,
                start: hours(s.startTime),
                end: hours(s.endTime),
                title: c.name,
                place: place,
                audience: Audience(gender: c.gender),
                category: room.lowercased().contains("pool") ? .pool : .classes,
                price: c.priceMember?.value,
                instructor: nonEmpty(c.instructor) ?? "",
                note: nonEmpty(s.note) ?? ""))
        }

        for e in data.events where CalendarDay(iso: e.date) == day {
            guard let title = nonEmpty(e.title) else { continue }
            out.append(CalendarItem(
                id: "e:\(e.id)",
                day: day,
                start: hours(e.time),
                end: hours(e.endTime),
                title: title,
                place: "",
                audience: .everyone,
                category: .events,
                price: nil,
                instructor: "",
                note: nonEmpty(e.descr) ?? ""))
        }

        return out.sorted { a, b in
            switch (a.start, b.start) {
            case let (x?, y?) where x != y: return x < y
            case (nil, _?): return true
            case (_?, nil): return false
            default: return (a.title, a.id) < (b.title, b.id)
            }
        }
    }

    /// Home's "Today": what is on now, then the next few still to start.
    static func nowAndNext(on day: CalendarDay, at hour: Double, in data: CalendarData,
                           limit: Int = 3) -> [CalendarItem] {
        let today = items(on: day, in: data)
        let on = today.filter { $0.state(at: hour) == .on }
        let next = today.filter { $0.state(at: hour) == .upcoming }
        return Array((on + next).prefix(limit))
    }

    /// The first day from `day` (within `days`) that has anything, for an
    /// empty day's "Next: Thursday" line.
    static func nextDayWithItems(after day: CalendarDay, in data: CalendarData,
                                 filter: ScheduleFilter, days: Int = 14) -> CalendarDay? {
        for offset in 1...days {
            let d = day.adding(days: offset)
            if items(on: d, in: data).contains(where: filter.keeps) { return d }
        }
        return nil
    }
}
