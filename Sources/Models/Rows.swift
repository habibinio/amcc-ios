import Foundation

// The rows the app reads, shaped exactly like PostgREST returns them for the
// web member app's queries. Column names come from amcc/supabase/migrations
// (001 members + membership_plans, 019 households + my_household_roster).
//
// Every query selects named columns rather than "*", so the phone never
// receives fields it does not show (medical notes are never read; contact
// details only on the screen that edits them).

/// A Postgres `numeric`. PostgREST sends it as a JSON number, but a string is
/// accepted too so a change in how it is serialised cannot break sign-in.
struct FlexibleNumber: Codable, Equatable {
    let value: Double

    init(_ value: Double) { self.value = value }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self) {
            value = number
        } else if let text = try? container.decode(String.self),
                  let number = Double(text.trimmingCharacters(in: .whitespaces)) {
            value = number
        } else {
            throw DecodingError.dataCorruptedError(in: container,
                debugDescription: "Expected a number or a numeric string")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

/// `checkins`, the member's own (RLS checkins_self_read).
struct CheckinRow: Decodable, Equatable, Identifiable {
    let id: String
    let date: String?
    let time: String?
    let result: String?
    let method: String?

    static let columns = "id,date,time,result,method"

    var day: CalendarDay? { CalendarDay(iso: date) }

    /// "5:32 PM" from "17:32" or "17:32:10".
    var timeText: String {
        guard let hours = Schedule.hours(time) else { return "" }
        return DateText.hourText(hours)
    }

    /// How the visit was recorded, in the member's words.
    var methodText: String {
        switch (method ?? "").lowercased() {
        case "scan": return "Card scanned at the desk"
        case "kiosk": return "Checked in at the kiosk"
        case "name": return "Checked in by name at the desk"
        case "manual": return "Added by the front desk"
        default: return "Checked in"
        }
    }
}

/// The contact details a member may change themselves (members_update RLS;
/// the guard trigger keeps plan, status, money and card number out of reach).
struct ProfileRow: Codable, Equatable {
    var email: String?
    var phone: String?
    var address: String?
    var emergencyName: String?
    var emergencyPhone: String?

    static let columns = "email,phone,address,emergency_name,emergency_phone"

    enum CodingKeys: String, CodingKey {
        case email, phone, address
        case emergencyName = "emergency_name"
        case emergencyPhone = "emergency_phone"
    }
}

/// `member_contact_prefs`: how the centre may contact the member.
struct ContactPrefs: Codable, Equatable {
    var emailOK: Bool = true
    var smsOK: Bool = false
    var marketingOK: Bool = false
    /// When the member agreed to texts (kept as the record of consent).
    var smsConsentAt: String?

    static let columns = "email_ok,sms_ok,marketing_ok,sms_consent_at"

    enum CodingKeys: String, CodingKey {
        case emailOK = "email_ok"
        case smsOK = "sms_ok"
        case marketingOK = "marketing_ok"
        case smsConsentAt = "sms_consent_at"
    }

    init(emailOK: Bool = true, smsOK: Bool = false, marketingOK: Bool = false, smsConsentAt: String? = nil) {
        self.emailOK = emailOK
        self.smsOK = smsOK
        self.marketingOK = marketingOK
        self.smsConsentAt = smsConsentAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        emailOK = (try c.decodeIfPresent(Bool.self, forKey: .emailOK)) ?? true
        smsOK = (try c.decodeIfPresent(Bool.self, forKey: .smsOK)) ?? false
        marketingOK = (try c.decodeIfPresent(Bool.self, forKey: .marketingOK)) ?? false
        smsConsentAt = try c.decodeIfPresent(String.self, forKey: .smsConsentAt)
    }
}

/// What the app may switch on from the server (`app_features()`); all off
/// when the server does not have the function.
struct AppFeatures: Decodable, Equatable {
    /// Members may make their own app login and link it to their record.
    var selfLogin: Bool = false

    init(selfLogin: Bool = false) { self.selfLogin = selfLogin }

    enum CodingKeys: String, CodingKey { case selfLogin = "self_login" }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        selfLogin = (try c.decodeIfPresent(Bool.self, forKey: .selfLogin)) ?? false
    }
}

/// `members`, the signed-in member's own row (RLS: auth_id = auth.uid()).
struct MemberRow: Decodable, Equatable {
    let id: String
    let fobID: String?
    let firstName: String?
    let lastName: String?
    let dob: String?
    let status: String?
    let expiry: String?
    let balance: FlexibleNumber?
    let planID: String?
    let householdID: String?

    static let columns = "id,fob_id,first_name,last_name,dob,status,expiry,balance,plan_id,household_id"

    enum CodingKeys: String, CodingKey {
        case id
        case fobID = "fob_id"
        case firstName = "first_name"
        case lastName = "last_name"
        case dob, status, expiry, balance
        case planID = "plan_id"
        case householdID = "household_id"
    }
}

/// `households`, the member's own household (RLS: id = my_household_id()).
/// The household owns the plan, the expiry and the status; the payer owns the money.
struct HouseholdRow: Decodable, Equatable {
    let id: String
    let name: String?
    let planID: String?
    let status: String?
    let expiry: String?

    static let columns = "id,name,plan_id,status,expiry"

    enum CodingKeys: String, CodingKey {
        case id, name, status, expiry
        case planID = "plan_id"
    }
}

/// One row of `rpc('my_household_roster')`: five safe columns only.
struct RosterRow: Decodable, Equatable {
    let id: String
    let firstName: String?
    let lastName: String?
    let status: String?
    let expiry: String?

    enum CodingKeys: String, CodingKey {
        case id, status, expiry
        case firstName = "first_name"
        case lastName = "last_name"
    }
}

/// `membership_plans` (readable by anyone).
struct PlanRow: Decodable, Equatable {
    let id: String
    let name: String
    let price: FlexibleNumber?
    let cycle: String?
    let seatLimit: Int?
    let adultLimit: Int?

    static let columns = "id,name,price,cycle,seat_limit,adult_limit"

    enum CodingKeys: String, CodingKey {
        case id, name, price, cycle
        case seatLimit = "seat_limit"
        case adultLimit = "adult_limit"
    }
}

/// `announcements` (RLS ann_public_read: rows with status 'sent').
/// `audience` is 'all', 'active', 'expiring' or 'staff'; NoticeBoard picks.
struct AnnouncementRow: Decodable, Equatable {
    let id: String
    let date: String?
    let title: String?
    let type: String?
    let audience: String?
    let body: String?

    static let columns = "id,date,title,type,audience,body"
}

/// What `rpc('request_account_deletion')` answers: the request, the day it
/// was made (Toledo time), and whether it was already open before this call.
struct DeletionReceipt: Decodable, Equatable {
    let id: String
    let requestedOn: String?
    let already: Bool

    enum CodingKeys: String, CodingKey {
        case id, already
        case requestedOn = "requested_on"
    }
}

enum Rows {
    /// The app decodes response bodies itself with a plain decoder, so the
    /// CodingKeys above are the single source of truth for column names
    /// whatever key strategy the Supabase client defaults to.
    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try JSONDecoder().decode(type, from: data)
    }
}
