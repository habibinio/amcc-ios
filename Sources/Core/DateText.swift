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

    /// "$5", or "$5.50" when there are cents.
    static func price(_ amount: Double) -> String {
        amount.rounded() == amount ? "$\(Int(amount))" : money(amount)
    }

    /// "Today", "Tomorrow", "Yesterday", or "Thursday 26 Nov" (with the year
    /// when it is not this year).
    static func dayTitle(_ day: CalendarDay, today: CalendarDay) -> String {
        switch today.days(until: day) {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default: return "\(dayNames[day.weekday]) \(shortDay(day, today: today))"
        }
    }

    /// "Good morning", "Good afternoon", "Good evening" by the centre's clock.
    static func greeting(hour: Double) -> String {
        if hour < 12 { return "Good morning" }
        if hour < 17 { return "Good afternoon" }
        return "Good evening"
    }

    /// A typed date of birth: "3/14/1988", "03/14/1988", "3-14-1988" (US order),
    /// or "1988-03-14". Nil for anything else, or a day that does not exist.
    static func parseTypedDate(_ text: String) -> CalendarDay? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.count == 10, t.split(separator: "-").first?.count == 4, let iso = CalendarDay(iso: t) {
            return iso
        }
        let parts = t.split(whereSeparator: { $0 == "/" || $0 == "-" || $0 == "." })
        guard parts.count == 3, let m = Int(parts[0]), let d = Int(parts[1]), let y = Int(parts[2]),
              parts[2].count == 4 else { return nil }
        let iso = String(format: "%04d-%02d-%02d", y, m, d)
        return CalendarDay(iso: iso)
    }

    /// "14 March 1988"
    static func longDay(_ day: CalendarDay) -> String {
        let names = ["January", "February", "March", "April", "May", "June", "July",
                     "August", "September", "October", "November", "December"]
        return "\(day.day) \(names[max(0, min(11, day.month - 1))]) \(day.year)"
    }

    /// "Tue 24 Nov" for a visit list.
    static func visitDay(_ day: CalendarDay, today: CalendarDay) -> String {
        let short = String(dayNames[day.weekday].prefix(3))
        return "\(short) \(shortDay(day, today: today))"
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
