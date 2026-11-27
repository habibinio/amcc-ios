import Foundation

/// Fixed facts about the centre.
enum Centre {
    static let name = "Al-Madinah Community Center"
    static let place = "Toledo, Ohio"

    // The centre's public contact, as the live Contact and Privacy pages
    // print it (GymInsight Settings -> Contact Info, chosen by the owner).
    static let street = "5424 Airport Hwy"
    static let cityLine = "Toledo, OH 43615"
    static let phone = "(419) 776-1933"
    static let email = "info@al-madinahcc.com"

    static let phoneURL = URL(string: "tel:+14197761933")!
    static let emailURL = URL(string: "mailto:info@al-madinahcc.com")!
    static let mapsURL = URL(string: "https://maps.apple.com/?address=5424%20Airport%20Hwy,%20Toledo,%20OH%2043615&q=Al-Madinah%20Community%20Center")!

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
