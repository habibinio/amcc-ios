import SwiftUI

// Small pieces shared by every screen. Sizes follow the web app, mapped to
// iOS text styles so they grow with the reader's text size.

/// The centre's tree mark as a small rounded tile.
struct MarkTile: View {
    var size: CGFloat = 30
    var corner: CGFloat = 8

    var body: some View {
        Image("Mark")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Small spaced capitals: section labels, chips, the "when" line on sheets.
struct CapsLabel: View {
    let text: String
    var color: Color = Theme.inkFaint
    var font: Font = .caption2.weight(.heavy)
    var tracking: CGFloat = 1.2

    init(_ text: String, color: Color = Theme.inkFaint,
         font: Font = .caption2.weight(.heavy), tracking: CGFloat = 1.2) {
        self.text = text
        self.color = color
        self.font = font
        self.tracking = tracking
    }

    var body: some View {
        Text(text)
            .font(font)
            .tracking(tracking)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }
}

/// The top of every tab: a serif title in capitals, the mark, a hairline.
struct Masthead<Extra: View>: View {
    let title: String
    let subtitle: String?
    let extra: Extra

    init(_ title: String, subtitle: String? = nil, @ViewBuilder extra: () -> Extra) {
        self.title = title
        self.subtitle = subtitle
        self.extra = extra()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Fonts.serif(14, relativeTo: .headline))
                        .tracking(1.8)
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        CapsLabel(subtitle, font: .caption2.weight(.bold), tracking: 1.4)
                    }
                }
                Spacer(minLength: 0)
                MarkTile(size: 30)
            }
            extra
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.rule).frame(height: 1).padding(.horizontal, 20)
        }
    }
}

extension Masthead where Extra == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: String, trailing: String? = nil) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        // The count goes under the title at the accessibility text sizes.
        let large = dynamicTypeSize.isAccessibilitySize
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        layout {
            Text(title)
                .font(Fonts.serif(14.5, relativeTo: .headline))
                .tracking(2.1)
                .textCase(.uppercase)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            if !large { Spacer(minLength: 0) }
            if let trailing { CapsLabel(trailing) }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }
}

/// A soft tinted label: who a session is for, the open/closed chip, standing.
struct Chip: View {
    let text: String
    let foreground: Color
    let background: Color
    var outlined = false

    var body: some View {
        Text(text)
            .font(.caption2.weight(.heavy))
            .tracking(0.9)
            .textCase(.uppercase)
            .foregroundStyle(foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(outlined ? Color.clear : background)
            }
            .overlay {
                if outlined {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(foreground, lineWidth: 1)
                }
            }
    }
}

/// "Sisters only" / "Brothers only" / "Open to everyone": first-class on
/// every row, never hidden behind a tap.
struct AudienceChip: View {
    let audience: Audience
    var faded = false

    var body: some View {
        Chip(text: audience.label,
             foreground: Theme.ink(for: audience),
             background: Theme.wash(for: audience),
             outlined: faded)
    }
}

/// A rounded row on the paper ground, as on the Card tab.
struct AccountRow: View {
    let title: String
    var detail: Text?
    var systemImage: String = "chevron.right"
    var titleColor: Color = Theme.ink

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(titleColor)
                    .multilineTextAlignment(.leading)
                if let detail {
                    detail
                        .font(.caption)
                        .foregroundStyle(Theme.inkFaint)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkFaint)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .contentShape(Rectangle())
        .padding(.horizontal, 8)
    }
}

extension View {
    /// The tabs have no navigation bar, so nothing stopped scrolled content
    /// from running under the clock and battery. This puts the page colour
    /// behind the status bar, as a navigation bar's background would.
    /// Apply it to a ScrollView that reaches the top of the screen.
    func statusBarBackdrop() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear
                .frame(height: 0)
                .background(Theme.card, ignoresSafeAreaEdges: .top)
        }
    }
}

/// The red bar across the top when there is no signal.
struct OfflineBar: View {
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "wifi.slash")
                .font(.caption2.weight(.bold))
                .accessibilityHidden(true)
            Text("No connection · showing the last update")
                .font(.caption2.weight(.heavy))
                .tracking(0.7)
                .textCase(.uppercase)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .padding(.horizontal, 16)
        .background(Theme.live)
        .accessibilityElement(children: .combine)
    }
}

