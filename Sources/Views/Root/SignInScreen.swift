import SwiftUI
import UIKit

/// The sign-in screen, the same screen as the staff portal's and the desk
/// assistant's sign-in (their colours, their words): the logo navy panel with
/// the centre's logo and "Your community, all in one place.", then one white
/// card with "Sign in", the email and password fields (Show password),
/// "Forgot password?" and the navy Sign in button; then Become a member and
/// Look around first, help, and the policies underneath.
///
/// `.page` is the first screen when nobody is signed in. `.sheet` is the same
/// screen opened from a guest's Home or Account, with Cancel at the top.
struct SignInScreen: View {
    enum Presentation { case page, sheet }

    let presentation: Presentation

    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var email = ""
    @State var password = ""
    @FocusState var focus: AuthFieldKind?
    @State var forgotOpen = false
    @State var joinOpen = false
    @State var createLoginOpen = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(spacing: 0) {
                    card
                        .padding(.top, -28)
                    AuthFooter()
                        .padding(.top, 16)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
                .frame(maxWidth: 520)
            }
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        // The clock and battery are white on this page: keep a strip of the
        // logo navy behind them, so the white card never scrolls under them.
        .safeAreaInset(edge: .top, spacing: 0) {
            if presentation == .page {
                Color.clear
                    .frame(height: 0)
                    .background(Portal.brand, ignoresSafeAreaEdges: .top)
            }
        }
        .background(Portal.bg.ignoresSafeArea())
        .onAppear { model.signInError = nil }
        // VoiceOver reads a new error out loud; it would not notice it otherwise.
        .onChange(of: model.signInError) { _, error in
            if let error { UIAccessibility.post(notification: .announcement, argument: error) }
        }
        // Opened from a guest's Home or Account: close once the person is in.
        .onChange(of: model.phase) { _, phase in
            if presentation == .sheet, phase == .ready || phase == .notLinked { dismiss() }
        }
        .interactiveDismissDisabled(model.isSigningIn)
        .sheet(isPresented: $forgotOpen) {
            ForgotPasswordView(email: email)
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

    // MARK: - The navy panel

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Image("Lockup")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 168)
                    .foregroundStyle(.white)
                    .accessibilityLabel("AMCC, \(Centre.name)")
                Spacer(minLength: 0)
                if presentation == .sheet {
                    Button {
                        dismiss()
                    } label: {
                        Text("Cancel")
                            .font(.ui(.body, .semibold))
                            .foregroundStyle(.white)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isSigningIn)
                }
            }
            Text("Your community, all in one place.")
                .font(Fonts.display(30, relativeTo: .largeTitle))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 26)
            Text("Your card, the centre's calendar and its news. Sign in, or join the centre.")
                .font(.ui(.subheadline))
                .foregroundStyle(Portal.onBrandSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
        .frame(maxWidth: 488, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, presentation == .sheet ? 20 : 10)
        .padding(.bottom, 56)
        .frame(maxWidth: .infinity)
        .background {
            // Reaches up under the status bar and past a pull-down.
            Portal.brand.padding(.top, -1000)
        }
    }

    // MARK: - The card

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Sign in")
                .font(.ui(.title, .semibold))
                .foregroundStyle(Portal.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Welcome back — enter your details to continue.")
                .font(.ui(.subheadline))
                .foregroundStyle(Portal.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            if let error = model.signInError {
                AuthErrorBanner(text: error)
                    .padding(.top, 18)
            }

            AuthField(label: "Email address", systemImage: "envelope", prompt: "you@example.com",
                      text: $email, kind: .email, focus: $focus,
                      contentType: .username, keyboard: .emailAddress, submitLabel: .next) {
                focus = .password
            }
            .padding(.top, 22)

            AuthField(label: "Password", systemImage: "lock", prompt: "Enter your password",
                      text: $password, kind: .password, focus: $focus,
                      contentType: .password, secure: true, submitLabel: .go) {
                submit()
            }
            .padding(.top, 16)

            HStack {
                Spacer(minLength: 0)
                Button {
                    focus = nil
                    forgotOpen = true
                } label: {
                    Text("Forgot password?")
                        .font(.ui(.subheadline, .semibold))
                        .foregroundStyle(Portal.navy)
                        .padding(.leading, 16)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)

            Button(action: submit) {
                HStack(spacing: 8) {
                    if model.isSigningIn {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "arrow.right.to.line")
                            .accessibilityHidden(true)
                    }
                    Text("Sign in")
                }
            }
            .buttonStyle(PortalButtonStyle())
            .disabled(model.isSigningIn)
            .accessibilityLabel(model.isSigningIn ? "Signing in" : "Sign in")
            .padding(.top, 6)

            AuthOrDivider()
                .padding(.vertical, 18)

            Button {
                focus = nil
                joinOpen = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.badge.plus")
                        .accessibilityHidden(true)
                    Text("Become a member")
                }
            }
            .buttonStyle(PortalOutlineButtonStyle())
            .accessibilityLabel("Become a member")
            .accessibilityHint("Join the centre online, then finish at the front desk")

            Text("New to AMCC? Join online in about five minutes, then bring photo ID to the front desk.")
                .font(.ui(.footnote))
                .foregroundStyle(Portal.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)

            if presentation == .page {
                Button {
                    focus = nil
                    Task { await model.browseAsGuest() }
                } label: {
                    Text("Look around first")
                        .font(.ui(.body, .semibold))
                        .foregroundStyle(Portal.navy)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("See the schedule and the news without signing in")
                .padding(.top, 8)
            }

            if model.features.selfLogin {
                Button {
                    focus = nil
                    createLoginOpen = true
                } label: {
                    Text("Already a member? Make your app login")
                        .font(.ui(.subheadline, .semibold))
                        .foregroundStyle(Portal.navy)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Rectangle()
                .fill(Portal.borderLight)
                .frame(height: 1)
                .padding(.top, 14)
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                Text("Need help? Call the centre, or ask at the front desk.")
                    .font(.ui(.footnote))
                    .foregroundStyle(Portal.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Link(destination: Centre.phoneURL) {
                    Text(Centre.phone)
                        .font(.ui(.footnote, .semibold))
                        .foregroundStyle(Portal.navy)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Call the centre, \(Centre.phone)")
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
        }
        .padding(.horizontal, 22)
        .padding(.top, 26)
        .padding(.bottom, 10)
        .background {
            // The shadow belongs to the card's shape only: on the whole card
            // it would also smudge under every line of text.
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Portal.card)
                .shadow(color: Portal.ink.opacity(0.10), radius: 24, x: 0, y: 12)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Portal.border)
        }
        // The card is light whatever the navy screen around it asks for.
        .environment(\.colorScheme, .light)
    }

    private func submit() {
        focus = nil
        Task {
            await model.signIn(email: email, password: password)
            password = ""
        }
    }
}

// MARK: - Forgot password

/// "Reset your password", as on the portal: the email on the account, then
/// "Reset link sent". The link opens the portal, where the new password is
/// chosen; the member then signs in here with it.
struct ForgotPasswordView: View {
    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var email: String
    @State var sentTo: String?
    @State var working = false
    @State var error: String?
    @FocusState var focus: AuthFieldKind?

    /// Starts with the address already typed on the sign-in card, if it looks right.
    init(email: String) {
        let typed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        _email = State(initialValue: SignupRules.emailLooksRight(typed) ? typed : "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if let sentTo {
                        sent(sentTo)
                    } else {
                        form
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Portal.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Portal.border)
                }
                .padding(16)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .background(Portal.bg.ignoresSafeArea())
            .navigationTitle("Forgot password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(sentTo == nil ? "Cancel" : "Close") { dismiss() }
                        .disabled(working)
                }
            }
            .onChange(of: error) { _, error in
                if let error { UIAccessibility.post(notification: .announcement, argument: error) }
            }
        }
        .tint(Portal.navy)
        .preferredColorScheme(.light)
        .interactiveDismissDisabled(working)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Reset your password")
                .font(.ui(.title2, .semibold))
                .foregroundStyle(Portal.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Enter the email address on your account and we'll send you a link to reset your password.")
                .font(.ui(.subheadline))
                .foregroundStyle(Portal.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            if let error {
                AuthErrorBanner(text: error)
                    .padding(.top, 18)
            }

            AuthField(label: "Email address", systemImage: "envelope", prompt: "you@example.com",
                      text: $email, kind: .resetEmail, focus: $focus,
                      contentType: .emailAddress, keyboard: .emailAddress, submitLabel: .send) {
                Task { await send() }
            }
            .padding(.top, 22)

            Button {
                Task { await send() }
            } label: {
                HStack(spacing: 8) {
                    if working {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "paperplane")
                            .accessibilityHidden(true)
                    }
                    Text("Send reset link")
                }
            }
            .buttonStyle(PortalButtonStyle())
            .disabled(working)
            .accessibilityLabel(working ? "Sending" : "Send reset link")
            .padding(.top, 20)

            Text("The link opens the AMCC website, where you choose a new password. Then come back here and sign in with it. No email on your account? Ask at the front desk.")
                .font(.ui(.footnote))
                .foregroundStyle(Portal.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
        }
    }

    private func sent(_ address: String) -> some View {
        VStack(spacing: 0) {
            Image(systemName: "envelope.badge")
                .font(.ui(.title))
                .foregroundStyle(Portal.green)
                .frame(width: 64, height: 64)
                .background(Portal.greenBg, in: Circle())
                .accessibilityHidden(true)
            Text("Reset link sent")
                .font(.ui(.title2, .semibold))
                .foregroundStyle(Portal.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 18)
            Text("If an account exists for \(address), a password reset email is on its way. Open the link, choose a new password on the AMCC website, then come back here and sign in with it.")
                .font(.ui(.subheadline))
                .foregroundStyle(Portal.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            Text("Nothing in your inbox? Check your spam or junk folder, or ask at the front desk.")
                .font(.ui(.subheadline))
                .foregroundStyle(Portal.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            Button("Back to sign in") { dismiss() }
                .buttonStyle(PortalButtonStyle())
                .padding(.top, 22)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func send() async {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SignupRules.emailLooksRight(address) else {
            error = ErrorText.resetEmail
            return
        }
        guard !working else { return }
        focus = nil
        error = nil
        working = true
        defer { working = false }
        do {
            try await model.sendPasswordReset(email: address)
            sentTo = address
        } catch {
            self.error = ErrorText.passwordReset(error)
        }
    }
}

// MARK: - The pieces, in the portal's look

enum AuthFieldKind: Hashable {
    case email, password, resetEmail

    /// For the screen tour; VoiceOver reads the field's label instead.
    var identifier: String {
        switch self {
        case .email: return "signin-email"
        case .password: return "signin-password"
        case .resetEmail: return "reset-email"
        }
    }
}

/// A labelled field with an icon at the left, as on the portal: the border
/// turns navy with a soft ring while it has the cursor. A password field has
/// Show password / Hide password at the right.
struct AuthField: View {
    let label: String
    let systemImage: String
    let prompt: String
    @Binding var text: String
    let kind: AuthFieldKind
    let focus: FocusState<AuthFieldKind?>.Binding
    var contentType: UITextContentType?
    var keyboard: UIKeyboardType = .default
    var secure = false
    var submitLabel: SubmitLabel = .next
    var onSubmit: () -> Void = {}

    @State var revealed = false
    /// The icon's column and the eye button grow with the reader's text size.
    @ScaledMetric(relativeTo: .body) var iconWidth: CGFloat = 22
    @ScaledMetric(relativeTo: .body) var eyeSize: CGFloat = 44

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let focused = focus.wrappedValue == kind
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.ui(.subheadline, .medium))
                .foregroundStyle(Portal.text)
                .accessibilityHidden(true)
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.ui(.body))
                    .foregroundStyle(focused ? Portal.navy : Portal.light)
                    .frame(width: iconWidth)
                    .accessibilityHidden(true)
                input
                if secure {
                    Button {
                        revealed.toggle()
                        focus.wrappedValue = kind
                    } label: {
                        Image(systemName: revealed ? "eye.slash" : "eye")
                            .font(.ui(.body))
                            .foregroundStyle(Portal.light)
                            .frame(width: max(44, eyeSize), height: max(44, eyeSize))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(revealed ? "Hide password" : "Show password")
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, secure ? 4 : 14)
            .frame(minHeight: 52)
            .background(Portal.card, in: shape)
            .overlay {
                shape.strokeBorder(focused ? Portal.navy : Portal.border, lineWidth: focused ? 1.5 : 1)
            }
            .background {
                shape.stroke(Portal.navy.opacity(0.18), lineWidth: 6)
                    .opacity(focused ? 1 : 0)
            }
        }
    }

    @ViewBuilder
    private var input: some View {
        Group {
            if secure && !revealed {
                SecureField(label, text: $text, prompt: Text(prompt).foregroundColor(Portal.light))
            } else {
                TextField(label, text: $text, prompt: Text(prompt).foregroundColor(Portal.light))
            }
        }
        .font(.ui(.body))
        .foregroundStyle(Portal.ink)
        .tint(Portal.navy)
        .textContentType(contentType)
        .keyboardType(keyboard)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .submitLabel(submitLabel)
        .focused(focus, equals: kind)
        .onSubmit(onSubmit)
        // With a prompt, the field's own title is not read out: say it here,
        // or VoiceOver announces an unnamed text field.
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(kind.identifier)
        .frame(maxWidth: .infinity, minHeight: 44)
    }
}

