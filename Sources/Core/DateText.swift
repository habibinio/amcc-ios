import Foundation

/// The small pieces of date and time copy the web app prints, ported exactly.
enum DateText {
    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
                         "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    static let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday",
                           "Thursday", "Friday", "Saturday"]
    static let dayInitials = ["S", "M", "T", "W", "T", "F", "S"]

    static func monthName(_ day: CalendarDay) -> String {
        months[max(0, min(11, day.month - 1))]
    }

    /// "14 Oct", or "14 Oct 2027" once it is not this year.
    static func shortDay(_ day: CalendarDay, today: CalendarDay) -> String {
        let base = "\(day.day) \(monthName(day))"
        return day.year == today.year ? base : "\(base) \(day.year)"
    }

    /// 13.5 -> "1:30pm", 17.25 -> "5:15pm", 12 -> "12:00pm".
    static func hourText(_ hours: Double) -> String {
        var h = Int(hours.rounded(.down))
        var m = Int(((hours - Double(h)) * 60).rounded())
        if m == 60 { h += 1; m = 0 }
        let ampm = h % 24 >= 12 ? "pm" : "am"
        let h12 = h % 12 == 0 ? 12 : h % 12
        return "\(h12):" + (m < 10 ? "0\(m)" : "\(m)") + ampm
    }

    /// How a notice's date reads: "Today", "Yesterday", "3 days ago", then
    /// the date itself once it is a week old.
    static func postedText(_ posted: CalendarDay, today: CalendarDay) -> String {
        let n = posted.days(until: today)
        if n <= 0 { return "Today" }
        if n == 1 { return "Yesterday" }
        if n < 7 { return "\(n) days ago" }
        return shortDay(posted, today: today)
    }

    /// Whole years old on `today`, or nil when it makes no sense.
    static func age(dob: CalendarDay, today: CalendarDay) -> Int? {
        var years = today.year - dob.year
        if (today.month, today.day) < (dob.month, dob.day) { years -= 1 }
        return (0..<130).contains(years) ? years : nil
    }

    /// "$96.00"
    static func money(_ amount: Double) -> String {
        String(format: "$%.2f", amount)
    }

    /// "3:42 PM" on the centre's clock (the web app's toLocaleTimeString).
    static func clock(_ date: Date, timeZone: TimeZone = Centre.timeZone) -> String {
        formatter("h:mm a", timeZone).string(from: date)
    }

    /// "Tuesday, November 25" on the centre's clock.
    static func longDate(_ date: Date, timeZone: TimeZone = Centre.timeZone) -> String {
        formatter("EEEE, MMMM d", timeZone).string(from: date)
    }

    /// "Tue, Nov 24" on the centre's clock, where the long form does not fit.
    static func shortDate(_ date: Date, timeZone: TimeZone = Centre.timeZone) -> String {
        formatter("EEE, MMM d", timeZone).string(from: date)
    }

    private static func formatter(_ format: String, _ timeZone: TimeZone) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = format
        return f
    }
}
