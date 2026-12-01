import Foundation

/// Demo mode: the app's real screens on SAMPLE data, for screenshots and for
/// trying the app in a browser simulator (Appetize). It exists in Debug builds
/// only, and only starts from launch arguments, which a phone never passes to
/// an installed app:
///
///     -AMCCDemo YES                                signed in, on Home
///     -AMCCDemo YES -AMCCDemoScreen signIn         signed out: the Welcome screen (any email signs in)
///     -AMCCDemo YES -AMCCDemoScreen guest          browsing as a guest
///     -AMCCDemo YES -AMCCDemoScreen notLinked      signed in, not linked to a membership
///     -AMCCDemo YES -AMCCDemoScreen offline        no signal: the card saved on the phone
///     -AMCCDemo YES -AMCCDemoScreen noCard         a member with no card number yet
///     -AMCCDemo YES -AMCCDemoScreen loadFailed     the membership did not load ("Try again" works)
///
/// The join form in demo mode sends nothing: it answers with code DEMO00.
///
/// Add `-AMCCDemoTag NO` to leave the red "Sample data" tag off (App Store
/// screenshots only; the names still say "Sample").
///
/// DemoService answers instead of Supabase: no network, no real account.
/// It keeps its own saved card and notice state, so it never touches a real
/// member's. DemoService, the sample notices and the tag are compiled into
/// Debug builds only; in a Release build `current` is always nil.
struct DemoLaunch: Equatable {
    enum Screen: String, CaseIterable {
        case home, signIn, guest, notLinked, offline, noCard, loadFailed
    }

    let screen: Screen
    /// The red "Sample data" tag (on unless -AMCCDemoTag NO).
    let showsTag: Bool

    /// The demo these process arguments ask for, or nil for a normal launch.
    /// Only `-AMCCDemo YES` (or 1 / true) turns it on.
    init?(arguments: [String]) {
        guard let flag = Self.value(after: "-AMCCDemo", in: arguments),
              ["yes", "1", "true"].contains(flag.lowercased()) else { return nil }
        let wanted = (Self.value(after: "-AMCCDemoScreen", in: arguments) ?? "").lowercased()
        screen = Screen.allCases.first { $0.rawValue.lowercased() == wanted } ?? .home
        let tag = (Self.value(after: "-AMCCDemoTag", in: arguments) ?? "yes").lowercased()
        showsTag = !["no", "0", "false"].contains(tag)
    }

    /// This launch's demo, if any. Always nil in a Release build.
    static let current: DemoLaunch? = {
        #if DEBUG
        return DemoLaunch(arguments: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }()

    /// The demo's fixed moment, so screenshots do not depend on when they are
    /// taken: Tuesday 24 November 2026, 5:30pm in Toledo, with the evening
    /// swim on, a lesson about to start and the centre open.
    static let pinnedNow: Date = {
        let parts = DateComponents(year: 2026, month: 11, day: 24, hour: 17, minute: 30)
        return Centre.calendar.date(from: parts) ?? Date()
    }()

    static var pinnedToday: CalendarDay { CentreClock(date: pinnedNow).today }

    /// Notice read state for the demo, in its own store and emptied at every
    /// demo launch so the unread dots always show.
    static func freshDefaults() -> UserDefaults {
        let suite = "org.amcc.member.demo"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }
}

/// "Now" for the screens: the real clock, or the demo's fixed moment.
enum AppClock {
    static let pinned: Date? = DemoLaunch.current == nil ? nil : DemoLaunch.pinnedNow

    static func now(_ real: Date = Date()) -> Date { pinned ?? real }
}
