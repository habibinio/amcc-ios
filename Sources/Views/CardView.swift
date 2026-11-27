import SwiftUI
import UIKit

/// The membership card the front desk scans, then who is on it, the plan,
/// the balance, and sign-out. Works with no signal from the saved copy.
struct CardView: View {
    @Environment(AppModel.self) private var model
    @State private var familyOpen = false
    @State private var desk: DeskTopic?
    @State private var confirmSignOut = false
    @State private var deleteOpen = false

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                let today = CentreClock(date: AppClock.now(context.date)).today
                GeometryReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Masthead("Your card")
                            if let membership = model.membership {
                                // A short screen (iPhone SE) gets a smaller QR
                                // so the scanning hint shows without scrolling.
                                content(membership, today: today, compact: proxy.size.height < 640)
                            }
                        }
                        .padding(.bottom, 24)
                    }
                    .refreshable { await model.refresh() }
                    .statusBarBackdrop()
                }
            }
            .background(Theme.card)
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $desk) { topic in
            InfoSheet(kicker: "Membership", title: topic.title, bodyText: DeskTopic.note)
        }
        .confirmationDialog("Sign out of AMCC on this phone?",
                            isPresented: $confirmSignOut,
                            titleVisibility: .visible) {
            Button("Sign out", role: .destructive) {
                Task { await model.signOut() }
            }
        } message: {
            Text("Your saved card is removed from this phone too.")
        }
        .sheet(isPresented: $deleteOpen) {
            DeleteAccountView(membership: model.membership)
                .environment(model)
        }
        // A phone that dims in the queue is the commonest "it won't scan".
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ViewBuilder
    private func content(_ m: MembershipSnapshot, today: CalendarDay, compact: Bool) -> some View {
        MemberCardPanel(membership: m,
                        cardRequest: model.cardRequest,
                        canRequestNumber: !model.showingSavedCard,
                        qrSize: compact ? 176 : 216,
                        requestNumber: { Task { await model.requestCardNumber() } })
            .padding(.horizontal, 8)
            .padding(.top, 16)
            .padding(.bottom, 4)

        if m.cardCode != nil {
            (Text("At the desk: ").fontWeight(.semibold).foregroundColor(Theme.inkSoft)
                + Text("turn your brightness up and hold the screen face-down over the scanner, about a hand's width away."))
                .hint()
        }
        if model.showingSavedCard {
            Text("No signal — this is your card from your last visit. It still scans.")
                .hint()
        }

        Button {
            withAnimation(.snappy) { familyOpen.toggle() }
        } label: {
            HStack(spacing: 10) {
                Text("Everyone on this card")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                if let count = m.householdCountText {
                    CapsLabel(count)
                }
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.inkFaint)
                    .rotationEffect(.degrees(familyOpen ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            .contentShape(Rectangle())
            .padding(.horizontal, 8)
        }
        .buttonStyle(.plain)
        .padding(.top, 16)
        .accessibilityValue(familyOpen ? "Shown" : "Hidden")

        if familyOpen {
            FamilyView(membership: m, today: today, showDesk: { desk = .household })
        }

        accountRows(m, today: today)
    }

    /// Membership, payment, about, sign out. A separate builder so no block
    /// holds more than ten views.
    private func accountRows(_ m: MembershipSnapshot, today: CalendarDay) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader("Membership")
            Button { desk = .membership } label: {
                AccountRow(title: m.planTitle, detail: planDetail(m, today: today))
            }
            .buttonStyle(.plain)
            .padding(.top, 2)

            SectionHeader("Payment")
            Button { desk = .paying } label: {
                AccountRow(title: m.paymentTitle, detail: Text("Pay at the front desk"))
            }
            .buttonStyle(.plain)
            .padding(.top, 2)

            NavigationLink {
                AboutView()
            } label: {
                AccountRow(title: "About the centre",
                           detail: Text("Hours, contact, help and policies"))
            }
            .buttonStyle(.plain)
            .padding(.top, 16)

            Button { confirmSignOut = true } label: {
                AccountRow(title: "Sign out", systemImage: "rectangle.portrait.and.arrow.right")
            }
            .buttonStyle(.plain)
            .padding(.top, 6)

            Button { deleteOpen = true } label: {
                AccountRow(title: "Delete my account", systemImage: "trash", titleColor: Theme.live)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
            .accessibilityHint("Explains what happens before anything is sent")
        }
    }

    /// "$75/mo · renews 14 Oct · Paid up", standing in bold.
    private func planDetail(_ m: MembershipSnapshot, today: CalendarDay) -> Text {
        let lead = m.planDetail(today: today)
        let standing = Text(m.standing)
            .fontWeight(.heavy)
            .foregroundColor(m.isPaidUp ? Theme.open : Theme.goldInk)
        return lead.isEmpty ? standing : Text(lead + " · ") + standing
    }
}

