#if DEBUG
import Foundation

/// Demo mode's stand-in for SupabaseService: the same calls, answered from
/// sample rows held in the app. No network, no Supabase, no real account.
/// Debug builds only: none of this, nor its sample names, is in a Release build.
final class DemoService: MemberService {
    private let screen: DemoLaunch.Screen
    private var signedIn: Bool
    private var cardIssued: Bool
    private var failuresLeft: Int

    /// `savedCard` is demo mode's own copy (not the real member's file). The
    /// offline screen starts from a card "saved at the last visit"; every
    /// other screen starts with none.
    init(_ demo: DemoLaunch, savedCard: CardCache) {
        screen = demo.screen
        signedIn = demo.screen != .signIn
        cardIssued = demo.screen != .noCard
        // The could-not-load screen: the first load fails, "Try again" works.
        failuresLeft = demo.screen == .loadFailed ? 1 : 0
        if demo.screen == .offline, let card = try? DemoService.sampleMembership(cardIssued: true) {
            savedCard.save(card)
        } else {
            savedCard.clear()
        }
    }

    func hasSession() async throws -> Bool {
        // The offline screen: a session is stored but cannot be checked.
        if screen == .offline { throw URLError(.notConnectedToInternet) }
        return signedIn
    }

    /// Any email and password: there is no account behind the demo.
    func signIn(email: String, password: String) async throws {
        signedIn = true
    }

    func signOut() async {
        signedIn = false
    }

    func loadMembership() async throws -> MembershipLoad {
        guard signedIn else { throw URLError(.userAuthenticationRequired) }
        if failuresLeft > 0 {
            failuresLeft -= 1
            throw URLError(.badServerResponse)
        }
        if screen == .notLinked { return .notLinked }
        let snapshot = try DemoService.sampleMembership(cardIssued: cardIssued)
        return .linked(snapshot)
    }

    func loadAnnouncements() async throws -> [AnnouncementRow] {
        try DemoService.sampleAnnouncements(today: DemoLaunch.pinnedToday)
    }

    func issueMyCard() async throws {
        cardIssued = true
    }

    /// Nothing is sent anywhere: the demo only shows the confirmation.
    func requestAccountDeletion() async throws -> DeletionReceipt {
        try await Task.sleep(nanoseconds: 600_000_000)
        return DeletionReceipt(id: "dr_demo", requestedOn: DemoLaunch.pinnedToday.iso, already: false)
    }

    // MARK: - The sample household

    /// A household of three on the Family plan, paid up. The rows are shaped
    /// exactly like PostgREST's answers and go through the same decoding and
    /// MembershipSnapshot.make() as a live sign-in. The names say "Sample"
    /// and the card number is 1234 5678, so nothing here passes for a member.
    static func sampleMembership(cardIssued: Bool) throws -> MembershipSnapshot {
        let fob = cardIssued ? #""1234 5678""# : "null"
        let member = """
            [{"id":"demo-member","fob_id":\(fob),"first_name":"Sample","last_name":"Member",
              "dob":"1988-03-14","status":"active","expiry":"2026-12-14","balance":0,
              "plan_id":"pl_fam4_m","household_id":"demo-household"}]
            """
        let household = """
            [{"id":"demo-household","name":"Sample household","plan_id":"pl_fam4_m",
              "status":"active","expiry":"2026-12-14"}]
            """
        let roster = """
            [{"id":"demo-member","first_name":"Sample","last_name":"Member","status":"active","expiry":"2026-12-14"},
             {"id":"demo-partner","first_name":"Sample","last_name":"Partner","status":"active","expiry":"2026-12-14"},
             {"id":"demo-child","first_name":"Sample","last_name":"Child","status":"active","expiry":"2026-12-14"}]
            """
        let plan = """
            [{"id":"pl_fam4_m","name":"Family — 2 adults + 1–2 children","price":75,
              "cycle":"monthly","seat_limit":4,"adult_limit":2}]
            """
        let memberRows = try Rows.decode([MemberRow].self, from: Data(member.utf8))
        let householdRows = try Rows.decode([HouseholdRow].self, from: Data(household.utf8))
        let rosterRows = try Rows.decode([RosterRow].self, from: Data(roster.utf8))
        let planRows = try Rows.decode([PlanRow].self, from: Data(plan.utf8))
        guard let memberRow = memberRows.first else { throw URLError(.cannotParseResponse) }
        return MembershipSnapshot.make(member: memberRow,
                                       household: householdRows.first,
                                       roster: rosterRows,
                                       plan: planRows.first)
    }

    /// Sample notices, shaped like `announcements` rows and dated back from
    /// the demo's day so the newest still look new. Sample copy only: a real
    /// build reads the centre's own announcements.
    static func sampleAnnouncements(today: CalendarDay) throws -> [AnnouncementRow] {
        func day(_ back: Int) -> String { today.adding(days: -back).iso }
        let rows = """
            [{"id":"demo-aquafit","date":"\(day(1))","title":"Aqua Fit is filling up","type":"info","audience":"all",
              "body":"Two of five places are reserved for Wednesday, 12:30pm."},
             {"id":"demo-renewal","date":"\(day(4))","title":"Renewing this month?","type":"info","audience":"expiring",
              "body":"Your membership renews soon. Stop by the front desk if anything has changed."},
             {"id":"demo-boys-lessons","date":"\(day(9))","title":"Boys' swimming lessons — two slots","type":"event","audience":"all",
              "body":"Tuesdays and Thursdays, 5:15pm and 6:15pm in the pool."},
             {"id":"demo-evolve","date":"\(day(20))","title":"EVOLVE meets Sunday evenings","type":"event","audience":"all",
              "body":"7:00pm in the Lecture Hall. Everyone is welcome."},
             {"id":"demo-staff-only","date":"\(day(2))","title":"Staff rota for December","type":"info","audience":"staff",
              "body":"Never shown to a member."}]
            """
        return try Rows.decode([AnnouncementRow].self, from: Data(rows.utf8))
    }
}
#endif
