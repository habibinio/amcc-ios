import Foundation
import Observation

/// The app's state: who is signed in, their membership, and the centre's
/// calendar and notices (which guests see too).
@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        /// Reading the stored session on launch.
        case starting
        /// The build has no usable server settings.
        case notConfigured(String)
        /// Not signed in: Sign in, Become a member, or Browse as a guest.
        case welcome
        /// Browsing without an account: Schedule, News and the centre's details.
        case guest
        /// Signed in, but the account is not linked to a membership.
        case notLinked
        /// Signed in, but the membership could not be loaded and there is no
        /// saved card to fall back on. "Try again" or "Sign out".
        case loadFailed(String)
        /// Signed in with a membership.
        case ready
    }

    enum LoadState: Equatable { case idle, loading, loaded, failed }
    enum CardRequest: Equatable { case idle, working, failed }

    /// "Delete my account" (request_account_deletion()).
    enum DeletionState: Equatable {
        case idle
        case working
        /// Filed. `on` is the day it was first asked for; `already` when an
        /// earlier request was still open.
        case sent(on: CalendarDay?, already: Bool)
        case offline
        /// Could not be filed from the app. `emailOnly` when the server has no
        /// such function yet, so email is the way to ask.
        case failed(emailOnly: Bool)
    }

    private(set) var phase: Phase = .starting
    private(set) var membership: MembershipSnapshot?
    /// True when the card on screen is the copy saved on the phone (no signal).
    private(set) var showingSavedCard = false
    private(set) var isSigningIn = false
    private(set) var isRetrying = false
    private(set) var cardRequest: CardRequest = .idle
    private(set) var deletion: DeletionState = .idle
    var signInError: String?

    /// The centre's calendar (classes, their meetings, events).
    private(set) var calendar = CalendarData()
    private(set) var calendarState: LoadState = .idle
    /// The centre's notices for this member (or guest), newest first.
    private(set) var notices: [Notice] = []
    private(set) var noticesState: LoadState = .idle
    /// Server switches (members' own logins).
    private(set) var features = AppFeatures()

    var isMember: Bool { phase == .ready }
    var isGuest: Bool { phase == .guest }

    @ObservationIgnored private var service: (any MemberService)?
    @ObservationIgnored private var lastLoaded: Date?
    @ObservationIgnored private var lastFailed: Date?
    private let demo: DemoLaunch?
    private let cache: CardCache
    private let noticeCache: NoticeCache
    private let calendarCache: CalendarCache
    private let defaults: UserDefaults
    private static let guestKey = "amcc.browseAsGuest"

    /// `demo` is set only by a Debug build launched with -AMCCDemo YES.
    /// It keeps its own saved files so it never touches a real member's.
    init(demo: DemoLaunch? = nil) {
        self.demo = demo
        cache = demo == nil ? CardCache() : CardCache(fileName: "demo-card.json")
        noticeCache = demo == nil ? NoticeCache() : NoticeCache(fileName: "demo-notices.json")
        calendarCache = demo == nil ? CalendarCache() : CalendarCache(fileName: "demo-calendar.json")
        defaults = demo == nil ? .standard : DemoLaunch.freshDefaults()
    }

    /// For the unit tests: a model on a stand-in service, with files of its own.
    init(service: any MemberService, fileTag: String) {
        demo = nil
        cache = CardCache(fileName: "\(fileTag)-card.json")
        noticeCache = NoticeCache(fileName: "\(fileTag)-notices.json")
        calendarCache = CalendarCache(fileName: "\(fileTag)-calendar.json")
        defaults = UserDefaults(suiteName: "amcc-\(fileTag)") ?? .standard
        self.service = service
    }

    // MARK: - Launch

    func start() async {
        guard phase == .starting else { return }
        if service != nil {
            await restoreSession()
            return
        }
        #if DEBUG
        if let demo {
            noticeCache.clear()
            calendarCache.clear()
            service = DemoService(demo, savedCard: cache)
            if demo.screen == .guest { defaults.set(true, forKey: Self.guestKey) }
            await restoreSession()
            return
        }
        #endif
        switch AppConfig.fromBundle() {
        case .failure(let problem):
            phase = .notConfigured(problem.message)
        case .success(let config):
            service = SupabaseService(config: config)
            await restoreSession()
        }
    }

    private func restoreSession() async {
        guard let service else { return }
        features = await service.loadFeatures()
        do {
            guard try await service.hasSession() else {
                if defaults.bool(forKey: Self.guestKey) {
                    phase = .guest
                    await loadCentre()
                } else {
                    phase = .welcome
                }
                return
            }
            try await load()
        } catch {
            // A session is stored (hasSession throws only then, and load runs
            // only after it), so the member is not sent back to Welcome.
            loadDidFail(error)
        }
    }

    // MARK: - Welcome, guests, signing in and out

    /// "Browse as a guest": Schedule, News and the centre, no account.
    func browseAsGuest() async {
        defaults.set(true, forKey: Self.guestKey)
        signInError = nil
        phase = .guest
        await loadCentre()
    }

    /// Back to the Welcome screen from guest browsing.
    func showWelcome() {
        defaults.set(false, forKey: Self.guestKey)
        phase = .welcome
    }

    func signIn(email: String, password: String) async {
        guard let service, !isSigningIn else { return }
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.isEmpty, !password.isEmpty else {
            signInError = ErrorText.needBoth
            return
        }
        signInError = nil
        isSigningIn = true
        defer { isSigningIn = false }
        do {
            try await service.signIn(email: email, password: password)
        } catch {
            signInError = ErrorText.signIn(error)
            return
        }
        defaults.set(false, forKey: Self.guestKey)
        do {
            try await load()
        } catch {
            // Signed in, but the membership did not load: say so and offer
            // "Try again" rather than asking for the password a second time.
            loadDidFail(error)
        }
    }

    func signOut() async {
        cache.clear()
        noticeCache.clear()
        await service?.signOut()
        membership = nil
        notices = []
        noticesState = .idle
        showingSavedCard = false
        cardRequest = .idle
        deletion = .idle
        signInError = nil
        lastLoaded = nil
        lastFailed = nil
        defaults.set(false, forKey: Self.guestKey)
        phase = .welcome
    }

    // MARK: - Loading

    private func load() async throws {
        guard let service else { return }
        switch try await service.loadMembership() {
        case .notLinked:
            membership = nil
            notices = []
            cache.clear()
            noticeCache.clear()
            phase = .notLinked
        case .linked(let snapshot):
            membership = snapshot
            showingSavedCard = false
            cache.save(snapshot)
            phase = .ready
            await loadCentre()
        }
        lastLoaded = Date()
    }

    /// The calendar and the notices. Neither ever stops the card from
    /// showing: a failure keeps what is on screen (or the saved copy) and the
    /// screen says so.
    func loadCentre() async {
        guard let service else { return }
        let today = CentreClock(date: AppClock.now()).today
        let signedIn = phase == .ready || phase == .notLinked

        calendarState = .loading
        do {
            calendar = try await service.loadCalendar(from: today, to: today.adding(days: Schedule.daysAhead),
                                                      signedIn: signedIn)
            calendarCache.save(calendar)
            calendarState = .loaded
        } catch {
            if calendar.isEmpty, let saved = calendarCache.load() { calendar = saved }
            calendarState = .failed
        }

        noticesState = .loading
        do {
            let rows = try await service.loadAnnouncements()
            notices = NoticeBoard.notices(from: rows, for: membership, today: today)
            if phase == .ready { noticeCache.save(notices) }
            noticesState = .loaded
        } catch {
            if notices.isEmpty, phase == .ready { notices = noticeCache.load() ?? [] }
            noticesState = .failed
        }
    }

    private func loadDidFail(_ error: Error) {
        let offline = NetworkErrors.isOffline(error)
        if offline, showSavedCard() { return }
        lastFailed = Date()
        phase = .loadFailed(offline ? ErrorText.offline : ErrorText.couldNotLoad)
    }

    /// "Try again" on the could-not-load screen.
    func retry() async {
        guard case .loadFailed = phase, let service, !isRetrying else { return }
        isRetrying = true
        defer { isRetrying = false }
        do {
            guard try await service.hasSession() else {
                phase = .welcome
                return
            }
            try await load()
        } catch {
            loadDidFail(error)
        }
    }

    /// Pull to refresh, "Check again", and coming back to the app.
    /// A failure keeps whatever is already on screen.
    func refresh() async {
        switch phase {
        case .guest:
            await loadCentre()
        case .ready, .notLinked:
            if showingSavedCard {
                await reconnect()
                return
            }
            do { try await load() } catch { await loadCentre() }
        default:
            return
        }
    }

    /// Coming back to the foreground: reload if the last load is a few minutes old.
    func refreshIfStale() async {
        if case .loadFailed = phase {
            if let lastFailed, Date().timeIntervalSince(lastFailed) < 30 { return }
            await retry()
            return
        }
        if let lastLoaded, Date().timeIntervalSince(lastLoaded) < 300 { return }
        await refresh()
    }

    /// The signal is back: load the live card (if the saved one is showing)
    /// and anything that failed to load. A session that turns out to be gone
    /// asks the member to sign in again.
    func reconnect() async {
        guard let service else { return }
        if showingSavedCard {
            do {
                guard try await service.hasSession() else {
                    await signOut()
                    return
                }
                try await load()
            } catch {
                // Still offline: keep the saved card.
            }
        } else if calendarState == .failed || noticesState == .failed {
            await loadCentre()
        }
    }

    // MARK: - Card number

    /// "Get my card number": issue_my_card(), then reload to show it.
    func requestCardNumber() async {
        guard let service, cardRequest != .working else { return }
        cardRequest = .working
        do {
            try await service.issueMyCard()
            try await load()
            cardRequest = .idle
        } catch {
            cardRequest = .failed
        }
    }

    // MARK: - The member's own details (each screen keeps its own state)

    func visits() async throws -> [CheckinRow] {
        guard let service else { throw URLError(.cancelled) }
        return try await service.loadVisits()
    }

    func profile() async throws -> ProfileRow {
        guard let service else { throw URLError(.cancelled) }
        return try await service.loadProfile()
    }

    func saveProfile(_ profile: ProfileRow) async throws {
        guard let service, let id = membership?.memberID else { throw URLError(.cancelled) }
        try await service.saveProfile(profile, memberID: id)
    }

    func contactPrefs() async throws -> ContactPrefs {
        guard let service, let id = membership?.memberID else { throw URLError(.cancelled) }
        return try await service.loadContactPrefs(memberID: id) ?? ContactPrefs()
    }

    func saveContactPrefs(_ prefs: ContactPrefs) async throws {
        guard let service, let id = membership?.memberID else { throw URLError(.cancelled) }
        try await service.saveContactPrefs(prefs, memberID: id)
    }

    func changePassword(_ newPassword: String) async throws {
        guard let service else { throw URLError(.cancelled) }
        try await service.changePassword(newPassword)
    }

    /// "Forgot password?" on the sign-in screen: the server emails a link to
    /// the portal, where the new password is chosen.
    func sendPasswordReset(email: String) async throws {
        guard let service else { throw URLError(.cancelled) }
        try await service.sendPasswordReset(email: email.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    // MARK: - Joining, and members' own logins

    func joinOptions() async throws -> JoinOptions {
        guard let service else { throw URLError(.cancelled) }
        return try await service.loadJoinOptions()
    }

    func submitSignup(_ payload: SignupPayload) async throws -> SignupReceipt {
        guard let service else { throw URLError(.cancelled) }
        return try await service.submitSignup(payload)
    }

    /// A member's own login (only when the server switches it on). True when
    /// signed in straight away; false when the email must be confirmed first.
    func createLogin(email: String, password: String) async throws -> Bool {
        guard let service, features.selfLogin else { throw ServiceError.notOnServer }
        let signedIn = try await service.createLogin(email: email, password: password)
        if signedIn {
            defaults.set(false, forKey: Self.guestKey)
            try await load()
        }
        return signedIn
    }

    /// Links this login to the member's record (card number + date of birth +
    /// the email on file), then loads the card.
    func claimMembership(cardNumber: String, dob: CalendarDay) async throws {
        guard let service, features.selfLogin else { throw ServiceError.notOnServer }
        try await service.claimMembership(cardNumber: cardNumber, dob: dob)
        try await load()
    }

    // MARK: - Deleting the account

    /// "Delete my account": files the request with the centre. The phone signs
    /// out when the member presses Done on the confirmation (finishDeletion).
    func requestAccountDeletion() async {
        guard let service, deletion != .working else { return }
        deletion = .working
        do {
            let receipt = try await service.requestAccountDeletion()
            deletion = .sent(on: CalendarDay(iso: receipt.requestedOn), already: receipt.already)
        } catch {
            if NetworkErrors.isOffline(error) {
                deletion = .offline
            } else {
                deletion = .failed(emailOnly: (error as? ServiceError) == .notOnServer)
            }
        }
    }

    /// Opening the screen again starts from the explanation, unless the
    /// request has already gone (then it shows the confirmation).
    func resetDeletionIfNotSent() {
        switch deletion {
        case .sent, .working: return
        default: deletion = .idle
        }
    }

    /// Done on the confirmation: sign out and forget the saved card.
    func finishDeletion() async {
        await signOut()
    }

    // MARK: - Offline

    private func showSavedCard() -> Bool {
        guard let saved = cache.load() else { return false }
        membership = saved
        notices = noticeCache.load() ?? []
        if let savedCalendar = calendarCache.load() { calendar = savedCalendar }
        calendarState = .failed
        noticesState = .failed
        showingSavedCard = true
        phase = .ready
        return true
    }
}
