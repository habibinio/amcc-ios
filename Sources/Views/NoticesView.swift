import SwiftUI

/// The centre's announcements for this member. Opening one clears its unread dot.
struct NoticesView: View {
    @Environment(AppModel.self) private var model
    @Environment(NoticeReadStore.self) private var reads
    @State private var open: Notice?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let today = CentreClock(date: AppClock.now(context.date)).today
            let notices = NoticeBoard.current(model.notices, today: today)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Masthead("Notices")
                    if notices.isEmpty {
                        Text(model.noticesFailed
                             ? "The notices could not be loaded. Pull down to try again."
                             : "No notices right now.")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkFaint)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 22)
                    } else if model.noticesFailed {
                        Text("Could not check for new notices. These are the last ones loaded.")
                            .font(.caption)
                            .foregroundStyle(Theme.inkFaint)
                            .padding(.horizontal, 20)
                    }
                    ForEach(notices) { notice in
                        Button {
                            open = notice
                            reads.markRead(notice)
                        } label: {
                            NoticeCard(notice: notice,
                                       when: DateText.postedText(notice.posted, today: today),
                                       unread: reads.isUnread(notice, today: today))
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens the notice")
                    }
                }
                .padding(.bottom, 24)
            }
            .refreshable { await model.refresh() }
            .statusBarBackdrop()
            .sheet(item: $open) { notice in
                InfoSheet(kicker: NoticeCard.kicker(notice, when: DateText.postedText(notice.posted, today: today)),
                          title: notice.title,
                          meta: "From the centre",
                          bodyText: notice.body.isEmpty ? nil : notice.body)
            }
        }
        .background(Theme.card)
    }
}

private struct NoticeCard: View {
    let notice: Notice
    let when: String
    let unread: Bool

    /// "Urgent · Today", "Event · 3 days ago", or just the date.
    static func kicker(_ notice: Notice, when: String) -> String {
        switch notice.kind {
        case .urgent: return "Urgent · \(when)"
        case .event: return "Event · \(when)"
        case .info: return when
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                CapsLabel(Self.kicker(notice, when: when),
                          color: notice.kind == .urgent ? Theme.live : Theme.goldInk, tracking: 1.3)
                if unread {
                    Circle().fill(Theme.live).frame(width: 5, height: 5)
                        .accessibilityHidden(true)
                }
            }
            Text(notice.title)
                .font(Fonts.serif(16.5, relativeTo: .headline))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.leading)
                .padding(.top, 5)
                .padding(.bottom, 3)
            if !notice.body.isEmpty {
                Text(notice.body)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(2)
                    .lineLimit(4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
        .background(unread ? Color(hex: 0xFFFCF4) : Theme.card,
                    in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .strokeBorder(unread ? Theme.goldLit : Theme.hair, lineWidth: 1)
        }
        .padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
        .accessibilityValue(unread ? "Unread" : "")
    }
}
