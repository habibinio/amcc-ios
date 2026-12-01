import Foundation

struct Notice: Identifiable, Hashable, Codable {
    enum Kind: String, Codable, Hashable {
        case info, event, urgent

        /// `announcements.type`: 'event', 'urgent', 'info' or '' (= info).
        init(type: String?) {
            self = Kind(rawValue: (type ?? "").trimmingCharacters(in: .whitespaces).lowercased()) ?? .info
        }
    }

    let id: String
    let posted: CalendarDay
    let title: String
    let body: String
    /// The last day the notice is about, for a one-off event. After it the
    /// notice is not shown at all. (The centre's announcements carry no such
    /// date yet; kept for when they do.)
    var until: CalendarDay?
    var kind: Kind = .info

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

/// The centre's announcements: the `announcements` rows staff send from the
/// portal (RLS: anyone signed in reads the ones with status 'sent'), picked for
/// this member the way the portal's announcementForMember() picks them.
/// Demo mode answers with sample rows (Sources/Demo); a real build has no
/// built-in notices at all.
enum NoticeBoard {
    /// How many rows to ask for, newest first.
    static let limit = 50
    /// Older notices are not shown: a notice board, not an archive.
    static let maxAgeDays = 90

    /// The notices for `membership` on `today`, newest first.
    static func notices(from rows: [AnnouncementRow], for membership: MembershipSnapshot?,
                        today: CalendarDay) -> [Notice] {
        rows.compactMap { row -> Notice? in
            guard let posted = CalendarDay(iso: row.date),
                  let title = nonEmpty(row.title),
                  posted.days(until: today) <= maxAgeDays,
                  isFor(audience: row.audience, membership: membership, today: today)
            else { return nil }
            return Notice(id: row.id, posted: posted, title: title,
                          body: (row.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                          kind: Notice.Kind(type: row.type))
        }
        .sorted { ($0.posted, $1.id) > ($1.posted, $0.id) }
    }

    /// The portal's rule (announcementForMember in amcc.html): staff-only
    /// notices never reach a member; 'active' needs an active membership;
    /// 'expiring' needs an expiry in the next 30 days; anything else is for all.
    static func isFor(audience: String?, membership m: MembershipSnapshot?, today: CalendarDay) -> Bool {
        let audience = (nonEmpty(audience) ?? "all").lowercased()
        // A guest (no membership) sees only what is for everyone.
        guard let m else { return audience == "all" }
        switch audience {
        case "staff":
            return false
        case "active":
            return m.status.trimmingCharacters(in: .whitespaces).lowercased() == "active"
        case "expiring":
            guard let expiry = m.expiry else { return false }
            return expiry >= today && expiry <= today.adding(days: 30)
        default:
            return true
        }
    }

    /// The notices to show on `today`: every one whose event has not passed.
    static func current(_ notices: [Notice], today: CalendarDay) -> [Notice] {
        notices.filter { !$0.isOver(today: today) }
    }
}
