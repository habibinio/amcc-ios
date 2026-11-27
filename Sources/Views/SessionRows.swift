import SwiftUI

/// One session in a list: time on the left, title, place and who it is for.
struct SessionRow: View {
    let session: Session
    var state: SessionState = .upcoming
    /// The time column grows with the reader's text size.
    @ScaledMetric(relativeTo: .caption) var timeWidth: CGFloat = 58
    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    var body: some View {
        // At the accessibility text sizes the time goes above the title, so
        // the title keeps the whole width instead of a narrow column.
        let large = dynamicTypeSize.isAccessibilitySize
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 13))
        layout {
            Text(session.time)
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(state == .on ? Theme.live : Theme.inkFaint)
                .frame(width: large ? nil : timeWidth, alignment: .leading)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(session.title)
                        .font(.subheadline.weight(state == .past ? .medium : .semibold))
                        .foregroundStyle(state == .past ? Theme.inkFaint : Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !session.price.isEmpty {
                        Text(session.price)
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(Theme.goldInk)
                            .fixedSize()
                            .accessibilityLabel("Charge applies")
                    }
                    if state == .on {
                        CapsLabel("On now", color: Theme.live, tracking: 1.0)
                            .fixedSize()
                    }
                }
                Text(session.rowMeta)
                    .font(.caption)
                    .foregroundStyle(state == .past ? Theme.inkFaint : Theme.inkSoft)
                AudienceChip(audience: session.audience, faded: state == .past)
                    .padding(.top, 4)
            }
            if !large { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(state == .on ? Theme.liveWash : Color.clear)
        }
        .overlay(alignment: .leading) {
            if state == .on {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Theme.live)
                    .frame(width: 3)
                    .padding(.vertical, 11)
                    .padding(.leading, 3)
            }
        }
        .overlay(alignment: .bottom) {
            if state != .on {
                Rectangle().fill(Theme.hair).frame(height: 1).padding(.horizontal, 12)
            }
        }
        .contentShape(Rectangle())
        .padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows the details")
    }
}

/// "Morning", "Afternoon", "Evening" strips on Home.
struct BandHeader: View {
    let name: String
    let done: Bool

    var body: some View {
        HStack {
            Text(name)
                .font(Fonts.serif(11.5, relativeTo: .caption))
                .fontWeight(.bold)
                .tracking(1.7)
                .textCase(.uppercase)
                .foregroundStyle(done ? Theme.inkFaint : Theme.goldInk)
                .accessibilityAddTraits(.isHeader)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(done ? Theme.paper : Theme.band,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 8)
        .padding(.top, 16)
        .padding(.bottom, 3)
    }
}

/// The red "Now" rule across the day.
struct NowLine: View {
    @ScaledMetric(relativeTo: .caption) var timeWidth: CGFloat = 58

    var body: some View {
        HStack(spacing: 13) {
            Text("Now")
                .font(.caption2.weight(.heavy))
                .tracking(1.1)
                .textCase(.uppercase)
                .foregroundStyle(Theme.live)
                .frame(width: timeWidth, alignment: .leading)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LinearGradient(colors: [Theme.live, Theme.live.opacity(0.18)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(height: 2)
                Circle().fill(Theme.live).frame(width: 8, height: 8).offset(x: -5)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 22)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Now")
    }
}

extension InfoSheet {
    /// The detail sheet for a session.
    init(session: Session) {
        self.init(kicker: nil,
                  title: session.title,
                  meta: session.detailMeta,
                  audience: session.audience,
                  bodyText: session.detailNote)
    }
}
