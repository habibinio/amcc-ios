import SwiftUI
import UIKit

/// Home: who is here and whether the centre is open, the card (one tap to the
/// scanner), what is on now and next, the latest news, and the membership in
/// one line. A guest gets "Become a member" in place of the card.
struct HomeView: View {
    let openTab: (AppTab) -> Void

    @Environment(AppModel.self) var model
    @Environment(\.showCard) var showCard
    @State var signInOpen = false
    @State var joinOpen = false

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                let now = AppClock.now(context.date)
                let clock = CentreClock(date: now)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header(clock: clock, now: now)
                        if let m = model.membership, model.isMember {
                            CheckInPanel(membership: m, saved: model.showingSavedCard, open: showCard)
                        } else {
                            JoinPanel(signIn: { signInOpen = true }, join: { joinOpen = true })
                        }
                        today(clock: clock)
                        news(today: clock.today)
                        if let m = model.membership, model.isMember {
                            membershipLine(m, today: clock.today)
                        }
                        hours(clock: clock)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
                .background(Color(.systemGroupedBackground))
                .refreshable { await model.refresh() }
                // No navigation bar on Home: keep scrolled content from running
                // under the clock and battery.
                .safeAreaInset(edge: .top, spacing: 0) {
                    Color.clear
                        .frame(height: 0)
                        .background(Color(.systemGroupedBackground), ignoresSafeAreaEdges: .top)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Notice.self) { notice in
                NoticeDetailView(notice: notice)
            }
            .navigationDestination(for: CalendarItem.self) { item in
                CalendarItemDetailView(item: item)
            }
            .navigationDestination(for: HomeLink.self) { link in
                switch link {
                case .membership: MembershipView()
                case .about: AboutView()
                }
            }
        }
        .sheet(isPresented: $signInOpen) {
            SignInView().environment(model)
        }
        .fullScreenCover(isPresented: $joinOpen) {
            JoinView().environment(model)
        }
    }

    // MARK: - Parts

    private func header(clock: CentreClock, now: Date) -> some View {
        let status = Hours.status(weekday: clock.weekday, hour: clock.hour)
        let firstName = model.membership?.name.split(separator: " ").first.map(String.init)
        let greeting = DateText.greeting(hour: clock.hour)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                MarkTile(size: 40, corner: 11)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Centre.name)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.inkSoft)
                    Text(model.isMember && firstName != nil ? "\(greeting), \(firstName!)" : greeting)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            // Side by side when they fit; the badge under the date at large text.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    Text(DateText.longDate(now))
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                    StatusPill(text: status.text, tone: status.isOpen ? .good : .neutral)
                        .fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(DateText.longDate(now))
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                    StatusPill(text: status.text, tone: status.isOpen ? .good : .neutral)
                }
            }
            if let who = status.who {
                Text(who + " now")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(who.hasPrefix("Sisters") ? Theme.sisters : Theme.brothers)
            }
        }
        .padding(.top, 12)
        .accessibilityElement(children: .combine)
    }

    private func today(clock: CentreClock) -> some View {
        let items = Schedule.nowAndNext(on: clock.today, at: clock.hour, in: model.calendar)
        return HomeSection("On now and next", action: (title: "Schedule", run: { openTab(.schedule) })) {
            if items.isEmpty {
                Text(emptyTodayText(clock: clock))
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(items) { item in
                        NavigationLink(value: item) {
                            CalendarItemRow(item: item, hourNow: clock.hour)
                        }
                        .buttonStyle(.plain)
                        if item.id != items.last?.id { Divider() }
                    }
                }
            }
        }
    }

    private func emptyTodayText(clock: CentreClock) -> String {
        if model.calendarState == .loading && model.calendar.isEmpty { return "Loading the schedule…" }
        if model.calendarState == .failed && model.calendar.isEmpty {
            return "The schedule could not be loaded. Pull down to try again."
        }
        if let next = Schedule.nextDayWithItems(after: clock.today, in: model.calendar, filter: ScheduleFilter()) {
            return "Nothing more on today. Next on the schedule: \(DateText.dayTitle(next, today: clock.today))."
        }
        return "Nothing more on today."
    }

    @ViewBuilder
    private func news(today: CalendarDay) -> some View {
        let current = NoticeBoard.current(model.notices, today: today)
        let first = current.first { $0.kind == .urgent } ?? current.first
        if let first {
            HomeSection("News", action: (title: "All news", run: { openTab(.news) })) {
                NavigationLink(value: first) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(NoticeText.kicker(first, today: today))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(first.kind == .urgent ? Theme.live : Theme.goldInk)
                        Text(first.title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        if !first.body.isEmpty {
                            Text(first.body)
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSoft)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func membershipLine(_ m: MembershipSnapshot, today: CalendarDay) -> some View {
        NavigationLink(value: HomeLink.membership) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.membershipLead)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    if let renewal = m.renewalText(today: today) {
                        Text(renewal.prefix(1).uppercased() + renewal.dropFirst())
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                Spacer(minLength: 8)
                StatusPill(text: m.standing, tone: m.isPaidUp ? .good : .warning)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func hours(clock: CentreClock) -> some View {
        NavigationLink(value: HomeLink.about) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Today's hours")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                ForEach(Hours.blocks(weekday: clock.weekday), id: \.self) { block in
                    HStack {
                        Text(block.text).monospacedDigit()
                        Spacer()
                        Text(block.whoText).foregroundStyle(Theme.inkSoft)
                    }
                    .font(.subheadline)
                }
                Text("Address, phone, all the hours and the centre's policies")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(16)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// The places Home links to.
enum HomeLink: Hashable { case membership, about }

/// The navy panel at the top of Home: the card, one tap from the scanner.
struct CheckInPanel: View {
    let membership: MembershipSnapshot
    let saved: Bool
    let open: () -> Void
    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    var body: some View {
        Button(action: open) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("YOUR CARD")
                        .font(.caption.weight(.heavy))
                        .tracking(1.6)
                        .foregroundStyle(Theme.goldLit)
                    Text(membership.name)
                        .font(Fonts.serif(20, relativeTo: .title3))
                        .foregroundStyle(Theme.onNavy)
                        .multilineTextAlignment(.leading)
                    Text(membership.cardCode == nil ? "No card number yet" : "Member \(membership.cardNumberText)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.onNavySoft)
                    Label(membership.cardCode == nil ? "Get my card number" : "Show it at the desk",
                          systemImage: membership.cardCode == nil ? "plus.circle" : "qrcode.viewfinder")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.deep)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Theme.splashButton, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
                // The small QR leaves room for the words at the largest text
                // sizes; the full card (one tap) always has it.
                if let code = membership.cardCode, !dynamicTypeSize.isAccessibilitySize {
                    QRCodeView(text: code)
                        .frame(width: 84, height: 84)
                        .padding(6)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityHidden(true)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.deep, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                if saved {
                    Label("Saved on this phone", systemImage: "wifi.slash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.onNavySoft)
                        .padding(.leading, 18)
                        .padding(.bottom, 8)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Your card, \(membership.name), member number \(membership.cardNumberText)")
        .accessibilityHint("Opens your card full screen for the desk scanner")
    }
}

/// A guest's panel at the top of Home.
struct JoinPanel: View {
    let signIn: () -> Void
    let join: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Not a member yet?")
                .font(Fonts.serif(20, relativeTo: .title3))
                .foregroundStyle(Theme.onNavy)
                .accessibilityAddTraits(.isHeader)
            Text("Join online in about five minutes, then bring photo ID to the front desk. You pay at the desk on your first visit.")
                .font(.subheadline)
                .foregroundStyle(Theme.onNavySoft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Become a member", action: join)
                .buttonStyle(PrimaryButtonStyle(fill: Theme.splashButton, text: Theme.splashButtonText))
                .padding(.top, 4)
            Button("I'm a member: sign in", action: signIn)
                .buttonStyle(SecondaryButtonStyle(color: .white))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.deep, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
