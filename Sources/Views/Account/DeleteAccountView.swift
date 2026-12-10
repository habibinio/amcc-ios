import SwiftUI
import UIKit

/// "Delete my account" (App Store guideline 5.1.1(v)): says plainly what
/// happens, then files the request with the centre through
/// request_account_deletion(). The centre finishes it within 30 days, as the
/// Privacy Policy promises, and keeps only what that policy says it keeps.
/// The phone signs out and forgets the saved card when the member presses Done.
///
/// If the request cannot be filed from the app (the server does not have the
/// function yet, or it failed), the screen offers an email to the centre with
/// the member's name and number filled in, and the centre's phone number.
struct DeleteAccountView: View {
    /// Nil for a login that is not linked to a membership: that login is an
    /// account too, and can be deleted the same way.
    let membership: MembershipSnapshot?

    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var confirming = false
    @State var page: OpenPage?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch model.deletion {
                    case .sent(let day, let already):
                        sent(day: day, already: already)
                    default:
                        explanation
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Theme.card)
            .navigationTitle("Delete my account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isSent {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                            .disabled(model.deletion == .working)
                    }
                }
            }
        }
        .tint(Theme.action)
        .interactiveDismissDisabled(isSent || model.deletion == .working)
        .confirmationDialog("Delete your AMCC account?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Delete my account", role: .destructive) {
                Task { await model.requestAccountDeletion() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The centre will delete your login and your membership record. This phone will sign out.")
        }
        .webPageSheet($page)
        .onAppear { model.resetDeletionIfNotSent() }
    }

    private var isSent: Bool {
        if case .sent = model.deletion { return true }
        return false
    }

    // MARK: - Before

    @ViewBuilder
    private var explanation: some View {
        Text("This asks the centre to delete your AMCC account: your app login and the membership record linked to it.")
            .font(.ui(.body))
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)

        DeleteHeading("What happens")
        VStack(alignment: .leading, spacing: 10) {
            DeleteBullet("The centre deletes your login and your membership record within 30 days, and tells you when it is done.")
            DeleteBullet("Some records are kept for the time the Privacy Policy sets out, even after a deletion request: billing history, signed forms such as waivers, and incident records. The centre will tell you which.")
            DeleteBullet("This phone signs out and removes your saved card straight away.")
            DeleteBullet("It does not cancel a membership or any payments. To cancel those, talk to the front desk.")
        }

        Button {
            page = OpenPage(.privacy)
        } label: {
            Text("Read the Privacy Policy")
                .font(.ui(.subheadline, .semibold))
                .underline()
                .foregroundStyle(Theme.action)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isLink)
        .padding(.top, 10)

        problem

        Button(role: .destructive) {
            confirming = true
        } label: {
            if model.deletion == .working {
                ProgressView()
                    .tint(.white)
                    .accessibilityLabel("Sending your request")
            } else {
                Text("Delete my account")
            }
        }
        .buttonStyle(DangerButtonStyle())
        .disabled(model.deletion == .working)
        .accessibilityIdentifier("delete-account-send")
        .padding(.top, 18)
    }

    /// What went wrong last time, and the other ways to ask.
    @ViewBuilder
    private var problem: some View {
        switch model.deletion {
        case .offline:
            ProblemNote(text: ErrorText.offline)
        case .failed(let emailOnly):
            ProblemNote(text: emailOnly
                   ? "The app cannot send this request yet. Email or call the centre instead and they will delete your account."
                   : "The request did not go through. Try again, or email or call the centre.")
            VStack(spacing: 8) {
                if let mail = MailLink.deletionRequest(name: membership?.name,
                                                       cardNumber: CardNumber.display(membership?.cardCode)) {
                    Link(destination: mail) {
                        LinkRow(title: "Email the centre", detail: Centre.email, systemImage: "envelope")
                            .padding(14)
                            .background(Color(.secondarySystemBackground),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Link(destination: Centre.phoneURL) {
                    LinkRow(title: "Call the centre", detail: Centre.phone, systemImage: "phone")
                        .padding(14)
                        .background(Color(.secondarySystemBackground),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 10)
        default:
            EmptyView()
        }
    }

    // MARK: - After

    @ViewBuilder
    private func sent(day: CalendarDay?, already: Bool) -> some View {
        let today = CentreClock(date: AppClock.now()).today
        let when = day.map { DateText.shortDay($0, today: today) }

        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 44))
            .foregroundStyle(Theme.open)
            .accessibilityHidden(true)
            .padding(.top, 8)

        Text(already ? "You have already asked" : "Request sent")
            .font(.ui(.title2, .bold))
            .tracking(-0.3)
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 12)

        Text(sentText(when: when, already: already))
            .font(.ui(.body))
            .foregroundStyle(Theme.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)

        Text("Changed your mind? Contact the centre before then: \(Centre.phone) or \(Centre.email).")
            .font(.ui(.subheadline))
            .foregroundStyle(Theme.inkFaint)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 12)

        Button("Done") {
            Task { await model.finishDeletion() }
        }
        .buttonStyle(NavyButtonStyle())
        .padding(.top, 24)
        .accessibilityHint("Signs out of AMCC on this phone")
    }

    private func sentText(when: String?, already: Bool) -> String {
        let asked = when.map { " on \($0)" } ?? ""
        if already {
            return "You asked\(asked) for your account to be deleted. The centre will finish within 30 days of that day and tell you when it is done. Press Done to sign out of this phone."
        }
        return "The centre received your request\(asked). It will delete your account within 30 days and tell you when it is done. Press Done to sign out of this phone."
    }
}

/// A bold small heading inside the delete screen.
private struct DeleteHeading: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.ui(.footnote, .bold))
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 22)
            .padding(.bottom, 10)
    }
}

private struct DeleteBullet: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("•")
                .foregroundStyle(Theme.goldInk)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.ui(.subheadline))
    }
}

/// The red-edged line that says what went wrong.
private struct ProblemNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.ui(.subheadline))
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.liveWash, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.live.opacity(0.5), lineWidth: 1)
            }
            .padding(.top, 14)
            .accessibilityElement(children: .combine)
    }
}