/// The navy card itself.
private struct MemberCardPanel: View {
    let membership: MembershipSnapshot
    let cardRequest: AppModel.CardRequest
    let canRequestNumber: Bool
    let qrSize: CGFloat
    let requestNumber: () -> Void
    /// The member number grows with the reader's text size.
    @ScaledMetric(relativeTo: .title2) var numberSize: CGFloat = 20.5

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    CapsLabel("Member", color: Theme.goldLit, tracking: 1.6)
                    Text(membership.name)
                        .font(Fonts.serif(22, relativeTo: .title2))
                        .foregroundStyle(Theme.onNavy)
                        .padding(.top, 5)
                    Text(membership.cardPlanLine)
                        .font(.caption)
                        .foregroundStyle(Theme.onNavySoft)
                        .padding(.top, 3)
                }
                Spacer(minLength: 0)
                MarkTile(size: 34, corner: 12)
            }
            .padding(.bottom, 20)

            if let code = membership.cardCode {
                QRCodeView(text: code)
                    .frame(maxWidth: qrSize)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement()
                    .accessibilityLabel("QR code of your member number, for the front-desk scanner")
                    .accessibilityAddTraits(.isImage)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 18)
            }

            CapsLabel("Member number", color: Color(hex: 0xA6B9C9), tracking: 1.6)
                .padding(.bottom, 5)
            numberText
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(Theme.onNavy)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 15)
                .overlay(alignment: .top) {
                    Rectangle().fill(Theme.gold.opacity(0.3)).frame(height: 1)
                }
                .accessibilityLabel("Member number \(membership.cardNumberText)")

            if let code = membership.cardCode {
                Code128View(text: code)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 7)
                    .frame(height: 74)
                    .background(Theme.cardCream, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement()
                    .accessibilityLabel("Barcode of your member number")
                    .accessibilityAddTraits(.isImage)
                    .padding(.top, 18)
            } else if canRequestNumber {
                Button(action: requestNumber) {
                    Text(requestLabel)
                }
                .buttonStyle(GoldButtonStyle(fill: Theme.gold, text: Theme.deep))
                .disabled(cardRequest == .working)
                .padding(.top, 16)
            }
        }
        .padding(20)
        .background(Theme.deep, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Theme.gold.opacity(0.16), lineWidth: 1)
        }
        .shadow(color: Color(hex: 0x0C2233).opacity(0.35), radius: 18, y: 14)
    }

    /// The number in the spaced number face; "No card yet" in plain text.
    private var numberText: Text {
        if membership.cardCode == nil {
            return Text(membership.cardNumberText).font(.body.weight(.semibold))
        }
        return Text(membership.cardNumberText).font(Fonts.mono(numberSize)).tracking(2.6)
    }

    private var requestLabel: String {
        switch cardRequest {
        case .idle: return "Get my card number"
        case .working: return "Getting your number…"
        case .failed: return "Could not get a number — try again or ask at the desk"
        }
    }
}

private extension Text {
    /// The small centred notes under the card.
    func hint() -> some View {
        self
            .font(.caption)
            .foregroundStyle(Theme.inkFaint)
            .multilineTextAlignment(.center)
            .lineSpacing(2)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.top, 10)
    }
}