/// The navy "Close" button at the foot of every sheet.
struct NavyButtonStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .font(.footnote.weight(.heavy))
            .tracking(1.4)
            .textCase(.uppercase)
            .foregroundStyle(Color(hex: 0xEFE9DC))
            .frame(maxWidth: .infinity)
            .padding(14)
            .background(Theme.deep, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// A full-width button in gold. `fill`/`text` let the sign-in screen and the
/// card use their own pair.
struct GoldButtonStyle: ButtonStyle {
    var fill: Color = Theme.splashButton
    var text: Color = Theme.splashButtonText

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        GoldButtonBody(configuration: configuration, fill: fill, text: text)
    }

    private struct GoldButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let fill: Color
        let text: Color
        // Not private: a private stored property would make the memberwise
        // initializer private too, and makeBody above needs it.
        @Environment(\.isEnabled) var isEnabled

        var body: some View {
            configuration.label
                .font(.footnote.weight(.heavy))
                .tracking(1.6)
                .textCase(.uppercase)
                .foregroundStyle(text)
                .frame(maxWidth: .infinity, minHeight: 20)
                .padding(15)
                .background(fill, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .opacity(isEnabled ? 1 : 0.6)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
        }
    }
}

/// The full-width red button for the one destructive step ("Delete my
/// account"). White on the app's red is 5.2:1.
struct DangerButtonStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        DangerButtonBody(configuration: configuration)
    }

    private struct DangerButtonBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) var isEnabled

        var body: some View {
            configuration.label
                .font(.footnote.weight(.heavy))
                .tracking(1.4)
                .textCase(.uppercase)
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 20)
                .padding(15)
                .background(Theme.live, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .opacity(isEnabled ? 1 : 0.6)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
        }
    }
}

/// A row on the About screen that opens a web page, a call, an email or Maps.
struct LinkRow: View {
    let title: String
    var detail: String?
    let systemImage: String

    var body: some View {
        AccountRow(title: title, detail: detail.map { Text($0) }, systemImage: systemImage)
    }
}

/// One sheet for every detail: a session, a notice, a front-desk note.
struct InfoSheet: View {
    var kicker: String?
    let title: String
    var meta: String?
    var audience: Audience?
    var bodyText: String?

    @Environment(\.dismiss) private var dismiss

    init(kicker: String? = nil, title: String, meta: String? = nil,
         audience: Audience? = nil, bodyText: String? = nil) {
        self.kicker = kicker
        self.title = title
        self.meta = meta
        self.audience = audience
        self.bodyText = bodyText
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let kicker {
                        CapsLabel(kicker, color: Theme.goldInk, font: .caption.weight(.heavy), tracking: 1.3)
                    }
                    Text(title)
                        .font(Fonts.serif(23, relativeTo: .title2))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 6)
                        .padding(.bottom, 5)
                        .accessibilityAddTraits(.isHeader)
                    if let meta {
                        Text(meta).font(.subheadline).foregroundStyle(Theme.inkSoft)
                    }
                    if let audience {
                        AudienceChip(audience: audience).padding(.top, 12)
                    }
                    if let bodyText {
                        Rectangle().fill(Theme.hair).frame(height: 1).padding(.top, 14)
                        Text(bodyText)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSoft)
                            .lineSpacing(3)
                            .padding(.top, 14)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 28)
            }
            Button("Close") { dismiss() }
                .buttonStyle(NavyButtonStyle())
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 8)
        }
        .background(Theme.card)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.card)
    }
}

/// Plan, household and payment changes are front-desk jobs with money
/// attached; the app says so instead of offering a form.
enum DeskTopic: String, Identifiable {
    case membership, paying, household

    var id: String { rawValue }

    var title: String {
        switch self {
        case .membership: return "Your membership"
        case .paying: return "Paying"
        case .household: return "Your household"
        }
    }

    static let note = "Changes to your plan, your household or a payment are made at the front desk. Bring your card or your member number."
}
