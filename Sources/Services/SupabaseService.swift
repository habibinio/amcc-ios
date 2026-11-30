import Foundation
import Supabase

enum MembershipLoad: Equatable {
    /// Signed in, but no `members` row has this account's auth_id.
    case notLinked
    case linked(MembershipSnapshot)
}

/// What the join form needs before it can be shown.
struct JoinOptions: Equatable {
    var config: SignupConfig
    var plans: [JoinPlan]
    /// By doc_type: "waiver", "waiver_pool", "photo".
    var docs: [String: LegalDoc]
}

/// The server calls the app makes. SupabaseService is the real one; demo
/// mode (Debug builds only, see DemoMode.swift) answers with DemoService.
protocol MemberService: AnyObject {
    // The login
    func hasSession() async throws -> Bool
    func signIn(email: String, password: String) async throws
    func signOut() async
    func changePassword(_ newPassword: String) async throws
    /// "Forgot password?": the server emails a reset link (see PasswordReset).
    func sendPasswordReset(email: String) async throws
    /// A new app login. True when it is signed in straight away; false when
    /// the email has to be confirmed first.
    func createLogin(email: String, password: String) async throws -> Bool

    // The member's own record (RLS: their own rows only)
    func loadMembership() async throws -> MembershipLoad
    func issueMyCard() async throws
    func loadVisits() async throws -> [CheckinRow]
    func loadProfile() async throws -> ProfileRow
    func saveProfile(_ profile: ProfileRow, memberID: String) async throws
    func loadContactPrefs(memberID: String) async throws -> ContactPrefs?
    func saveContactPrefs(_ prefs: ContactPrefs, memberID: String) async throws
    func requestAccountDeletion() async throws -> DeletionReceipt
    func claimMembership(cardNumber: String, dob: CalendarDay) async throws

    // The centre (anyone, signed in or not)
    func loadAnnouncements() async throws -> [AnnouncementRow]
    func loadCalendar(from: CalendarDay, to: CalendarDay, signedIn: Bool) async throws -> CalendarData
    func loadFeatures() async -> AppFeatures

    // Joining (anyone)
    func loadJoinOptions() async throws -> JoinOptions
    func submitSignup(_ payload: SignupPayload) async throws -> SignupReceipt
}

/// Every server call the app makes. Anon key plus the member's own session
/// only: Row Level Security decides what comes back, and nothing here can see
/// anyone else's record.
final class SupabaseService: MemberService {
    private let client: SupabaseClient
    private let config: AppConfig

    init(config: AppConfig) {
        self.config = config
        client = SupabaseClient(supabaseURL: config.supabaseURL, supabaseKey: config.anonKey)
    }

    // MARK: - The login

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

    func changePassword(_ newPassword: String) async throws {
        _ = try await client.auth.update(user: UserAttributes(password: newPassword))
    }

    /// Straight to the auth server rather than through supabase-swift, whose
    /// reset uses PKCE: that link would only work back inside this app, and
    /// the reset happens on the portal.
    func sendPasswordReset(email: String) async throws {
        let request = try PasswordReset.request(server: config.supabaseURL,
                                                anonKey: config.anonKey, email: email)
        let (data, response) = try await URLSession.shared.data(for: request)
        try PasswordReset.check(status: (response as? HTTPURLResponse)?.statusCode ?? 0, body: data)
    }

    func createLogin(email: String, password: String) async throws -> Bool {
        let response = try await client.auth.signUp(email: email, password: password)
        return response.session != nil
    }

    // MARK: - The member's own record

    private func authID() async throws -> String {
        try await client.auth.session.user.id.uuidString.lowercased()
    }

