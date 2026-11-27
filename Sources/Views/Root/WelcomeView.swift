import SwiftUI

/// The first screen when nobody is signed in: sign in, become a member, or
/// look around first. Guests see the schedule, the news and the centre's
/// details without an account (App Store guideline 5.1.1).
struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @State private var signInOpen = false
    @State private var joinOpen = false
    @State private var createLoginOpen = false

    var body: some View {
        BrandBackdrop {
            VStack(spacing: 12) {
                Text("Your card, the centre's calendar and its news, in one place.")
                    .font(Fonts.serif(22, relativeTo: .title2))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)

                Button("Sign in") { signInOpen = true }
                    .buttonStyle(PrimaryButtonStyle(fill: Theme.splashButton, text: Theme.splashButtonText))

                Button("Become a member") { joinOpen = true }
                    .buttonStyle(SecondaryButtonStyle(color: .white))

                Button {
                    Task { await model.browseAsGuest() }
                } label: {
                    Text("Look around first")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.splashSoft)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityHint("See the schedule and the news without signing in")

                if model.features.selfLogin {
                    Button {
                        createLoginOpen = true
                    } label: {
                        Text("Already a member? Make your app login")
                            .font(.footnote.weight(.semibold))
                            .underline()
                            .foregroundStyle(Theme.splashSoft)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }

                PolicyLinksFooter()
                    .padding(.top, 8)
            }
        }
        .sheet(isPresented: $signInOpen) {
            SignInView()
                .environment(model)
        }
        .sheet(isPresented: $createLoginOpen) {
            CreateLoginView()
                .environment(model)
        }
        .fullScreenCover(isPresented: $joinOpen) {
            JoinView()
                .environment(model)
        }
    }
}
