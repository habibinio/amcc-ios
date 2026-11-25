import SwiftUI

/// Email and password sign-in (Supabase Auth), on the brand screen.
/// There is no sign-up here: the front desk creates and links accounts.
struct SignInView: View {
    @Environment(AppModel.self) private var model
    @State private var email = ""
    @State private var password = ""
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        BrandBackdrop {
            VStack(spacing: 10) {
                TextField("Email", text: $email,
                          prompt: Text("Email").foregroundColor(Theme.inkFaint))
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .focused($focus, equals: .email)
                    .onSubmit { focus = .password }
                    .modifier(SplashField())

                SecureField("Password", text: $password,
                            prompt: Text("Password").foregroundColor(Theme.inkFaint))
                    .textContentType(.password)
                    .submitLabel(.go)
                    .focused($focus, equals: .password)
                    .onSubmit(submit)
                    .modifier(SplashField())

                if let error = model.signInError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(Theme.splashError)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }

                Button(action: submit) {
                    if model.isSigningIn {
                        ProgressView().tint(Theme.splashButtonText)
                            .accessibilityLabel("Signing in")
                    } else {
                        Text("Sign in")
                    }
                }
                .buttonStyle(GoldButtonStyle())
                .disabled(model.isSigningIn)
            }
        }
    }

    private func submit() {
        focus = nil
        Task {
            await model.signIn(email: email, password: password)
            password = ""
        }
    }
}

/// A white field on the navy splash, dark text whatever the color scheme.
private struct SplashField: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.body)
            .foregroundStyle(Theme.ink)
            .tint(Theme.deep)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

/// Signed in, but the account has no `members` row linked to it yet.
struct NotLinkedView: View {
    @Environment(AppModel.self) private var model
    @State private var checking = false

    var body: some View {
        BrandBackdrop {
            VStack(spacing: 10) {
                Text("You're signed in, but this account isn't linked to a membership yet. Please ask the front desk to link it.")
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 4)

                Button("Sign out") {
                    Task { await model.signOut() }
                }
                .buttonStyle(GoldButtonStyle())

                Button {
                    checking = true
                    Task {
                        await model.refresh()
                        checking = false
                    }
                } label: {
                    Text(checking ? "Checking…" : "Check again")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.splashSoft)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                }
                .disabled(checking)
            }
        }
    }
}
