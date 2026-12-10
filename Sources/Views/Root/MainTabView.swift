import SwiftUI
import UIKit

enum AppTab: Hashable { case home, schedule, news, account }

/// Four tabs: Home, Schedule, News, Account, switched by the floating glass
/// bar (GlassTabBar) in place of Apple's stock tab bar. The membership card is
/// one tap from every tab (Home's card panel, and the card button at the top
/// right of the others), and opens full screen.
struct MainTabView: View {
    @Environment(AppModel.self) private var model
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(NoticeReadStore.self) private var reads
    @State private var tab: AppTab = .home
    @State private var cardOpen = false
    /// The bar steps aside while the keyboard is up, as Apple's tab bar does.
    @State private var keyboardUp = false

    var body: some View {
        TabView(selection: $tab) {
            HomeView(openTab: { tab = $0 })
                .roomForTabBar()
                .tag(AppTab.home)
            ScheduleView()
                .roomForTabBar()
                .tag(AppTab.schedule)
            NewsView()
                .roomForTabBar()
                .tag(AppTab.news)
            AccountView()
                .roomForTabBar()
                .tag(AppTab.account)
        }
        .tint(Theme.action)
        .overlay { tabBar }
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
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardUp = false
        }
    }

    /// The glass bar, floating just above the home indicator (or a little off
    /// the bottom edge on iPhones with a Home button).
    private var tabBar: some View {
        GeometryReader { geo in
            GlassTabBar(selection: $tab, items: [
                .init(tab: .home, title: "Home", symbol: "house"),
                .init(tab: .schedule, title: "Schedule", symbol: "calendar"),
                .init(tab: .news, title: "News", symbol: "megaphone", badge: unread),
                .init(tab: .account, title: "Account", symbol: "person.crop.circle"),
            ])
            .frame(maxWidth: 440)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, max(geo.safeAreaInsets.bottom - 6, 12))
            .opacity(keyboardUp ? 0 : 1)
            .offset(y: keyboardUp ? 24 : 0)
            .allowsHitTesting(!keyboardUp)
            .accessibilityHidden(keyboardUp)
            .animation(.easeOut(duration: 0.2), value: keyboardUp)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    /// New notices (first 14 days, not opened yet), on the News tab.
    private var unread: Int {
        reads.unreadCount(model.notices, today: CentreClock(date: AppClock.now()).today)
    }
}

private extension View {
    /// Hides Apple's tab bar and leaves room at the foot of the tab for the
    /// glass bar, so a list's last row scrolls clear of it.
    func roomForTabBar() -> some View {
        toolbar(.hidden, for: .tabBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear
                    .frame(height: GlassTabBar.clearance)
                    .allowsHitTesting(false)
            }
    }
}