    func loadMembership() async throws -> MembershipLoad {
        let authID = try await authID()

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

    /// issue_my_card(): a digital card number for the caller's own record,
    /// only if they have none. Calling it twice is harmless.
    func issueMyCard() async throws {
        _ = try await client.rpc("issue_my_card").execute()
    }

    /// The member's own check-ins (checkins_self_read), newest first.
    func loadVisits() async throws -> [CheckinRow] {
        let response = try await client
            .from("checkins")
            .select(CheckinRow.columns)
            .order("date", ascending: false)
            .order("time", ascending: false)
            .limit(60)
            .execute()
        return try Rows.decode([CheckinRow].self, from: response.data)
    }

    func loadProfile() async throws -> ProfileRow {
        let response = try await client
            .from("members")
            .select(ProfileRow.columns)
            .eq("auth_id", value: try await authID())
            .limit(1)
            .execute()
        guard let row = try Rows.decode([ProfileRow].self, from: response.data).first else {
            throw URLError(.cannotParseResponse)
        }
        return row
    }

    /// members_update lets a member change their own row; the guard trigger
    /// keeps plan, status, money and card number as they were.
    func saveProfile(_ profile: ProfileRow, memberID: String) async throws {
        let update = ProfileUpdate(profile)
        _ = try await client
            .from("members")
            .update(update, returning: .minimal)
            .eq("id", value: memberID)
            .execute()
    }

    func loadContactPrefs(memberID: String) async throws -> ContactPrefs? {
        let response = try await client
            .from("member_contact_prefs")
            .select(ContactPrefs.columns)
            .eq("member_id", value: memberID)
            .limit(1)
            .execute()
        return try Rows.decode([ContactPrefs].self, from: response.data).first
    }

    /// The portal's saveContactPrefs(): an upsert on member_id, recording the
    /// moment texts were first agreed to (that record is what has to be shown
    /// if consent is ever questioned).
    func saveContactPrefs(_ prefs: ContactPrefs, memberID: String) async throws {
        let firstConsent = prefs.smsOK && prefs.smsConsentAt == nil
        let write = ContactPrefsWrite(
            member_id: memberID,
            email_ok: prefs.emailOK,
            sms_ok: prefs.smsOK,
            marketing_ok: prefs.marketingOK,
            sms_consent_at: firstConsent ? ISO8601DateFormatter().string(from: Date()) : nil,
            sms_consent_source: firstConsent ? "iPhone app" : nil)
        _ = try await client
            .from("member_contact_prefs")
            .upsert(write, onConflict: "member_id", returning: .minimal)
            .execute()
    }

    /// request_account_deletion(): files the caller's own request (one open
    /// request per login; a second call returns the first). Deletes nothing
    /// itself: the centre finishes it. Throws ServiceError.notOnServer when
    /// the server does not have the function yet.
    func requestAccountDeletion() async throws -> DeletionReceipt {
        do {
            let response = try await client.rpc("request_account_deletion").execute()
            return try Rows.decode(DeletionReceipt.self, from: response.data)
        } catch {
            throw Self.mapMissing(error)
        }
    }

    /// claim_my_membership(): links this login to the member record whose card
    /// number, date of birth and email on file all match. Off unless the
    /// server's app_features() says self_login.
    func claimMembership(cardNumber: String, dob: CalendarDay) async throws {
        do {
            _ = try await client
                .rpc("claim_my_membership", params: ClaimParams(p_card: cardNumber, p_dob: dob.iso))
                .execute()
        } catch {
            throw Self.mapMissing(error)
        }
    }

    // MARK: - The centre

    /// The centre's sent announcements, newest first. NoticeBoard decides
    /// which of them are for this member (or guest).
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

    /// Classes, their meetings (weekly ones and dated ones in the window) and
    /// the window's events. A guest may not read session notes or event
    /// descriptions, so those columns are asked for only when signed in.
    func loadCalendar(from: CalendarDay, to: CalendarDay, signedIn: Bool) async throws -> CalendarData {
        let c = try await client
            .from("classes")
            .select(ClassRow.columns)
            .execute()
        let s = try await client
            .from("class_sessions")
            .select(signedIn ? ClassSessionRow.memberColumns : ClassSessionRow.publicColumns)
            .or("kind.eq.weekly,and(date.gte.\(from.iso),date.lte.\(to.iso))")
            .execute()
        let e = try await client
            .from("events")
            .select(signedIn ? EventRow.memberColumns : EventRow.publicColumns)
            .gte("date", value: from.iso)
            .lte("date", value: to.iso)
            .order("date")
            .execute()

        return CalendarData(classes: try Rows.decode([ClassRow].self, from: c.data),
                            sessions: try Rows.decode([ClassSessionRow].self, from: s.data),
                            events: try Rows.decode([EventRow].self, from: e.data),
                            loadedAt: Date())
    }

    /// Server switches for the app. Everything off if it cannot be read.
    func loadFeatures() async -> AppFeatures {
        guard let response = try? await client.rpc("app_features").execute(),
              let features = try? Rows.decode(AppFeatures.self, from: response.data) else {
            return AppFeatures()
        }
        return features
    }

    // MARK: - Joining

    /// The same three reads as the website's join page: is sign-up open, the
    /// plans, and the centre's forms at their published versions.
    func loadJoinOptions() async throws -> JoinOptions {
        let c = try await client.rpc("signup_config").execute()
        let p = try await client
            .from("membership_plans")
            .select(JoinPlan.columns)
            .order("price")
            .execute()
        let d = try await client
            .from("legal_documents_current")
            .select(LegalDoc.columns)
            .in("doc_type", values: ["waiver", "waiver_pool", "photo"])
            .execute()

        let config = try Rows.decode(SignupConfig.self, from: c.data)
        let plans = try Rows.decode([JoinPlan].self, from: p.data).filter { $0.cycle == "monthly" || $0.cycle == "annual" }
        let docs = try Rows.decode([LegalDoc].self, from: d.data)
        return JoinOptions(config: config, plans: plans,
                           docs: Dictionary(docs.map { ($0.docType, $0) }, uniquingKeysWith: { a, _ in a }))
    }

    /// submit_signup_request(p): the server checks everything again and
    /// answers with the code to bring to the desk.
    func submitSignup(_ payload: SignupPayload) async throws -> SignupReceipt {
        let response = try await client
            .rpc("submit_signup_request", params: SignupParams(p: payload))
            .execute()
        return try Rows.decode(SignupReceipt.self, from: response.data)
    }

    // MARK: - Helpers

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

    /// A function the server does not have yet becomes ServiceError.notOnServer.
    private static func mapMissing(_ error: Error) -> Error {
        if let pg = error as? PostgrestError,
           ServerErrors.isMissingFunction(code: pg.code, httpStatus: nil) {
            return ServiceError.notOnServer
        }
        if let http = error as? HTTPError,
           ServerErrors.isMissingFunction(code: nil, httpStatus: http.response.statusCode) {
            return ServiceError.notOnServer
        }
        return error
    }
}

// MARK: - Request bodies, in the server's field names

private struct SignupParams: Encodable {
    let p: SignupPayload
}

private struct ClaimParams: Encodable {
    let p_card: String
    let p_dob: String
}

/// Blank fields are sent as "" (the platform's "not set").
private struct ProfileUpdate: Encodable {
    let email: String
    let phone: String
    let address: String
    let emergency_name: String
    let emergency_phone: String

    init(_ p: ProfileRow) {
        func clean(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        email = clean(p.email)
        phone = clean(p.phone)
        address = clean(p.address)
        emergency_name = clean(p.emergencyName)
        emergency_phone = clean(p.emergencyPhone)
    }
}

private struct ContactPrefsWrite: Encodable {
    let member_id: String
    let email_ok: Bool
    let sms_ok: Bool
    let marketing_ok: Bool
    let sms_consent_at: String?
    let sms_consent_source: String?
}
