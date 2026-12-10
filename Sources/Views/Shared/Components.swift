import SwiftUI
import UIKit

// Small pieces every screen uses. The app is native iOS (lists, navigation,
// text that grows with the reader's text size) in the staff portal's look:
// its fonts, its navy and blue, its white cards on a cool grey page.

/// Plan, household and payment changes are front-desk jobs with money
/// attached; the app says so instead of offering a form.
enum DeskTopic {
    static let note = "Changes to your plan, your household or a payment are made at the front desk. Bring your card or your member number."
}

// MARK: - Opening the card from anywhere

private struct ShowCardKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    /// Opens the full-screen membership card (set by MainTabView).
    var showCard: () -> Void {
        get { self[ShowCardKey.self] }
        set { self[ShowCardKey.self] = newValue }
    }
}

/// The card button at the top right of Schedule, News and Account: the card
/// is one tap from every tab.
struct CardToolbarButton: View {
    @Environment(\.showCard) var showCard

    var body: some View {
        Button(action: showCard) {
            Label("My card", systemImage: "qrcode")
        }
        .accessibilityLabel("Show my membership card")
    }
}

// MARK: - Keyboards

extension View {
    /// A Done button above the keyboard: the number pads have no key that
    /// closes them, and the keyboard would otherwise cover the form's buttons.
    func keyboardDoneButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                                    to: nil, from: nil, for: nil)
                }
                .font(.ui(.body, .semibold))
            }
        }
    }
}

// MARK: - Labels

/// "Sisters only" / "Brothers only" / "Open to everyone", in words and colour.
struct AudienceLabel: View {
    let audience: Audience

    var body: some View {
        Text(audience.label)
            .font(.ui(.caption, .semibold))
            .foregroundStyle(Theme.ink(for: audience))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Theme.wash(for: audience), in: Capsule())
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A small rounded status: "Paid up", "Open until 9:00pm", "On now".
struct StatusPill: View {
    enum Tone { case good, warning, neutral, live }

    let text: String
    var tone: Tone = .neutral

    var body: some View {
        Text(text)
            .font(.ui(.caption, .semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(background, in: Capsule())
            .fixedSize(horizontal: false, vertical: true)
    }

    private var foreground: Color {
        switch tone {
        case .good: return Theme.open
        case .warning: return Theme.goldInk
        case .neutral: return Theme.inkSoft
        case .live: return Theme.live
        }
    }

    private var background: Color {
        switch tone {
        case .good: return Theme.openWash
        case .warning: return Theme.goldWash
        case .neutral: return Theme.privateWash
        case .live: return Theme.liveWash
        }
    }
}

/// The red bar across the top when there is no signal.
struct OfflineBar: View {
    var body: some View {
        Label("No connection · showing what was saved on this phone", systemImage: "wifi.slash")
            .font(.ui(.footnote, .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 16)
            .background(Theme.live)
            .accessibilityElement(children: .combine)
    }
}

/// A quiet note under a list: "Showing the copy saved on this phone."
struct NoteBanner: View {
    let text: String
    var systemImage = "info.circle"

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.ui(.footnote))
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Buttons

/// The full-width filled button: the portal's blue, or white on the navy panels.
struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Theme.action
    var text: Color = .white

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        PrimaryButtonBody(configuration: configuration, fill: fill, text: text)
    }

    private struct PrimaryButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let fill: Color
        let text: Color
        @Environment(\.isEnabled) var isEnabled

        var body: some View {
            configuration.label
                .font(.ui(.body, .semibold))
                .foregroundStyle(text)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 24)
                .padding(.vertical, 14)
                .padding(.horizontal, 16)
                .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.5)
        }
    }
}

