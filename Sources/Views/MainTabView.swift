import SwiftUI

enum AppTab: Hashable { case home, schedule, card, notices }

/// The four tabs of the web app, in the same order.
struct MainTabView: View {
    @Environment(AppModel.self) private var model
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(NoticeReadStore.self) private var reads
    @State private var tab: AppTab = .home

    var body: some View {
        VStack(spacing: 0) {
            if !connectivity.isOnline {
                OfflineBar()
            }
            // A light tab bar with the logo navy for the selected tab. (The web
            // app's bar is navy with gold; on iOS that needs a gold tint, which
            // would also colour back buttons and dialogs gold on cream.)
            TabView(selection: $tab) {
                HomeView()
                    .tabItem { Label("Home", systemImage: "house") }
                    .tag(AppTab.home)
                ScheduleView()
                    .tabItem { Label("Schedule", systemImage: "calendar") }
                    .tag(AppTab.schedule)
                CardView()
                    .tabItem { Label("Card", systemImage: "creditcard") }
                    .tag(AppTab.card)
                NoticesView()
                    .tabItem { Label("Notices", systemImage: "bell") }
                    .tag(AppTab.notices)
                    .badge(reads.unreadCount(model.notices, today: CentreClock(date: AppClock.now()).today))
            }
            .tint(Theme.deep)
        }
        .background(Theme.card.ignoresSafeArea())
        .onAppear {
            // No signal at launch: open straight on the saved card, as the web app does.
            if model.showingSavedCard { tab = .card }
        }
        .onChange(of: connectivity.isOnline) { _, online in
            if online { Task { await model.reconnect() } }
        }
    }
}
