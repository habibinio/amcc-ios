import Foundation

/// Who something at the centre is for. Shown in words on every row, never
/// by colour alone.
enum Audience: String, Codable, Hashable, CaseIterable {
    case sisters, brothers, everyone

    /// "Sisters only", "Brothers only", "Open to everyone".
    var label: String {
        switch self {
        case .sisters: return "Sisters only"
        case .brothers: return "Brothers only"
        case .everyone: return "Open to everyone"
        }
    }

    /// The portal's `classes.gender`: "Sisters only", "Brothers only",
    /// "Co-ed", or words like "Women" / "Men". Anything else is for everyone.
    init(gender: String?) {
        let g = (gender ?? "").lowercased()
        // "women" contains "men", so sisters are checked first.
        let sisters = ["sister", "women", "woman", "female", "ladies", "girls"]
        let brothers = ["brother", "men", "male", "boys"]
        if sisters.contains(where: { g.contains($0) }) {
            self = .sisters
        } else if brothers.contains(where: { g.contains($0) }) {
            self = .brothers
        } else {
            self = .everyone
        }
    }
}

/// One opening block of a day: 10:00am to 2:00pm, sisters' hours.
struct OpenBlock: Hashable {
    let open: Double
    let close: Double
    let audience: Audience

    /// "10:00am – 2:00pm"
    var text: String { "\(DateText.hourText(open)) – \(DateText.hourText(close))" }

    /// "Sisters' hours", "Brothers' hours", "Everyone".
    var whoText: String {
        switch audience {
        case .sisters: return "Sisters' hours"
        case .brothers: return "Brothers' hours"
        case .everyone: return "Everyone"
        }
    }
}

struct OpenStatus: Equatable {
    /// "Open until 2:00pm", "Opens 5:00pm", "Closed · opens 10:00am tomorrow".
    let text: String
    let isOpen: Bool
    /// "Sisters' hours" while open in a sisters' block, and so on.
    let who: String?
}

/// The centre's posted hours (the owner's own words, migration 031): weekdays
/// 10–2 sisters; 5–9 sisters on Tuesday and Thursday, brothers on Monday,
/// Wednesday and Friday; Saturday 12–8 and Sunday 12–6 for everyone.
/// Index 0 is Sunday.
enum Hours {
    static let week: [[OpenBlock]] = [
        /* Sun */ [OpenBlock(open: 12, close: 18, audience: .everyone)],
        /* Mon */ [OpenBlock(open: 10, close: 14, audience: .sisters), OpenBlock(open: 17, close: 21, audience: .brothers)],
        /* Tue */ [OpenBlock(open: 10, close: 14, audience: .sisters), OpenBlock(open: 17, close: 21, audience: .sisters)],
        /* Wed */ [OpenBlock(open: 10, close: 14, audience: .sisters), OpenBlock(open: 17, close: 21, audience: .brothers)],
        /* Thu */ [OpenBlock(open: 10, close: 14, audience: .sisters), OpenBlock(open: 17, close: 21, audience: .sisters)],
        /* Fri */ [OpenBlock(open: 10, close: 14, audience: .sisters), OpenBlock(open: 17, close: 21, audience: .brothers)],
        /* Sat */ [OpenBlock(open: 12, close: 20, audience: .everyone)],
    ]

    static let poolNote = "Swimming ends 15 minutes before closing."

    static func blocks(weekday: Int) -> [OpenBlock] {
        week[((weekday % 7) + 7) % 7]
    }

    /// Open now, opening later today, or closed until the next opening.
    static func status(weekday: Int, hour: Double) -> OpenStatus {
        let today = blocks(weekday: weekday)
        if let block = today.first(where: { hour >= $0.open && hour < $0.close }) {
            return OpenStatus(text: "Open until " + DateText.hourText(block.close), isOpen: true,
                              who: block.audience == .everyone ? nil : block.whoText)
        }
        if let later = today.first(where: { hour < $0.open }) {
            return OpenStatus(text: "Opens " + DateText.hourText(later.open), isOpen: false, who: nil)
        }
        let tomorrow = blocks(weekday: weekday + 1)
        let opens = tomorrow.first.map { " · opens " + DateText.hourText($0.open) + " tomorrow" } ?? ""
        return OpenStatus(text: "Closed" + opens, isOpen: false, who: nil)
    }
}
