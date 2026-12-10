import SwiftUI

/// The contact details the member can change themselves: the email and phone
/// on file, the address, and the emergency contact. (Plan, status, money and
/// card number stay with the desk; the server refuses those anyway.)
struct ContactDetailsView: View {
    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var original = ProfileRow()
    @State var draft = ProfileRow()
    @State var state: AppModel.LoadState = .idle
    @State var saving = false
    @State var message: String?

    var body: some View {
        Form {
            switch state {
            case .idle, .loading:
                HStack {
                    ProgressView()
                    Text("Loading your details…").foregroundStyle(Theme.inkSoft)
                }
            case .failed:
                Section {
                    Text("Your details could not be loaded.").font(.ui(.body, .semibold))
                    Button("Try again") { Task { await load() } }
                }
            case .loaded:
                Section {
                    TextField("Email", text: binding(\.email))
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Phone", text: binding(\.phone))
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)
                    TextField("Home address", text: binding(\.address), axis: .vertical)
                        .textContentType(.fullStreetAddress)
                } header: { SectionLabel {
                    Text("How the centre reaches you")
                } } footer: { SectionNote {
                    Text("This is the email the centre has on file. The email you sign in with stays the same; to change that, ask the front desk.")
                } }

                Section {
                    TextField("Name", text: binding(\.emergencyName))
                        .textContentType(.name)
                    TextField("Phone", text: binding(\.emergencyPhone))
                        .keyboardType(.phonePad)
                } header: { SectionLabel("Emergency contact") }

                if let message {
                    Section {
                        Text(message).foregroundStyle(message == Self.saved ? Theme.open : Theme.live)
                    }
                }
            }
        }
        .portalList()
        .keyboardDoneButton()
        .navigationTitle("Contact details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            if state == .loaded {
                ToolbarItem(placement: .confirmationAction) {
                    if saving {
                        ProgressView()
                    } else {
                        Button("Save") { Task { await save() } }
                            .disabled(draft == original)
                    }
                }
            }
        }
        .task { if state == .idle { await load() } }
    }

    private static let saved = "Saved."

    private func binding(_ key: WritableKeyPath<ProfileRow, String?>) -> Binding<String> {
        Binding(get: { draft[keyPath: key] ?? "" },
                set: { draft[keyPath: key] = $0; message = nil })
    }

    private func load() async {
        state = .loading
        do {
            original = try await model.profile()
            draft = original
            state = .loaded
        } catch {
            state = .failed
        }
    }

    private func save() async {
        let email = (draft.email ?? "").trimmingCharacters(in: .whitespaces)
        if !email.isEmpty && !SignupRules.emailLooksRight(email) {
            message = "Please check the email address."
            return
        }
        for (label, phone) in [("phone", draft.phone), ("emergency contact's phone", draft.emergencyPhone)] {
            let digits = SignupRules.digits(phone ?? "")
            if !digits.isEmpty && (digits.count < 7 || digits.count > 15) {
                message = "Please check the \(label)."
                return
            }
        }
        saving = true
        defer { saving = false }
        do {
            try await model.saveProfile(draft)
            original = draft
            message = Self.saved
        } catch {
            message = NetworkErrors.isOffline(error) ? ErrorText.offline : "Your details could not be saved. Please try again."
        }
    }
}

/// How the centre may contact the member (member_contact_prefs). Turning
/// texts on asks first, and the moment of agreement is recorded.
struct NotificationsView: View {
    @Environment(AppModel.self) var model
    @State var prefs = ContactPrefs()
    @State var state: AppModel.LoadState = .idle
    @State var saving = false
    @State var message: String?
    @State var askSMS = false

