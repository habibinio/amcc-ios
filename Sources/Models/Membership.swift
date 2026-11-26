import Foundation

/// A membership plan, as the app shows it.
struct PlanSummary: Codable, Equatable {
    let id: String
    let name: String
    /// "monthly", "annual" or "day".
    let cycle: String
    let price: Double
    /// 0 means no limit on how many people the plan covers.
    let seatLimit: Int
    let adultLimit: Int
    /// "Single", "College", "Family".
    let shortName: String

    /// "$75/mo", "$825/yr".
    var priceText: String {
        let amount = price.rounded() == price ? String(Int(price)) : String(format: "%.2f", price)
        let per: String
        switch cycle {
        case "annual": per = "yr"
        case "day": per = "day"
        default: per = "mo"
        }
        return "$\(amount)/\(per)"
    }

    /// How many people the plan covers, or nil for no limit.
    var seats: Int? { seatLimit > 0 ? seatLimit : nil }

    init(id: String, name: String, cycle: String, price: Double,
         seatLimit: Int, adultLimit: Int, shortName: String) {
        self.id = id
        self.name = name
        self.cycle = cycle
        self.price = price
        self.seatLimit = seatLimit
        self.adultLimit = adultLimit
        self.shortName = shortName
    }

    /// The database's plan wins over the built-in list (prices drift); the
    /// built-in list only supplies the short name.
    init(row: PlanRow) {
        let builtIn = Self.builtIn.first { $0.id == row.id }
        let firstWord = row.name.split(separator: " ").first.map(String.init) ?? row.name
        self.init(id: row.id,
                  name: row.name,
                  cycle: row.cycle ?? "monthly",
                  price: row.price?.value ?? 0,
                  seatLimit: row.seatLimit ?? 0,
                  adultLimit: (row.adultLimit ?? 0) > 0 ? row.adultLimit! : 2,
                  shortName: builtIn?.shortName ?? firstWord)
    }

    /// The centre's catalogue as the web app carries it (same ids and prices),
    /// used only when the plan row cannot be read.
    static let builtIn: [PlanSummary] = [
        PlanSummary(id: "pl_single_m", name: "Single", cycle: "monthly", price: 30, seatLimit: 1, adultLimit: 1, shortName: "Single"),
        PlanSummary(id: "pl_college_m", name: "College student (18–24)", cycle: "monthly", price: 25, seatLimit: 1, adultLimit: 1, shortName: "College"),
        PlanSummary(id: "pl_fam2_m", name: "Family — 2 adults, no children", cycle: "monthly", price: 50, seatLimit: 2, adultLimit: 2, shortName: "Family"),
        PlanSummary(id: "pl_fam4_m", name: "Family — 2 adults + 1–2 children", cycle: "monthly", price: 75, seatLimit: 4, adultLimit: 2, shortName: "Family"),
        PlanSummary(id: "pl_fam5_m", name: "Family — 2 adults + 3 or more children (13+)", cycle: "monthly", price: 90, seatLimit: 0, adultLimit: 2, shortName: "Family"),
        PlanSummary(id: "pl_single_a", name: "Single", cycle: "annual", price: 330, seatLimit: 1, adultLimit: 1, shortName: "Single"),
        PlanSummary(id: "pl_college_a", name: "College student (18–24)", cycle: "annual", price: 275, seatLimit: 1, adultLimit: 1, shortName: "College"),
        PlanSummary(id: "pl_fam2_a", name: "Family — 2 adults, no children", cycle: "annual", price: 600, seatLimit: 2, adultLimit: 2, shortName: "Family"),
        PlanSummary(id: "pl_fam4_a", name: "Family — 2 adults + 1–2 children", cycle: "annual", price: 825, seatLimit: 4, adultLimit: 2, shortName: "Family"),
        PlanSummary(id: "pl_fam5_a", name: "Family — 2 adults + 3 or more children (13+)", cycle: "annual", price: 990, seatLimit: 0, adultLimit: 2, shortName: "Family"),
    ]
}

/// Someone else on the member's household, from my_household_roster().
struct HouseholdPerson: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let status: String
}

/// Everything the app shows about the signed-in member, built from the rows.
/// Also what is saved on the phone so the card still shows with no signal.
struct MembershipSnapshot: Codable, Equatable {
    var memberID: String
    var name: String
    /// `members.fob_id` with whitespace removed; nil until a number is issued.
    var cardCode: String?
    var dob: CalendarDay?
    var plan: PlanSummary?
    /// The household's expiry, else the member's.
    var expiry: CalendarDay?
    /// `members.balance` (the payer's balance holds the family dues).
    var balance: Double
    /// The household's status, else the member's: active / expired / pending / suspended.
    var status: String
    /// Everyone else on the household. Saved with the offline card too.
    var others: [HouseholdPerson]
    /// True when `others` is the real household. Nil only in a card saved by
    /// an older version of the app, which left the household off: then the
    /// screens say less (no head count) rather than "1 person".
    var householdKnown: Bool?

    var knowsHousehold: Bool { householdKnown == true }

