import SwiftUI

/// The centre's announcements: anything urgent pinned at the top, then the
/// rest newest first. New ones (first 14 days, not opened) carry a dot.
struct NewsView: View {
    @Environment(AppModel.self) var model
    @Environment(NoticeReadStore.self) var reads

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                let today = CentreClock(date: AppClock.now(context.date)).today
                let current = NoticeBoard.current(model.notices, today: today)
                let urgent = current.filter { $0.kind == .urgent }
                let rest = current.filter { $0.kind != .urgent }
                List {
                    if current.isEmpty {
                        Section {
                            empty
                        }
                    }
                    if !urgent.isEmpty {
                        Section("Important") {
                            ForEach(urgent) { row($0, today: today) }
                        }
                    }
                    if !rest.isEmpty {
                        Section(urgent.isEmpty ? "From the centre" : "Also from the centre") {
                            ForEach(rest) { row($0, today: today) }
                        }
                    }
                    if model.noticesState == .failed && !current.isEmpty {
                        Section {
                            NoteBanner(text: "Could not check for new notices. These are the last ones loaded.",
                                       systemImage: "arrow.clockwise")
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .refreshable { await model.refresh() }
            }
            .navigationTitle("News")
            .navigationDestination(for: Notice.self) { notice in
                NoticeDetailView(notice: notice)
            }
            .toolbar {
                if model.isMember {
                    ToolbarItem(placement: .topBarTrailing) { CardToolbarButton() }
                }
            }
        }
    }

    private func row(_ notice: Notice, today: CalendarDay) -> some View {
        let unread = reads.isUnread(notice, today: today)
        return NavigationLink(value: notice) {
            HStack(alignment: .top, spacing: 10) {
                Circle()
                    .fill(unread ? Theme.live : Color.clear)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(NoticeText.kicker(notice, today: today))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(notice.kind == .urgent ? Theme.live : Theme.goldInk)
                    Text(notice.title)
                        .font(.body.weight(unread ? .bold : .semibold))
                        .foregroundStyle(.primary)
                    if !notice.body.isEmpty {
                        Text(notice.body)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(2)
                    }
                }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
            .accessibilityValue(unread ? "New" : "")
        }
    }

    @ViewBuilder
    private var empty: some View {
        switch model.noticesState {
        case .loading, .idle:
            HStack {
                ProgressView()
                Text("Loading the news…").foregroundStyle(Theme.inkSoft)
            }
        case .failed:
            VStack(alignment: .leading, spacing: 8) {
                Text("The news could not be loaded.")
                    .font(.body.weight(.semibold))
                Text("Check your connection, then try again.")
                    .foregroundStyle(Theme.inkSoft)
                Button("Try again") { Task { await model.loadCentre() } }
                    .buttonStyle(.borderless)
            }
        case .loaded:
            VStack(alignment: .leading, spacing: 4) {
                Text("No news right now.")
                    .font(.body.weight(.semibold))
                Text("Announcements from the centre show here.")
                    .foregroundStyle(Theme.inkSoft)
            }
        }
    }
}

/// One notice in full. Opening it clears its dot.
struct NoticeDetailView: View {
    let notice: Notice
    @Environment(NoticeReadStore.self) var reads

    var body: some View {
        let today = CentreClock(date: AppClock.now()).today
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(NoticeText.kicker(notice, today: today))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(notice.kind == .urgent ? Theme.live : Theme.goldInk)
                Text(notice.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if !notice.body.isEmpty {
                    Text(notice.body)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                Text("From \(Centre.name)")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .navigationTitle("News")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onAppear { reads.markRead(notice) }
    }
}

/// How a notice's date line reads.
enum NoticeText {
    /// "Urgent · Today", "Event · 3 days ago", or just "Yesterday".
    static func kicker(_ notice: Notice, today: CalendarDay) -> String {
        let when = DateText.postedText(notice.posted, today: today)
        switch notice.kind {
        case .urgent: return "Urgent · \(when)"
        case .event: return "Event · \(when)"
        case .info: return when
        }
    }
}
