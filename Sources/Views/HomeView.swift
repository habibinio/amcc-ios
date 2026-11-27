import SwiftUI

/// Today at the centre: open or closed, what is on now, the day's sessions,
/// and a one-line membership status. Redraws every minute.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var detail: Session?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = AppClock.now(context.date)
            let clock = CentreClock(date: now)
            let day = Timetable.day(weekday: clock.weekday, hour: clock.hour)
            let open = Timetable.openStatus(weekday: clock.weekday, hour: clock.hour)
            // At the accessibility text sizes the date goes above the chip.
            let large = dynamicTypeSize.isAccessibilitySize
            let dateRow = large
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Masthead("Al-Madinah", subtitle: "Community Center · Toledo") {
                        dateRow {
                            // "Tuesday, November 24", or "Tue, Nov 24" when the
                            // long form and the chip do not fit on one line, or
                            // the short form over two lines rather than cut.
                            ViewThatFits(in: .horizontal) {
                                Text(DateText.longDate(now)).lineLimit(1)
                                Text(DateText.shortDate(now)).lineLimit(1)
                                Text(DateText.shortDate(now))
                            }
                            .font(Fonts.serif(16.5, relativeTo: .body))
                            .foregroundStyle(Theme.ink)
                            if !large { Spacer(minLength: 0) }
                            Chip(text: open.text,
                                 foreground: open.isOpen ? Theme.open : Theme.inkSoft,
                                 background: open.isOpen ? Theme.openWash : Theme.paper)
                                .fixedSize(horizontal: !large, vertical: true)
                        }
                        .padding(.top, 12)
                        .overlay(alignment: .top) {
                            Rectangle().fill(Theme.hair).frame(height: 1)
                        }
                        .padding(.top, 15)
                    }

                    NowBand(day: day, clockText: DateText.clock(now))

                    SectionHeader("The day",
                                  trailing: "\(day.sessionCount) session\(day.sessionCount == 1 ? "" : "s")")

                    ForEach(day.items) { item in
                        switch item {
                        case .band(let name, let done):
                            BandHeader(name: name, done: done)
                        case .nowLine:
                            NowLine()
                        case .session(let session, let state):
                            Button { detail = session } label: {
                                SessionRow(session: session, state: state)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if let membership = model.membership {
                        MembershipLine(membership: membership, today: clock.today)
                            .padding(.top, 10)
                    }
                }
                .padding(.bottom, 24)
            }
            .refreshable { await model.refresh() }
            .statusBarBackdrop()
        }
        .background(Theme.card)
        .sheet(item: $detail) { session in
            InfoSheet(session: session)
        }
    }
}

/// The navy headline card: what is happening now, or what is next.
private struct NowBand: View {
    let day: DaySummary
    let clockText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                CapsLabel(day.live == nil ? "Nothing on right now" : "Happening now",
                          color: Theme.goldLit, font: .caption2.weight(.heavy), tracking: 1.6)
                Text("· \(clockText)")
                    .font(.caption2.weight(.heavy).monospacedDigit())
                    .foregroundStyle(Theme.onNavySoft)
            }
            .padding(.bottom, 6)

            if let live = day.live {
                Text(live.title)
                    .font(Fonts.serif(19.5, relativeTo: .title3))
                    .foregroundStyle(Theme.onNavy)
                Text(live.bandMeta)
                    .font(.caption)
                    .foregroundStyle(Theme.onNavySoft)
                    .padding(.top, 3)
                if let next = day.next {
                    NextLine(label: "Next — \(next.title)", time: next.time)
                }
            } else {
                Text(day.next == nil ? "Nothing more today" : "Next up")
                    .font(Fonts.serif(19.5, relativeTo: .title3))
                    .foregroundStyle(Color(hex: 0xD8CDBB))
                Text(day.next.map { "\($0.title) · \($0.bandMeta)" } ?? "The timetable starts again tomorrow.")
                    .font(.caption)
                    .foregroundStyle(Theme.onNavySoft)
                    .padding(.top, 3)
                if let next = day.next {
                    NextLine(label: "Starts", time: next.time)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.top, 15)
        .padding(.bottom, 16)
        .background(Theme.deep, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .shadow(color: Color(hex: 0x1F5FA0).opacity(0.45), radius: 16, y: 12)
        .padding(.horizontal, 8)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
    }

    private struct NextLine: View {
        let label: String
        let time: String

        var body: some View {
            HStack(alignment: .firstTextBaseline) {
                CapsLabel(label, color: Color(hex: 0xD2C4A0), font: .caption2.weight(.bold), tracking: 1.3)
                    .lineLimit(2)
                Spacer(minLength: 8)
                Text(time)
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.goldLit)
            }
            .padding(.top, 9)
            .overlay(alignment: .top) {
                Rectangle().fill(Theme.gold.opacity(0.28)).frame(height: 1)
            }
            .padding(.top, 10)
        }
    }
}

/// "Family membership · renews 14 Oct   PAID UP"
private struct MembershipLine: View {
    let membership: MembershipSnapshot
    let today: CalendarDay

    var body: some View {
        HStack(spacing: 10) {
            leadText
                .font(.caption)
                .foregroundStyle(Theme.inkFaint)
            Spacer(minLength: 0)
            Chip(text: membership.standing,
                 foreground: membership.isPaidUp ? Theme.open : Theme.goldInk,
                 background: membership.isPaidUp ? Theme.openWash : Theme.goldWash)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
    }

    private var leadText: Text {
        let lead = Text(membership.membershipLead)
        guard let renewal = membership.renewalText(today: today) else { return lead }
        return lead + Text(" · ") + Text(renewal).fontWeight(.semibold).foregroundColor(Theme.inkSoft)
    }
}
