import Foundation

/// A calendar date with no time and no time zone: what Postgres calls `date`.
///
/// Expiry dates, dates of birth and notice dates are all plain days. Keeping
/// them as year/month/day (and doing day arithmetic on a day count) means a
/// renewal date can never slide by one because of the phone's time zone or a
/// daylight-saving change.
struct CalendarDay: Hashable, Comparable, Codable {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// "2026-10-14". Also accepts a timestamp ("2026-10-14T00:00:00+00:00")
    /// and keeps only its date part. Returns nil for nil, "", or a date that
    /// does not exist (2026-02-30).
    init?(iso: String?) {
        guard let raw = iso?.trimmingCharacters(in: .whitespacesAndNewlines),
              raw.count >= 10 else { return nil }
        let parts = raw.prefix(10).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              (1...12).contains(m), (1...31).contains(d) else { return nil }
        let candidate = CalendarDay(year: y, month: m, day: d)
        // Round-trip through the day count rejects 30 February and friends.
        guard CalendarDay(ordinal: candidate.ordinal) == candidate else { return nil }
        self = candidate
    }

    /// The day `date` falls on, read on `calendar`'s clock.
    init(_ date: Date, calendar: Calendar) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    /// Days since 1970-01-01 (that day is 0).
    var ordinal: Int {
        Self.daysFromCivil(year: year, month: month, day: day)
    }

    init(ordinal: Int) {
        let c = Self.civilFromDays(ordinal)
        self.init(year: c.year, month: c.month, day: c.day)
    }

    /// 0 = Sunday ... 6 = Saturday.
    var weekday: Int {
        // 1970-01-01 was a Thursday (4).
        ((ordinal % 7) + 7 + 4) % 7
    }

    var iso: String {
        func pad(_ n: Int, _ width: Int) -> String {
            let s = String(n)
            return String(repeating: "0", count: max(0, width - s.count)) + s
        }
        return "\(pad(year, 4))-\(pad(month, 2))-\(pad(day, 2))"
    }

    func adding(days: Int) -> CalendarDay {
        CalendarDay(ordinal: ordinal + days)
    }

    func days(until other: CalendarDay) -> Int {
        other.ordinal - ordinal
    }

    static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
        lhs.ordinal < rhs.ordinal
    }

    // Howard Hinnant's civil-calendar algorithms (proleptic Gregorian).
    private static func daysFromCivil(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    private static func civilFromDays(_ days: Int) -> (year: Int, month: Int, day: Int) {
        let z = days + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (m <= 2 ? y + 1 : y, m, d)
    }
}
