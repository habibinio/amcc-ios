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
        case ready
    }

    enum CardRequest: Equatable { case idle, working, failed }

    private(set) var phase: Phase = .starting
    private(set) var membership: MembershipSnapshot?
    /// True when the card on screen is the copy saved on the phone (no signal).
    private(set) var showingSavedCard = false
    private(set) var isSigningIn = false
    private(set) var cardRequest: CardRequest = .idle
    var signInError: String?

    @ObservationIgnored private var service: (any MemberService)?
    @ObservationIgnored private var lastLoaded: Date?
    private let demo: DemoLaunch?
    private let cache: CardCache

    /// `demo` is set only by a Debug build launched with -AMCCDemo YES.
    /// It keeps its own saved card so it never touches a real member's.
    init(demo: DemoLaunch? = nil) {
        self.demo = demo
        cache = demo == nil ? CardCache() : CardCache(fileName: "demo-card.json")
    }

    // MARK: - Launch

    func start() async {
        guard phase == .starting else { return }
        if let demo {
            service = DemoService(demo, savedCard: cache)
            await restoreSession()
            return
        }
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
            if NetworkErrors.isOffline(error), showSavedCard() { return }
            signInError = NetworkErrors.isOffline(error) ? ErrorText.offline : ErrorText.couldNotLoad
            phase = .signedOut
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
            signInError = NetworkErrors.isOffline(error) ? ErrorText.offline : ErrorText.couldNotLoad
        }
    }

    func signOut() async {
        cache.clear()
        await service?.signOut()
        membership = nil
        showingSavedCard = false
        cardRequest = .idle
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
            cache.clear()
            phase = .notLinked
        case .linked(let snapshot):
            membership = snapshot
            showingSavedCard = false
            cache.save(snapshot)
            phase = .ready
        }
        lastLoaded = Date()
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

    // MARK: - Offline

    private func showSavedCard() -> Bool {
        guard let saved = cache.load() else { return false }
        membership = saved
        showingSavedCard = true
        phase = .ready
        return true
    }
}
