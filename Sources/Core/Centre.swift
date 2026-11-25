import Foundation

/// Fixed facts about the centre.
enum Centre {
    static let name = "Al-Madinah Community Center"
    static let place = "Toledo, Ohio"

    /// The centre's own clock. "Today", "on now" and the opening hours are
    /// read in Toledo time whatever time zone the phone is set to, so a member
    /// travelling still sees the centre's day, not theirs.
    static let timeZone = TimeZone(identifier: "America/New_York") ?? .current

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }
}

/// One moment, read on the centre's clock.
struct CentreClock: Equatable {
    /// 0 = Sunday ... 6 = Saturday.
    let weekday: Int
    /// Hours since midnight, with minutes as a fraction: 17.25 is 5:15pm.
    let hour: Double
    let today: CalendarDay

    init(date: Date, calendar: Calendar = Centre.calendar) {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        today = CalendarDay(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
        weekday = today.weekday
        hour = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
    }

    init(today: CalendarDay, hour: Double) {
        self.today = today
        self.weekday = today.weekday
        self.hour = hour
    }
}