    /// Mirrors the web app's loadMe(): the household's plan, expiry and status
    /// win over the member's own; the balance is always the member's.
    static func make(member: MemberRow, household: HouseholdRow?,
                     roster: [RosterRow], plan: PlanRow?) -> MembershipSnapshot {
        let planID = Self.planID(member: member, household: household)
        let planSummary = plan.map(PlanSummary.init(row:))
            ?? planID.flatMap { id in PlanSummary.builtIn.first { $0.id == id } }

        let others = roster
            .filter { $0.id != member.id }
            .map { HouseholdPerson(id: $0.id,
                                   name: fullName($0.firstName, $0.lastName),
                                   status: $0.status ?? "") }

        let name = fullName(member.firstName, member.lastName)
        return MembershipSnapshot(
            memberID: member.id,
            name: name.isEmpty ? "Member" : name,
            cardCode: CardNumber.payload(member.fobID),
            dob: CalendarDay(iso: member.dob),
            plan: planSummary,
            expiry: CalendarDay(iso: nonEmpty(household?.expiry) ?? member.expiry),
            balance: member.balance?.value ?? 0,
            status: nonEmpty(household?.status) ?? member.status ?? "",
            others: others,
            householdKnown: true)
    }

    /// The plan to look up: the household's, else the member's own.
    static func planID(member: MemberRow, household: HouseholdRow?) -> String? {
        nonEmpty(household?.planID) ?? nonEmpty(member.planID)
    }

    /// The copy kept on the phone: the card, who is on it, and the last-known
    /// standing, so the saved card reads the same as the live one. The desk
    /// never trusts it; it looks the number up live.
    var offlineCopy: MembershipSnapshot { self }

    // MARK: - What the screens print

    var cardNumberText: String { CardNumber.display(cardCode) ?? "No card yet" }

    var planShortName: String { plan?.shortName ?? "No plan" }

    var peopleCount: Int { 1 + others.count }

    /// Under the name on the card: "Family · 4 people" (just "Family" when an
    /// older saved card does not know the household).
    var cardPlanLine: String {
        guard knowsHousehold else { return planShortName }
        return "\(planShortName) · \(peopleCount) \(peopleCount == 1 ? "person" : "people")"
    }

    func isExpired(today: CalendarDay) -> Bool {
        guard let expiry else { return false }
        return expiry < today
    }

    /// "Paid up", "$96.00 due", or the record's own status when it is not active.
    var standing: String {
        let s = status.trimmingCharacters(in: .whitespaces)
        if !s.isEmpty && s.lowercased() != "active" { return Self.capitalised(s) }
        return balance > 0 ? DateText.money(balance) + " due" : "Paid up"
    }

    var isPaidUp: Bool { standing == "Paid up" }

    /// "renews 14 Oct" / "expired 14 Oct", or nil when no date is on file.
    func renewalText(today: CalendarDay) -> String? {
        guard let expiry else { return nil }
        let word = isExpired(today: today) ? "expired" : "renews"
        return "\(word) \(DateText.shortDay(expiry, today: today))"
    }

    /// Home's footer: "Family membership" (and the renewal, set bold by the view).
    var membershipLead: String { "\(planShortName) membership" }

    var planTitle: String { plan?.name ?? "No plan on file" }

    /// "$75/mo · renews 14 Oct" (the view adds " · <standing>" in bold).
    func planDetail(today: CalendarDay) -> String {
        [plan?.priceText, renewalText(today: today)].compactMap { $0 }.joined(separator: " · ")
    }

    var paymentTitle: String {
        balance > 0 ? DateText.money(balance) + " owed" : "Nothing owed"
    }

    /// "2 of 4", or "3 people" when the plan has no limit; nil when an older
    /// saved card does not know the household.
    var householdCountText: String? {
        guard knowsHousehold else { return nil }
        if let seats = plan?.seats { return "\(peopleCount) of \(seats)" }
        return "\(peopleCount) \(peopleCount == 1 ? "person" : "people")"
    }

    /// The last row of the household list. Nil when there is no plan, or
    /// when an older saved card does not know the household.
    var addPersonRow: (title: String, detail: String)? {
        guard let plan, knowsHousehold else { return nil }
        guard let seats = plan.seats else { return ("Add someone", "No limit on this plan") }
        if peopleCount >= seats {
            return ("Your card is full", "Your plan covers \(seats) — change plan for more")
        }
        return ("Add someone", "\(seats - peopleCount) of \(seats) places free")
    }

    /// Under the member's own name in the household list: "Member 3000 0142 · Age 38".
    func ownLine(today: CalendarDay) -> String {
        var parts: [String] = []
        if let number = CardNumber.display(cardCode) {
            parts.append("Member \(number)")
        } else if !status.isEmpty {
            parts.append(Self.capitalised(status))
        }
        if let dob, let age = DateText.age(dob: dob, today: today) { parts.append("Age \(age)") }
        return parts.joined(separator: " · ")
    }

    static func capitalised(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }

    private static func fullName(_ first: String?, _ last: String?) -> String {
        "\(first ?? "") \(last ?? "")".trimmingCharacters(in: .whitespaces)
    }
}

/// "" and whitespace mean "not set", as in the web app (and the database).
func nonEmpty(_ text: String?) -> String? {
    guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
    return t
}
