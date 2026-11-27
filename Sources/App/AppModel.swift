import Foundation
import Observation

/// The app's state: who is signed in and what their membership looks like.
@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        /// Reading the stored session on launch.
        case starting
        /// The build has no usable server settings.
        case notConfigured(String)
        case signedOut
        /// Signed in, but the account is not linked to a membership.
        case notLinked
        /// Signed in, but the membership could not be loaded and there is no
        /// saved card to fall back on. "Try again" or "Sign out".
        case loadFailed(String)
        case ready
    }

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
    /// The centre's notices for this member, newest first.
    private(set) var notices: [Notice] = []
    /// True when the last attempt to load the notices failed.
    private(set) var noticesFailed = false
    /// True when the card on screen is the copy saved on the phone (no signal).
    private(set) var showingSavedCard = false
    private(set) var isSigningIn = false
    private(set) var isRetrying = false
    private(set) var cardRequest: CardRequest = .idle
    private(set) var deletion: DeletionState = .idle
    var signInError: String?

    @ObservationIgnored private var service: (any MemberService)?
    @ObservationIgnored private var lastLoaded: Date?
    /// When the membership last failed to load: coming back to the app retries
    /// on its own, but not straight after a failure (nor at launch, when the
    /// screen has only just said so).
    @ObservationIgnored private var lastFailed: Date?
    private let demo: DemoLaunch?
    private let cache: CardCache
    private let noticeCache: NoticeCache

    /// `demo` is set only by a Debug build launched with -AMCCDemo YES.
    /// It keeps its own saved card and notices so it never touches a real member's.
    init(demo: DemoLaunch? = nil) {
        self.demo = demo
        cache = demo == nil ? CardCache() : CardCache(fileName: "demo-card.json")
        noticeCache = demo == nil ? NoticeCache() : NoticeCache(fileName: "demo-notices.json")
    }

    /// For the unit tests: a model on a stand-in service, with files of its own.
    init(service: any MemberService, fileTag: String) {
        demo = nil
        cache = CardCache(fileName: "\(fileTag)-card.json")
        noticeCache = NoticeCache(fileName: "\(fileTag)-notices.json")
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
            service = DemoService(demo, savedCard: cache)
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
        do {
            guard try await service.hasSession() else {
                phase = .signedOut
                return
            }
            try await load()
        } catch {
            // A session is stored (hasSession throws only then, and load runs
            // only after it), so the member is not sent back to the sign-in form.
            loadDidFail(error)
        }
    }

    // MARK: - Signing in and out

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
        noticesFailed = false
        showingSavedCard = false
        cardRequest = .idle
        deletion = .idle
        signInError = nil
        lastLoaded = nil
        phase = .signedOut
    }

    // MARK: - Loading the membership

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
            await loadNotices(for: snapshot)
        }
        lastLoaded = Date()
    }

    /// The notices never stop the card from showing: a failure keeps the
    /// ones already on screen (or the saved ones) and says so on the tab.
    private func loadNotices(for snapshot: MembershipSnapshot) async {
        guard let service else { return }
        do {
            let rows = try await service.loadAnnouncements()
            let today = CentreClock(date: AppClock.now()).today
            notices = NoticeBoard.notices(from: rows, for: snapshot, today: today)
            noticesFailed = false
            noticeCache.save(notices)
        } catch {
            if notices.isEmpty { notices = noticeCache.load() ?? [] }
            noticesFailed = true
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
                phase = .signedOut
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
        guard phase == .ready || phase == .notLinked else { return }
        if showingSavedCard {
            await reconnect()
            return
        }
        try? await load()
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

    /// The signal is back while the saved card is showing: load the live one.
    /// If the session turns out to be gone, ask the member to sign in again.
    func reconnect() async {
        guard showingSavedCard, let service else { return }
        do {
            guard try await service.hasSession() else {
                await signOut()
                return
            }
            try await load()
        } catch {
            // Still offline: keep the saved card.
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
        showingSavedCard = true
        phase = .ready
        return true
    }
}