/// The portal's red message box above a form.
struct AuthErrorBanner: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.circle")
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.ui(.subheadline, .medium))
        .foregroundStyle(Portal.red)
        .padding(.vertical, 10)
        .padding(.horizontal, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Portal.redBg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// "—— or ——".
struct AuthOrDivider: View {
    var body: some View {
        HStack(spacing: 12) {
            Rectangle().fill(Portal.border).frame(height: 1)
            Text("or")
                .font(.ui(.footnote, .medium))
                .foregroundStyle(Portal.light)
            Rectangle().fill(Portal.border).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}

/// The portal's navy button.
struct PortalButtonStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        PortalButtonBody(configuration: configuration)
    }

    private struct PortalButtonBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) var isEnabled

        var body: some View {
            configuration.label
                .font(.ui(.body, .semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 24)
                .padding(.vertical, 13)
                .padding(.horizontal, 16)
                .background(configuration.isPressed ? Portal.navyPressed : Portal.navy,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .opacity(isEnabled ? 1 : 0.6)
        }
    }
}

/// The portal's white button with a thin border.
struct PortalOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .font(.ui(.body, .semibold))
            .foregroundStyle(Portal.navy)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 24)
            .padding(.vertical, 13)
            .padding(.horizontal, 16)
            .background(configuration.isPressed ? Portal.surface2 : Portal.card,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Portal.border)
            }
            .contentShape(Rectangle())
    }
}

/// Under the sign-in card, as under the portal's: the policies, then the
/// copyright and the app's version.
struct AuthFooter: View {
    @State var page: OpenPage?

    var body: some View {
        VStack(spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { links }
                VStack(spacing: 0) { links }
            }
            Text(verbatim: "© \(Self.year) \(Centre.name)")
                .font(.ui(.caption))
                .foregroundStyle(Portal.muted)
                .multilineTextAlignment(.center)
            Text(AppVersion.line)
                .font(.ui(.caption))
                .foregroundStyle(Portal.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .webPageSheet($page)
    }

    @ViewBuilder
    private var links: some View {
        link(.terms, short: "Terms")
        link(.privacy, short: "Privacy")
        link(.help, short: "Help")
        link(.contact, short: "Contact")
    }

    private func link(_ target: WebPage, short: String) -> some View {
        Button {
            page = OpenPage(target)
        } label: {
            Text(short)
                .font(.ui(.footnote))
                .foregroundStyle(Portal.muted)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(target.title)
        .accessibilityAddTraits(.isLink)
        .accessibilityHint("Opens the centre's \(target.title) page")
    }

    private static var year: String {
        String(Calendar(identifier: .gregorian).component(.year, from: Date()))
    }
}
