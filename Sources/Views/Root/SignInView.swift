import SwiftUI
import UIKit

/// Email and password sign-in (Supabase Auth), as a sheet. Logins come from
/// the front desk; the sheet closes by itself once the member is in.
struct SignInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Email", text: $email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($focus, equals: .email)
                        .onSubmit { focus = .password }
                    SecureField("Password", text: $password)
                        .textContentType(.password)
                        .submitLabel(.go)
                        .focused($focus, equals: .password)
                        .onSubmit(submit)
                } footer: {
                    if let error = model.signInError {
                        Text(error)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.live)
                    }
                }

                Section {
                    Button(action: submit) {
                        HStack {
                            Spacer()
                            if model.isSigningIn {
                                ProgressView()
                                    .accessibilityLabel("Signing in")
                            } else {
                                Text("Sign in").font(.body.weight(.semibold))
                            }
                            Spacer()
                        }
                    }
                    .disabled(model.isSigningIn)
                } footer: {
                    Text("Your login comes from the front desk. Forgotten your password? Ask at the desk.")
                }
            }
            .navigationTitle("Sign in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                model.signInError = nil
                focus = .email
            }
            // VoiceOver reads a new error out loud; it would not notice it otherwise.
            .onChange(of: model.signInError) { _, error in
                if let error { UIAccessibility.post(notification: .announcement, argument: error) }
            }
            // Opened from a guest's Account tab, the tabs stay; close the sheet.
            .onChange(of: model.phase) { _, phase in
                if phase == .ready || phase == .notLinked { dismiss() }
            }
        }
        .tint(Theme.deep)
        .preferredColorScheme(.light)
    }

    private func submit() {
        focus = nil
        Task {
            await model.signIn(email: email, password: password)
            password = ""
        }
    }
}
