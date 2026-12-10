import SwiftUI

/// The app's tab bar: a floating glass pill in the centre's navy, in place of
/// Apple's stock bar. Modelled on the Influence Café demo's bar.
///
/// - The glass is frosted white that the page slides under, with a hairline
///   rim and a soft navy shadow that sits outside the glass only.
/// - The selected tab sits on a navy pill that glides between tabs. The pill
///   can be taken in hand: slide a finger along the bar and the pill follows
///   it, and the tab under the finger opens on release.
/// - The icons and words are white exactly where the pill is under them, and
///   grey everywhere else. The bar draws the row twice, one colour apart, and
///   the pill's own shape cuts between them, so the words never go white on
///   white mid-slide.
///
/// VoiceOver and the UI tests see four plain buttons ("tab-home"…), with the
/// selected one marked selected and News carrying its unread count.
struct GlassTabBar: View {
    struct Item: Identifiable {
        let tab: AppTab
        let title: String
        let symbol: String
        var badge: Int = 0
        var id: AppTab { tab }
    }

    @Binding var selection: AppTab
    let items: [Item]

    /// Room the bar takes at the foot of each tab, so the last row of a list
    /// can scroll clear of it.
    static let clearance: CGFloat = height + 10
    static let height: CGFloat = 64
    private static let inset: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where the finger is along the bar while it is down, in bar points.
    @State private var fingerX: CGFloat?
    /// The tab under the finger while it is down (for the haptic tick).
    @State private var hoverIndex: Int?

