import SwiftUI

enum AppTab: Hashable { case home, schedule, news, account }

/// Four tabs: Home, Schedule, News, Account. The membership card is one tap
/// from every tab (Home's card panel, and the card button at the top right of
/// the others), and opens full screen.
struct MainTabView: View {
    @Environment(AppModel.self) private var model
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(NoticeReadStore.self) private var reads
    @State private var tab: AppTab = .home
    @State private var cardOpen = false

    var body: some View {
        TabView(selection: $tab) {
            HomeView(openTab: { tab = $0 })
                .tabItem { Label("Home", systemImage: "house") }
                .tag(AppTab.home)
            ScheduleView()
                .tabItem { Label("Schedule", systemImage: "calendar") }
                .tag(AppTab.schedule)
            NewsView()
                .tabItem { Label("News", systemImage: "megaphone") }
                .tag(AppTab.news)
                .badge(unread)
            AccountView()
                .tabItem { Label("Account", systemImage: "person.crop.circle") }
                .tag(AppTab.account)
        }
        .tint(Theme.action)
        .safeAreaInset(edge: .top, spacing: 0) {
            if !connectivity.isOnline { OfflineBar() }
        }
        .environment(\.showCard, { if model.isMember { cardOpen = true } })
        .fullScreenCover(isPresented: $cardOpen) {
            CardScreen()
                .environment(model)
        }
        .onAppear {
            // No signal at launch: open straight on the saved card, ready to scan.
            if model.showingSavedCard { cardOpen = true }
        }
        .onChange(of: connectivity.isOnline) { _, online in
            if online { Task { await model.reconnect() } }
        }
        .onChange(of: model.phase) { _, phase in
            if phase != .ready { cardOpen = false }
        }
    }

    /// New notices (first 14 days, not opened yet), on the News tab.
    private var unread: Int {
        reads.unreadCount(model.notices, today: CentreClock(date: AppClock.now()).today)
    }
}