    var body: some View {
        Form {
            switch state {
            case .idle, .loading:
                HStack {
                    ProgressView()
                    Text("Loading…").foregroundStyle(Theme.inkSoft)
                }
            case .failed:
                Section {
                    Text("Your choices could not be loaded.").font(.ui(.body, .semibold))
                    Button("Try again") { Task { await load() } }
                }
            case .loaded:
                Section {
                    Toggle("Email about my membership", isOn: Binding(
                        get: { prefs.emailOK },
                        set: { value in Task { await update { $0.emailOK = value } } }))
                    Toggle("Text messages", isOn: Binding(
                        get: { prefs.smsOK },
                        set: { value in
                            if value {
                                askSMS = true
                                return
                            }
                            Task { await update { $0.smsOK = false } }
                        }))
                    Toggle("News, events and open days", isOn: Binding(
                        get: { prefs.marketingOK },
                        set: { value in Task { await update { $0.marketingOK = value } } }))
                } header: { SectionLabel {
                    Text("How the centre may contact you")
                } } footer: { SectionNote {
                    Text("Texts are about your membership and the centre (closures, reminders). Message and data rates may apply. You can turn them off here at any time. News and events are separate from messages about your membership.")
                } }
                if saving || message != nil {
                    Section {
                        if saving {
                            HStack { ProgressView(); Text("Saving…").foregroundStyle(Theme.inkSoft) }
                        } else if let message {
                            Text(message).foregroundStyle(message == Self.saved ? Theme.open : Theme.live)
                        }
                    }
                }
            }
        }
        .portalList()
        .navigationTitle("Messages from the centre")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .disabled(saving)
        .task { if state == .idle { await load() } }
        .confirmationDialog("Get text messages from the centre?", isPresented: $askSMS, titleVisibility: .visible) {
            Button("Yes, text me") { Task { await update { $0.smsOK = true } } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The centre will text the phone number it has on file about your membership and the centre. Message and data rates may apply.")
        }
    }

    private static let saved = "Saved."

    private func load() async {
        state = .loading
        do {
            prefs = try await model.contactPrefs()
            state = .loaded
        } catch {
            state = .failed
        }
    }

    private func update(_ change: (inout ContactPrefs) -> Void) async {
        var next = prefs
        change(&next)
        let before = prefs
        prefs = next
        saving = true
        defer { saving = false }
        do {
            try await model.saveContactPrefs(next)
            if next.smsOK && next.smsConsentAt == nil {
                prefs.smsConsentAt = ISO8601DateFormatter().string(from: Date())
            }
            message = Self.saved
        } catch {
            prefs = before
            message = NetworkErrors.isOffline(error) ? ErrorText.offline : "That could not be saved. Please try again."
        }
    }
}

/// A new password for the app login. The member stays signed in.
struct PasswordView: View {
    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var password = ""
    @State var confirm = ""
    @State var saving = false
    @State var message: String?
    @State var done = false

    var body: some View {
        Form {
            Section {
                SecureField("New password", text: $password)
                    .textContentType(.newPassword)
                SecureField("Type it again", text: $confirm)
                    .textContentType(.newPassword)
            } footer: { SectionNote {
                Text("At least 8 characters. You stay signed in on this phone; use the new password next time you sign in.")
            } }
            if let message {
                Section {
                    Text(message).foregroundStyle(done ? Theme.open : Theme.live)
                }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        if saving { ProgressView() } else { Text("Change password").font(.ui(.body, .semibold)) }
                        Spacer()
                    }
                }
                .disabled(saving || password.isEmpty)
            }
        }
        .portalList()
        .navigationTitle("Change password")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func save() async {
        guard password.count >= 8 else { message = "Use at least 8 characters."; done = false; return }
        guard password == confirm else { message = "The two passwords are not the same."; done = false; return }
        saving = true
        defer { saving = false }
        do {
            try await model.changePassword(password)
            password = ""
            confirm = ""
            done = true
            message = "Your password is changed."
        } catch {
            done = false
            if NetworkErrors.isOffline(error) {
                message = ErrorText.offline
            } else {
                message = ErrorText.readableMessage(error) ?? "The password could not be changed. Please try again."
            }
        }
    }
}