    var body: some View {
        GeometryReader { geo in
            let inner = max(geo.size.width - Self.inset * 2, 1)
            let slot = inner / CGFloat(max(items.count, 1))
            let pillX = pillOffset(slot: slot, inner: inner)

            ZStack(alignment: .topLeading) {
                // The light the pill carries: a soft blue bloom, kept inside
                // the glass so it reads as light in the material.
                Capsule()
                    .fill(Theme.action.opacity(fingerX == nil ? 0.20 : 0.30))
                    .frame(width: slot * 1.25, height: Self.height - Self.inset * 2)
                    .blur(radius: 16)
                    .offset(x: pillX - slot * 0.125)

                // The pill.
                Capsule()
                    .fill(LinearGradient(colors: [Theme.action, Theme.deep],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay {
                        Capsule()
                            .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.04)],
                                                         startPoint: .top, endPoint: .bottom),
                                          lineWidth: 1)
                    }
                    .shadow(color: Theme.deep.opacity(fingerX == nil ? 0.30 : 0.42),
                            radius: fingerX == nil ? 6 : 10, x: 0, y: fingerX == nil ? 3 : 6)
                    .frame(width: slot, height: Self.height - Self.inset * 2)
                    .offset(x: pillX)

                // The row twice: grey where the pill is not, white where it is.
                row(lit: false, slot: slot)
                    .mask {
                        Rectangle()
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .frame(width: slot, height: Self.height - Self.inset * 2)
                                    .offset(x: pillX)
                                    .blendMode(.destinationOut)
                            }
                            .compositingGroup()
                    }
                row(lit: true, slot: slot)
                    .mask(alignment: .leading) {
                        Capsule()
                            .frame(width: slot, height: Self.height - Self.inset * 2)
                            .offset(x: pillX)
                    }
            }
            .frame(width: inner, height: Self.height - Self.inset * 2, alignment: .topLeading)
            .clipShape(Capsule())
            .padding(Self.inset)
            .background { glass }
            .scaleEffect(fingerX != nil && !reduceMotion ? 1.025 : 1)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .interactiveSpring(response: 0.32, dampingFraction: 0.86),
                       value: fingerX)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.82),
                       value: selection)
            // The VoiceOver buttons sit over the bar; the gesture goes on after
            // them so a touch on any of them still reaches it.
            .overlay { accessibilityRow(slot: slot) }
            .contentShape(Capsule())
            .gesture(drag(slot: slot, inner: inner))
            // A tick as the finger crosses into another tab, and one when a tab opens.
            .sensoryFeedback(.selection, trigger: hoverIndex) { old, new in
                old != nil && new != nil && old != new
            }
            .sensoryFeedback(.selection, trigger: selection)
        }
        .frame(height: Self.height)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tab-bar")
    }

    // MARK: - Pieces

    /// Frosted white glass with a light rim, and a navy shadow outside it only
    /// (a shadow under the glass would grey the glass itself).
    private var glass: some View {
        ZStack {
            Capsule()
                .fill(Color.white)
                .shadow(color: Theme.deep.opacity(fingerX == nil ? 0.16 : 0.22), radius: 22, x: 0, y: 12)
                .shadow(color: Theme.deep.opacity(0.07), radius: 3, x: 0, y: 1)
                .mask {
                    Rectangle()
                        .padding(-60)
                        .overlay { Capsule().blendMode(.destinationOut) }
                        .compositingGroup()
                }
            Capsule().fill(.ultraThinMaterial)
            Capsule().fill(Color.white.opacity(fingerX == nil ? 0.62 : 0.78))
            Capsule()
                .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.95), Theme.rule.opacity(0.9)],
                                             startPoint: .top, endPoint: .bottom),
                              lineWidth: 1)
        }
        .allowsHitTesting(false)
    }

    private func row(lit: Bool, slot: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                VStack(spacing: 3) {
                    Image(systemName: item.symbol)
                        .symbolVariant(lit ? .fill : .none)
                        .font(.system(size: 19, weight: lit ? .semibold : .regular))
                        .frame(height: 24)
                        .overlay(alignment: .topTrailing) {
                            if item.badge > 0 { badge(item.badge) }
                        }
                    Text(item.title)
                        .font(.custom(Fonts.semibold, size: 11, relativeTo: .caption2))
                        .tracking(0.15)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(lit ? Color.white : Theme.inkSoft)
                .frame(width: slot, height: Self.height - Self.inset * 2)
            }
        }
        .accessibilityHidden(true)
    }

    private func badge(_ count: Int) -> some View {
        Text(count > 9 ? "9+" : "\(count)")
            .font(.custom(Fonts.bold, fixedSize: 10))
            .monospacedDigit()
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .frame(minWidth: 16, minHeight: 16)
            .background(Theme.live, in: Capsule())
            .overlay { Capsule().strokeBorder(Color.white, lineWidth: 1.5) }
            .offset(x: 11, y: -5)
    }

    /// Four plain buttons over the bar for VoiceOver, Switch Control and the
    /// UI tests. They have no gesture of their own: a touch on one goes to the
    /// bar's gesture, which opens the tab under the finger.
    private func accessibilityRow(slot: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let selected = item.tab == selection
                Color.clear
                    .frame(width: slot)
                    .contentShape(Rectangle())
                    .accessibilityElement()
                    .accessibilityLabel(item.title)
                    .accessibilityValue(item.badge > 0 ? "\(item.badge) new" : "")
                    .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                    .accessibilityIdentifier("tab-\(item.title.lowercased())")
                    .accessibilityAction { selection = item.tab }
                    .accessibilityShowsLargeContentViewer {
                        Label(item.title, systemImage: item.symbol)
                    }
            }
        }
        .padding(Self.inset)
    }

    // MARK: - Geometry and the finger

    private func index(of tab: AppTab) -> Int {
        items.firstIndex { $0.tab == tab } ?? 0
    }

    private func index(atX x: CGFloat, slot: CGFloat) -> Int {
        min(max(Int((x / slot).rounded(.down)), 0), items.count - 1)
    }

    /// The pill's left edge: on the selected tab, or under the finger while it
    /// is down (held inside the bar's ends).
    private func pillOffset(slot: CGFloat, inner: CGFloat) -> CGFloat {
        if let fingerX {
            return min(max(fingerX - slot / 2, 0), inner - slot)
        }
        return CGFloat(index(of: selection)) * slot
    }

    private func drag(slot: CGFloat, inner: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                let x = value.location.x - Self.inset
                fingerX = x
                hoverIndex = index(atX: x, slot: slot)
            }
            .onEnded { value in
                let x = value.location.x - Self.inset
                let chosen = items[index(atX: x, slot: slot)].tab
                fingerX = nil
                hoverIndex = nil
                if chosen != selection { selection = chosen }
            }
    }
}
