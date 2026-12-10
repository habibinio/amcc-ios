import SwiftUI
import UIKit

/// Signed in, but the login has no membership record linked to it yet.
/// Normally the front desk links it. When the centre switches members' own
/// logins on, the member can link it here with their card number and date of
/// birth (the email on file must match the login's).
struct NotLinkedView: View {
    @Environment(AppModel.self) private var model
    @State private var checking = false
    @State private var deleteOpen = false
    @State private var linkOpen = false

    var body: some View {
        BrandBackdrop {
            VStack(spacing: 12) {
                Text("You're signed in, but this login isn't linked to a membership yet.")
                    .font(.ui(.headline))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(model.features.selfLogin
                     ? "Link it yourself with your member number, or ask the front desk."
                     : "Please ask the front desk to link it. Then tap Check again.")
                    .font(.ui(.subheadline))
                    .foregroundStyle(Theme.splashSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)

                if model.features.selfLogin {
                    Button("Link my membership") { linkOpen = true }
                        .buttonStyle(PrimaryButtonStyle(fill: Theme.splashButton, text: Theme.splashButtonText))
                }

                Button {
                    checking = true
                    Task {
                        await model.refresh()
                        checking = false
                    }
                } label: {
                    Text(checking ? "Checking…" : "Check again")
                }
                .buttonStyle(SecondaryButtonStyle(color: .white))
                .disabled(checking)

                Button("Sign out") {
                    Task { await model.signOut() }
                }
                .buttonStyle(SecondaryButtonStyle(color: .white))

                Button {
                    deleteOpen = true
                } label: {
                    Text("Delete this login")
                        .font(.ui(.footnote, .semibold))
                        .underline()
                        .foregroundStyle(Theme.splashSoft)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }

                PolicyLinksFooter()
            }
        }
        .sheet(isPresented: $deleteOpen) {
            DeleteAccountView(membership: nil)
                .environment(model)
        }
        .sheet(isPresented: $linkOpen) {
            LinkMembershipView()
                .environment(model)
        }
    }
}

/// Signed in, but the membership did not load and no card is saved on the
/// phone (a first launch with no signal, or the server had a problem).
/// The member is not sent back to the sign-in form: the login is fine.
struct LoadFailedView: View {
    let message: String
    @Environment(AppModel.self) var model

    var body: some View {
        BrandBackdrop {
            VStack(spacing: 12) {
                Text(message)
                    .font(.ui(.headline))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)

                Button {
                    Task { await model.retry() }
                } label: {
                    if model.isRetrying {
                        ProgressView().tint(Theme.splashButtonText)
                            .accessibilityLabel("Trying again")
                    } else {
                        Text("Try again")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(fill: Theme.splashButton, text: Theme.splashButtonText))
                .disabled(model.isRetrying)

                Button("Sign out") {
                    Task { await model.signOut() }
                }
                .buttonStyle(SecondaryButtonStyle(color: .white))

                PolicyLinksFooter()
                    .padding(.top, 8)
            }
        }
        .onAppear { UIAccessibility.post(notification: .announcement, argument: message) }
    }
}
