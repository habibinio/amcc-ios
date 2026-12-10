import SwiftUI

/// Account: the member, their membership and household, their visits, the
/// settings they can change themselves, the centre's details and policies,
/// signing out, and deleting the account (last, on its own).
/// A guest gets Sign in / Become a member and the centre's details.
struct AccountView: View {
    @Environment(AppModel.self) var model
    @Environment(\.showCard) var showCard
    @State var page: OpenPage?
    @State var signInOpen = false
    @State var joinOpen = false
    @State var createLoginOpen = false
    @State var confirmSignOut = false
    @State var deleteOpen = false

    var body: some View {
        NavigationStack {
            List {
                if let m = model.membership, model.isMember {
                    memberSections(m)
                } else {
                    guestSections
                }
                centreSection
                if model.isMember {
                    Section {
                        Button("Sign out") { confirmSignOut = true }
                    }
                    Section {
                        Button(role: .destructive) {
                            deleteOpen = true
                        } label: {
                            Text("Delete my account")
                        }
                    } footer: { SectionNote {
                        Text("Asks the centre to delete your login and membership record. You'll see what happens before anything is sent.")
                    } }
                }
                Section {
                } footer: { SectionNote {
                    Text(AppVersion.line)
                        .frame(maxWidth: .infinity)
                } }
            }
            .portalList()
            .listStyle(.insetGrouped)
            .navigationTitle("Account")
            .navigationDestination(for: AccountLink.self) { link in
                switch link {
                case .membership: MembershipView()
                case .household: HouseholdView()
                case .visits: VisitsView()
                case .contact: ContactDetailsView()
                case .notifications: NotificationsView()
                case .password: PasswordView()
                case .about: AboutView()
                }
            }
            .toolbar {
                if model.isMember {
                    ToolbarItem(placement: .topBarTrailing) { CardToolbarButton() }
                }
            }
            .refreshable { await model.refresh() }
        }
        .webPageSheet($page)
        .sheet(isPresented: $signInOpen) { SignInView().environment(model) }
        .sheet(isPresented: $createLoginOpen) { CreateLoginView().environment(model) }
        .sheet(isPresented: $deleteOpen) {
            DeleteAccountView(membership: model.membership).environment(model)
        }
        .fullScreenCover(isPresented: $joinOpen) { JoinView().environment(model) }
        .confirmationDialog("Sign out of AMCC on this phone?", isPresented: $confirmSignOut,
                            titleVisibility: .visible) {
            Button("Sign out", role: .destructive) {
                Task { await model.signOut() }
            }
        } message: {
            Text("Your saved card is removed from this phone too.")
        }
    }

    // MARK: - A member

    @ViewBuilder
    private func memberSections(_ m: MembershipSnapshot) -> some View {
        Section {
            HStack(spacing: 14) {
                Text(String(m.name.prefix(1)))
                    .font(.ui(.title2, .bold))
                    .foregroundStyle(Theme.goldLit)
                    .frame(width: 52, height: 52)
                    .background(Theme.deep, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(m.name)
                        .font(.ui(.headline))
                    Text(m.cardCode == nil ? "No card number yet" : "Member \(m.cardNumberText)")
                        .font(.ui(.subheadline).monospacedDigit())
                        .foregroundStyle(Theme.inkSoft)
                    StatusPill(text: m.standing, tone: m.isPaidUp ? .good : .warning)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)

            Button {
                showCard()
            } label: {
                Label("Show my card", systemImage: "qrcode")
            }
        }

        Section {
            NavigationLink(value: AccountLink.membership) {
                LabeledContent("Plan and payments", value: m.plan?.shortName ?? "")
            }
            if m.knowsHousehold {
                NavigationLink(value: AccountLink.household) {
                    LabeledContent("Household", value: m.householdCountText ?? "")
                }
            }
            NavigationLink(value: AccountLink.visits) {
                Text("Your visits")
            }
        } header: { SectionLabel("Membership") }

        Section {
            NavigationLink(value: AccountLink.contact) { Text("Contact details") }
            NavigationLink(value: AccountLink.notifications) { Text("Messages from the centre") }
            NavigationLink(value: AccountLink.password) { Text("Change password") }
        } header: { SectionLabel("Settings") }
    }

    // MARK: - A guest

    @ViewBuilder
    private var guestSections: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("You're looking around as a guest.")
                    .font(.ui(.headline))
                Text("Sign in to see your card and membership, or join the centre.")
                    .font(.ui(.subheadline))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.vertical, 4)
            Button("Sign in") { signInOpen = true }
            Button("Become a member") { joinOpen = true }
            if model.features.selfLogin {
                Button("Already a member? Make your app login") { createLoginOpen = true }
            }
        }
        Section {
            Button("Back to the welcome screen") { model.showWelcome() }
        }
    }

    // MARK: - The centre

    private var centreSection: some View {
        Section {
            NavigationLink(value: AccountLink.about) {
                Text("Hours, address and phone")
            }
            ForEach(WebPage.allCases) { target in
                Button {
                    page = OpenPage(target)
                } label: {
                    LinkRow(title: target.title, systemImage: "arrow.up.right.square")
                }
                .accessibilityAddTraits(.isLink)
                .accessibilityHint("Opens the page on the centre's website")
            }
        } header: { SectionLabel("The centre") }
    }
}

/// The screens Account links to.
enum AccountLink: Hashable {
    case membership, household, visits, contact, notifications, password, about
}