/// The full-width second button. On a light screen it is the portal's white
/// button with a thin grey border and blue words; on the navy panels pass
/// `color: .white` for a white outline.
struct SecondaryButtonStyle: ButtonStyle {
    var color: Color?

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let fill: Color = color == nil ? (configuration.isPressed ? Theme.surface2 : Theme.card) : .clear
        return configuration.label
            .font(.ui(.body, .semibold))
            .foregroundStyle(color ?? Theme.action)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 24)
            .padding(.vertical, 13)
            .padding(.horizontal, 16)
            .background(fill, in: shape)
            .overlay {
                shape.strokeBorder(color ?? Theme.rule, lineWidth: color == nil ? 1 : 1.5)
                    .opacity(color == nil ? 1 : 0.6)
            }
            .contentShape(Rectangle())
            .opacity(color != nil && configuration.isPressed ? 0.7 : 1)
    }
}

/// The one destructive step ("Delete my account"). White on the app's red is 5.2:1.
struct DangerButtonStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        PrimaryButtonStyle(fill: Theme.live, text: .white).makeBody(configuration: configuration)
    }
}

/// The navy "Done"/"Close" button at the foot of a sheet.
struct NavyButtonStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        PrimaryButtonStyle().makeBody(configuration: configuration)
    }
}

/// A row that opens a web page, a call, an email or Maps.
struct LinkRow: View {
    let title: String
    var detail: String?
    let systemImage: String

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.ui(.body))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                if let detail {
                    Text(detail)
                        .font(.ui(.footnote))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: systemImage)
                .font(.ui(.body))
                .foregroundStyle(Theme.action)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

// MARK: - Cards on Home

/// A rounded white panel with a small heading, for Home's sections.
struct HomeSection<Content: View>: View {
    let title: String
    var action: (title: String, run: () -> Void)?
    let content: Content

    init(_ title: String, action: (title: String, run: () -> Void)? = nil,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.action = action
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.ui(.title3, .bold))
                    .tracking(-0.3)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if let action {
                    Button(action: action.run) {
                        Text(action.title)
                            .font(.ui(.subheadline, .semibold))
                            .foregroundStyle(Theme.action)
                            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .portalCard()
    }
}

// MARK: - Lists in the portal's look

/// A list section's heading as the portal sets its labels: small semibold
/// capitals, a little spaced, in the muted ink.
struct SectionLabel<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .font(.ui(.caption, .semibold))
            .tracking(0.8)
            .textCase(.uppercase)
            .foregroundStyle(Theme.inkSoft)
            .accessibilityAddTraits(.isHeader)
    }
}

extension SectionLabel where Content == Text {
    init(_ title: String) {
        self.content = Text(title)
    }
}

/// The small print under a list section.
struct SectionNote<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .font(.ui(.footnote))
            .foregroundStyle(Theme.inkSoft)
    }
}

extension View {
    /// A list or form on the portal's cool grey page instead of Apple's
    /// settings grey.
    func portalList() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.paper)
    }

    /// The portal's card: white, rounded, with a thin grey border.
    func portalCard(cornerRadius: CGFloat = 14) -> some View {
        background(Theme.card, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.rule, lineWidth: 1)
            }
    }
}

/// One calendar item as a row: time, title, place, who it is for.
struct CalendarItemRow: View {
    let item: CalendarItem
    /// The hour now, when the row is for today (to mark "On now" and past items).
    var hourNow: Double?

    var body: some View {
        let state = hourNow.map { item.state(at: $0) }
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 2)
                .fill(state == .on ? Theme.live : Theme.category(item.category))
                .frame(width: 4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.timeRangeText)
                        .font(.ui(.subheadline, .semibold).monospacedDigit())
                        .foregroundStyle(state == .on ? Theme.live : Theme.inkSoft)
                    if state == .on {
                        StatusPill(text: "On now", tone: .live)
                    }
                }
                Text(item.title)
                    .font(.ui(.body, .semibold))
                    .foregroundStyle(state == .past ? Theme.inkFaint : Theme.ink)
                    .multilineTextAlignment(.leading)
                if !item.detailLine.isEmpty {
                    Text(item.detailLine)
                        .font(.ui(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                }
                AudienceLabel(audience: item.audience)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
