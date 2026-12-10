import SwiftUI
import UIKit

/// The membership card, full screen, for the front-desk scanner: the screen
/// goes to full brightness and stays awake while it is open, then goes back.
/// Works with no signal from the copy saved on the phone.
struct CardScreen: View {
    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var savedBrightness: CGFloat?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let m = model.membership {
                        MemberCard(membership: m)
                        guidance(m)
                    } else {
                        Text("Your card could not be loaded.")
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .background(Theme.deep.ignoresSafeArea())
            .navigationTitle("My card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.deep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(.white)
                }
            }
        }
        // Light status-bar text on the navy card.
        .preferredColorScheme(.dark)
        .onAppear(perform: brighten)
        .onDisappear(perform: restore)
    }

    @ViewBuilder
    private func guidance(_ m: MembershipSnapshot) -> some View {
        if m.cardCode == nil {
            if model.showingSavedCard {
                Text("No card number yet. When you are back online you can get one here.")
                    .font(.ui(.subheadline))
                    .foregroundStyle(Theme.onNavySoft)
                    .multilineTextAlignment(.center)
            } else {
                Button {
                    Task { await model.requestCardNumber() }
                } label: {
                    switch model.cardRequest {
                    case .working: Text("Getting your number…")
                    case .failed: Text("Could not get a number. Try again, or ask at the desk")
                    case .idle: Text("Get my card number")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(fill: Theme.splashButton, text: Theme.splashButtonText))
                .disabled(model.cardRequest == .working)
            }
        } else {
            Label("Hold the screen face-down over the scanner, about a hand's width away.",
                  systemImage: "barcode.viewfinder")
                .font(.ui(.subheadline))
                .foregroundStyle(Theme.onNavy)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        if model.showingSavedCard {
            Label("No signal: this is your card from your last visit. It still scans.",
                  systemImage: "wifi.slash")
                .font(.ui(.footnote))
                .foregroundStyle(Theme.onNavySoft)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func screen() -> UIScreen? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.screen
    }

    private func brighten() {
        UIApplication.shared.isIdleTimerDisabled = true
        guard model.membership?.cardCode != nil, let screen = screen() else { return }
        if savedBrightness == nil { savedBrightness = screen.brightness }
        screen.brightness = 1.0
    }

    private func restore() {
        UIApplication.shared.isIdleTimerDisabled = false
        if let savedBrightness, let screen = screen() {
            screen.brightness = savedBrightness
        }
        savedBrightness = nil
    }
}

/// The card itself: name, plan, QR, number, barcode.
struct MemberCard: View {
    let membership: MembershipSnapshot
    /// The number grows with the reader's text size.
    @ScaledMetric(relativeTo: .title2) var numberSize: CGFloat = 22

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("MEMBER")
                        .font(.ui(.caption, .heavy))
                        .tracking(1.6)
                        .foregroundStyle(Theme.goldLit)
                    Text(membership.name)
                        .font(Fonts.display(24, relativeTo: .title2))
                        .foregroundStyle(Theme.onNavy)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(membership.cardPlanLine)
                        .font(.ui(.subheadline))
                        .foregroundStyle(Theme.onNavySoft)
                }
                Spacer(minLength: 8)
                MarkTile(size: 40)
            }

            if let code = membership.cardCode {
                QRCodeView(text: code)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 260)
                    .padding(14)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .frame(maxWidth: .infinity)
                    .accessibilityElement()
                    .accessibilityLabel("QR code of your member number, for the front-desk scanner")
                    .accessibilityAddTraits(.isImage)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("MEMBER NUMBER")
                    .font(.ui(.caption, .heavy))
                    .tracking(1.6)
                    .foregroundStyle(Color(hex: 0xA6B9C9))
                Text(membership.cardNumberText)
                    .font(membership.cardCode == nil ? Font.ui(.title3, .semibold) : Fonts.mono(numberSize))
                    .tracking(membership.cardCode == nil ? 0 : 2.6)
                    .foregroundStyle(Theme.onNavy)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel("Member number \(membership.cardNumberText)")
            }

            if let code = membership.cardCode {
                Code128View(text: code)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
                    .frame(height: 80)
                    .background(Theme.cardCream, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement()
                    .accessibilityLabel("Barcode of your member number")
                    .accessibilityAddTraits(.isImage)
            }

            HStack {
                StatusPill(text: membership.standing, tone: membership.isPaidUp ? .good : .warning)
                Spacer()
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Theme.deep)
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                }
        )
    }
}

/// The centre's tree mark as a small rounded tile.
struct MarkTile: View {
    var size: CGFloat = 30
    var corner: CGFloat = 9

    var body: some View {
        Image("Mark")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .accessibilityHidden(true)
    }
}
