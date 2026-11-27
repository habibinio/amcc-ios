import Foundation

// The rows the app reads, shaped exactly like PostgREST returns them for the
// web member app's queries. Column names come from amcc/supabase/migrations
// (001 members + membership_plans, 019 households + my_household_roster).
//
// Every query selects named columns rather than "*", so the phone never
// receives fields it does not show (medical notes, address, emergency contact).

/// A Postgres `numeric`. PostgREST sends it as a JSON number, but a string is
/// accepted too so a change in how it is serialised cannot break sign-in.
struct FlexibleNumber: Decodable, Equatable {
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
