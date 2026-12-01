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
        signedIn = demo.screen != .signIn && demo.screen != .guest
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

    func changePassword(_ newPassword: String) async throws {
        try await Task.sleep(nanoseconds: 400_000_000)
    }

    /// No email is sent: the demo talks to no server.
    func sendPasswordReset(email: String) async throws {
        try await Task.sleep(nanoseconds: 400_000_000)
    }

    /// Members' own logins are off in the demo, as on the server today.
    func createLogin(email: String, password: String) async throws -> Bool {
        throw ServiceError.notOnServer
    }

    func claimMembership(cardNumber: String, dob: CalendarDay) async throws {
        throw ServiceError.notOnServer
    }

    func loadFeatures() async -> AppFeatures { AppFeatures() }

    func loadVisits() async throws -> [CheckinRow] {
        let today = DemoLaunch.pinnedToday
        let visits: [(Int, String, String)] = [(1, "17:42", "scan"), (3, "10:15", "scan"), (6, "18:05", "scan"),
                                               (8, "12:30", "kiosk"), (10, "17:20", "scan"), (13, "10:40", "name")]
        return visits.enumerated().map { i, v in
            CheckinRow(id: "demo-visit-\(i)", date: today.adding(days: -v.0).iso, time: v.1,
                       result: "granted", method: v.2)
        }
    }

    private var profileCopy = ProfileRow(email: "sample.member@example.com", phone: "(555) 010-0123",
                                         address: "1 Sample Street, Toledo, OH",
                                         emergencyName: "Sample Partner", emergencyPhone: "(555) 010-0456")
    private var prefsCopy = ContactPrefs()

    func loadProfile() async throws -> ProfileRow { profileCopy }

    func saveProfile(_ profile: ProfileRow, memberID: String) async throws {
        try await Task.sleep(nanoseconds: 300_000_000)
        profileCopy = profile
    }

    func loadContactPrefs(memberID: String) async throws -> ContactPrefs? { prefsCopy }

    func saveContactPrefs(_ prefs: ContactPrefs, memberID: String) async throws {
        try await Task.sleep(nanoseconds: 300_000_000)
        prefsCopy = prefs
    }

    func loadCalendar(from: CalendarDay, to: CalendarDay, signedIn: Bool) async throws -> CalendarData {
        DemoService.sampleCalendar(today: DemoLaunch.pinnedToday)
    }

    func loadJoinOptions() async throws -> JoinOptions {
        DemoService.sampleJoinOptions()
    }

    /// Nothing is sent: the demo answers with a sample code.
    func submitSignup(_ payload: SignupPayload) async throws -> SignupReceipt {
        try await Task.sleep(nanoseconds: 600_000_000)
        return SignupReceipt(code: "DEMO00", expires: DemoLaunch.pinnedToday.adding(days: 30).iso)
    }

    // MARK: - The sample calendar

    /// A week like the centre's, on sample rows shaped like the portal's:
    /// weekly swims and classes, and a few one-off events around the demo day.
    static func sampleCalendar(today: CalendarDay) -> CalendarData {
        let classes = [
            ClassRow(id: "demo-wswim", name: "Women's Open Swim", instructor: nil, room: "Pool",
                     gender: "Sisters only", age: nil, priceMember: FlexibleNumber(0)),
            ClassRow(id: "demo-mswim", name: "Men's Open Swim", instructor: nil, room: "Pool",
                     gender: "Brothers only", age: nil, priceMember: FlexibleNumber(0)),
            ClassRow(id: "demo-boys", name: "Boys' Swimming Lessons", instructor: "Sample Coach", room: "Pool",
                     gender: "Brothers only", age: "6–12", priceMember: FlexibleNumber(0)),
            ClassRow(id: "demo-aqua", name: "Water Aerobics", instructor: "Sample Coach", room: "Pool",
                     gender: "Sisters only", age: nil, priceMember: FlexibleNumber(5)),
            ClassRow(id: "demo-pilates", name: "Pilates", instructor: "Sample Instructor", room: "Fitness Studio",
                     gender: "Sisters only", age: nil, priceMember: FlexibleNumber(5)),
            ClassRow(id: "demo-yoga", name: "Yoga", instructor: "Sample Instructor", room: "Fitness Studio",
                     gender: "Co-ed", age: nil, priceMember: FlexibleNumber(0)),
            ClassRow(id: "demo-zumba", name: "Zumba", instructor: "Sample Instructor", room: "Fitness Studio",
                     gender: "Sisters only", age: nil, priceMember: FlexibleNumber(5)),
        ]
        var sessions: [ClassSessionRow] = []
        func weekly(_ cls: String, _ days: [Int], _ start: String, _ end: String, note: String? = nil) {
            for d in days {
                sessions.append(ClassSessionRow(id: "demo-\(cls)-\(d)-\(start)", classID: "demo-\(cls)", kind: "weekly",
                                                weekday: d, weeks: "all", date: nil, startTime: start, endTime: end,
                                                room: nil, note: note, startsOn: nil, endsOn: nil))
            }
        }
        weekly("wswim", [1, 2, 3, 4, 5], "10:00", "14:00")
        weekly("wswim", [2, 4], "17:00", "21:00")
        weekly("mswim", [1, 3, 5], "17:00", "21:00")
        weekly("wswim", [0, 6], "12:00", "14:00")
        weekly("mswim", [0, 6], "15:00", "17:00")
        weekly("boys", [2, 4], "17:15", "18:00", note: "Bring goggles and a towel.")
        weekly("boys", [2, 4], "18:15", "19:00", note: "Bring goggles and a towel.")
        weekly("aqua", [3], "12:30", "13:30")
        weekly("pilates", [1, 3], "11:00", "12:00")
        weekly("yoga", [6], "13:00", "14:00")
        weekly("zumba", [4], "11:30", "12:30")

        let events = [
            EventRow(id: "demo-movie", date: today.iso, title: "Family Movie Night", type: "event",
                     time: "18:30", endTime: "21:00", descr: "A film for all ages in the Lecture Hall. Sample event."),
            EventRow(id: "demo-dinner", date: today.adding(days: 3).iso, title: "Community Dinner", type: "event",
                     time: "19:00", endTime: "21:00", descr: "Bring a dish to share. Sample event."),
            EventRow(id: "demo-youth", date: today.adding(days: 5).iso, title: "Youth Night", type: "event",
                     time: "19:00", endTime: "21:00", descr: "Games and talks for teens. Sample event."),
        ]
        return CalendarData(classes: classes, sessions: sessions, events: events, loadedAt: DemoLaunch.pinnedNow)
    }

    // MARK: - The sample join form

    static func sampleJoinOptions() -> JoinOptions {
        let plans = [
            JoinPlan(id: "demo_single_m", name: "Single Month to Month", price: 30, cycle: "monthly",
                     seatLimit: 1, adultLimit: 1, processingFee: 5, enhancementFee: 30, descr: "Full center access"),
            JoinPlan(id: "demo_college_m", name: "College Student (18-24) Month to Month", price: 25, cycle: "monthly",
                     seatLimit: 1, adultLimit: 1, processingFee: 5, enhancementFee: 30, descr: "Valid student ID required"),
            JoinPlan(id: "demo_fam2_m", name: "Family — 2 adults, no children", price: 50, cycle: "monthly",
                     seatLimit: 2, adultLimit: 2, processingFee: 10, enhancementFee: 60, descr: "Family access"),
            JoinPlan(id: "demo_fam4_m", name: "Family — 2 adults + 1-2 children", price: 75, cycle: "monthly",
                     seatLimit: 4, adultLimit: 2, processingFee: 20, enhancementFee: 75, descr: "Family access"),
            JoinPlan(id: "demo_single_a", name: "Single Annual", price: 330, cycle: "annual",
                     seatLimit: 1, adultLimit: 1, processingFee: 5, enhancementFee: 30, descr: "1 month free with prepaid annual"),
            JoinPlan(id: "demo_fam4_a", name: "Family Annual — 2 adults + 1-2 children", price: 825, cycle: "annual",
                     seatLimit: 4, adultLimit: 2, processingFee: 20, enhancementFee: 75, descr: "1 month free with prepaid annual"),
        ]
        func doc(_ type: String, _ title: String) -> LegalDoc {
            LegalDoc(docType: type, version: 1, title: title,
                     bodyHTML: "<p><b>Sample text.</b> In the app this is the centre's own \(title), word for word, as published on the member portal.</p>",
                     sha256: String(repeating: "0", count: 64))
        }
        return JoinOptions(config: SignupConfig(open: true, minAge: 18), plans: plans,
                           docs: ["waiver": doc("waiver", "Membership Authorization Release Form"),
                                  "waiver_pool": doc("waiver_pool", "Swimming Pool Waiver"),
                                  "photo": doc("photo", "Media Release Consent Form")])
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
