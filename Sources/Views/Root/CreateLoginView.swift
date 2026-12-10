import SwiftUI

/// "Make your app login" for an existing member: email and password. Shown
/// only when the centre switches members' own logins on (app_features()),
/// because a new login needs the confirmation email to work. After the email
/// is confirmed, the member signs in and links their record (LinkMembershipView).
struct CreateLoginView: View {
    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var email = ""
    @State var password = ""
    @State var confirm = ""
    @State var working = false
    @State var error: String?
    @State var checkEmail = false

    var body: some View {
        NavigationStack {
            Form {
                if checkEmail {
                    Section {
                        Label("Check your email", systemImage: "envelope.badge")
                            .font(.ui(.headline))
                        Text("We sent a link to \(email). Open it on this phone to confirm, then sign in with your new password and link your membership.")
                    }
                    Section {
                        Button("Done") { dismiss() }
                    }
                } else {
                    Section {
                        TextField("Email", text: $email)
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("New password", text: $password)
                            .textContentType(.newPassword)
                        SecureField("Type it again", text: $confirm)
                            .textContentType(.newPassword)
                    } header: { SectionLabel {
                        Text("Your login")
                    } } footer: { SectionNote {
                        Text("Use the email the centre has on file for you, so your membership can be linked. At least 8 characters for the password.")
                    } }

                    if let error {
                        Section {
                            Text(error).foregroundStyle(Theme.live)
                        }
                    }

                    Section {
                        Button {
                            Task { await create() }
                        } label: {
                            HStack {
                                Spacer()
                                if working { ProgressView() } else { Text("Make my login").font(.ui(.body, .semibold)) }
                                Spacer()
                            }
                        }
                        .disabled(working)
                    }
                }
            }
            .portalList()
            .keyboardDoneButton()
            .navigationTitle("Make your app login")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .tint(Theme.action)
        .preferredColorScheme(.light)
    }

    private func create() async {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SignupRules.emailLooksRight(address) else { error = "Please check the email address."; return }
        guard password.count >= 8 else { error = "Use at least 8 characters for the password."; return }
        guard password == confirm else { error = "The two passwords are not the same."; return }
        error = nil
        working = true
        defer { working = false }
        do {
            let signedIn = try await model.createLogin(email: address, password: password)
            if signedIn { dismiss() } else { checkEmail = true }
        } catch {
            if NetworkErrors.isOffline(error) {
                self.error = ErrorText.offline
            } else if (error as? ServiceError) == .notOnServer {
                self.error = "Making your own login is not open yet. Please ask the front desk."
            } else {
                self.error = ErrorText.readableMessage(error) ?? "That did not work. Please try again."
            }
        }
    }
}

/// Links a signed-in login to the member's record: member number + date of
/// birth, and the email on file must match the login (claim_my_membership()).
struct LinkMembershipView: View {
    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var number = ""
    @State var dob = Calendar.current.date(byAdding: .year, value: -30, to: Date()) ?? Date()
    @State var working = false
    @State var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Member number", text: $number)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                    DatePicker("Date of birth", selection: $dob, in: ...Date(), displayedComponents: .date)
                } footer: { SectionNote {
                    Text("Your member number is on your card or fob. The email you signed in with has to be the one the centre has on file.")
                } }
                if let error {
                    Section { Text(error).foregroundStyle(Theme.live) }
                }
                Section {
                    Button {
                        Task { await link() }
                    } label: {
                        HStack {
                            Spacer()
                            if working { ProgressView() } else { Text("Link my membership").font(.ui(.body, .semibold)) }
                            Spacer()
                        }
                    }
                    .disabled(working)
                }
            }
            .portalList()
            .keyboardDoneButton()
            .navigationTitle("Link my membership")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .tint(Theme.action)
        .preferredColorScheme(.light)
    }

    private func link() async {
        let digits = SignupRules.digits(number)
        guard digits.count >= 4 else { error = "Type the number on your card."; return }
        error = nil
        working = true
        defer { working = false }
        do {
            try await model.claimMembership(cardNumber: digits, dob: CalendarDay(dob, calendar: Calendar.current))
            dismiss()
        } catch {
            if NetworkErrors.isOffline(error) {
                self.error = ErrorText.offline
            } else if (error as? ServiceError) == .notOnServer {
                self.error = "Linking your own membership is not open yet. Please ask the front desk."
            } else {
                self.error = ErrorText.readableMessage(error) ?? "Those details did not match. Please check them, or ask the front desk."
            }
        }
    }
}
