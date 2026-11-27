import Foundation
import Supabase

enum MembershipLoad: Equatable {
    /// Signed in, but no `members` row has this account's auth_id.
    case notLinked
    case linked(MembershipSnapshot)
}

/// The server calls the app makes. SupabaseService is the real one; demo
/// mode (Debug builds only, see DemoMode.swift) answers with DemoService.
protocol MemberService: AnyObject {
    func hasSession() async throws -> Bool
    func signIn(email: String, password: String) async throws
    func signOut() async
    func loadMembership() async throws -> MembershipLoad
    func loadAnnouncements() async throws -> [AnnouncementRow]
    func issueMyCard() async throws
    func requestAccountDeletion() async throws -> DeletionReceipt
}

/// Every server call the app makes. Anon key plus the member's own session
/// only: Row Level Security decides what comes back, and nothing here can see
/// anyone else's record. Same reads as the web member app's loadMe().
final class SupabaseService: MemberService {
    private let client: SupabaseClient

    init(config: AppConfig) {
        client = SupabaseClient(supabaseURL: config.supabaseURL, supabaseKey: config.anonKey)
    }

    /// Whether this phone holds a usable session. Throws only when a stored
    /// session exists but could not be refreshed for want of a connection, so
    /// the caller can fall back to the saved card instead of the sign-in form.
    func hasSession() async throws -> Bool {
        do {
            _ = try await client.auth.session
            return true
        } catch {
            if NetworkErrors.isOffline(error) { throw error }
            return false
        }
    }

    func signIn(email: String, password: String) async throws {
        _ = try await client.auth.signIn(email: email, password: password)
    }

    func signOut() async {
        try? await client.auth.signOut()
    }

    func loadMembership() async throws -> MembershipLoad {
        let session = try await client.auth.session
        let authID = session.user.id.uuidString.lowercased()

        // members_read: a member sees only the row whose auth_id is theirs.
        let memberResponse = try await client
            .from("members")
            .select(MemberRow.columns)
            .eq("auth_id", value: authID)
            .limit(1)
            .execute()
        guard let member = try Rows.decode([MemberRow].self, from: memberResponse.data).first else {
            return .notLinked
        }

        // Like the web app, a household, roster or plan that cannot be read
        // leaves its part blank rather than failing the whole card.
        var household: HouseholdRow?
        var roster: [RosterRow] = []
        if let householdID = nonEmpty(member.householdID) {
            household = try? await firstRow(HouseholdRow.self, from: "households",
                                            columns: HouseholdRow.columns, id: householdID)
            if let response = try? await client.rpc("my_household_roster").execute() {
                roster = (try? Rows.decode([RosterRow].self, from: response.data)) ?? []
            }
        }

        var plan: PlanRow?
        if let planID = MembershipSnapshot.planID(member: member, household: household) {
            plan = try? await firstRow(PlanRow.self, from: "membership_plans",
                                       columns: PlanRow.columns, id: planID)
        }

        return .linked(MembershipSnapshot.make(member: member, household: household,
                                               roster: roster, plan: plan))
    }

    /// The centre's sent announcements, newest first. NoticeBoard decides
    /// which of them are for this member.
    func loadAnnouncements() async throws -> [AnnouncementRow] {
        let response = try await client
            .from("announcements")
            .select(AnnouncementRow.columns)
            .eq("status", value: "sent")
            .order("date", ascending: false)
            .limit(NoticeBoard.limit)
            .execute()
        return try Rows.decode([AnnouncementRow].self, from: response.data)
    }

    /// issue_my_card(): a digital card number for the caller's own record,
    /// only if they have none. Calling it twice is harmless.
    func issueMyCard() async throws {
        _ = try await client.rpc("issue_my_card").execute()
    }

    /// request_account_deletion(): files the caller's own request (one open
    /// request per login; a second call returns the first). Deletes nothing
    /// itself: the centre finishes it. Throws ServiceError.notOnServer when
    /// the server does not have the function yet.
    func requestAccountDeletion() async throws -> DeletionReceipt {
        do {
            let response = try await client.rpc("request_account_deletion").execute()
            return try Rows.decode(DeletionReceipt.self, from: response.data)
        } catch let error as PostgrestError {
            if ServerErrors.isMissingFunction(code: error.code, httpStatus: nil) {
                throw ServiceError.notOnServer
            }
            throw error
        } catch let error as HTTPError {
            if ServerErrors.isMissingFunction(code: nil, httpStatus: error.response.statusCode) {
                throw ServiceError.notOnServer
            }
            throw error
        }
    }

    private func firstRow<T: Decodable>(_ type: T.Type, from table: String,
                                         columns: String, id: String) async throws -> T? {
        let response = try await client
            .from(table)
            .select(columns)
            .eq("id", value: id)
            .limit(1)
            .execute()
        return try Rows.decode([T].self, from: response.data).first
    }
}
