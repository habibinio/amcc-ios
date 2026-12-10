import SwiftUI

/// The plan, its price, the renewal date and what is owed. Changes and
/// payments are made at the front desk; the app shows them, it does not take them.
struct MembershipView: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let today = CentreClock(date: AppClock.now()).today
        List {
            if let m = model.membership {
                Section {
                    LabeledContent("Plan", value: m.planTitle)
                    if let price = m.plan?.priceText {
                        LabeledContent("Price", value: price)
                    }
                    if let renewal = m.renewalText(today: today) {
                        LabeledContent(m.isExpired(today: today) ? "Expired" : "Renews",
                                       value: String(renewal.split(separator: " ", maxSplits: 1).last ?? ""))
                    }
                    LabeledContent("Status", value: MembershipSnapshot.capitalised(m.status.isEmpty ? "unknown" : m.status))
                }

                Section {
                    LabeledContent("Balance", value: m.paymentTitle)
                    HStack {
                        Text("Standing")
                        Spacer()
                        StatusPill(text: m.standing, tone: m.isPaidUp ? .good : .warning)
                    }
                } header: { SectionLabel("Payments") }
            }
            Section {
            } footer: { SectionNote {
                Text(DeskTopic.note + " Payments are made at the front desk too.")
            } }
        }
        .portalList()
        .listStyle(.insetGrouped)
        .navigationTitle("Plan and payments")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

/// Everyone on the card (my_household_roster()). Read-only: adding or
/// changing someone is done at the front desk.
struct HouseholdView: View {
    @Environment(AppModel.self) var model

    var body: some View {
        let today = CentreClock(date: AppClock.now()).today
        List {
            if let m = model.membership {
                Section {
                    personRow(name: m.name, detail: m.ownLine(today: today), tag: "You")
                    ForEach(m.others) { person in
                        personRow(name: person.name,
                                  detail: MembershipSnapshot.capitalised(person.status), tag: nil)
                    }
                } header: { SectionLabel {
                    if let count = m.householdCountText {
                        Text("On this card · \(count)")
                    }
                } } footer: { SectionNote {
                    if let add = m.addPersonRow {
                        Text("\(add.title): \(add.detail). " + DeskTopic.note)
                    } else {
                        Text(DeskTopic.note)
                    }
                } }
            }
        }
        .portalList()
        .listStyle(.insetGrouped)
        .navigationTitle("Household")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func personRow(name: String, detail: String, tag: String?) -> some View {
        HStack(spacing: 12) {
            Text(String(name.prefix(1)))
                .font(.ui(.headline))
                .foregroundStyle(tag == nil ? Theme.brothers : Theme.goldLit)
                .frame(width: 38, height: 38)
                .background(tag == nil ? Theme.brothersWash : Theme.deep, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(name).font(.ui(.body, .semibold))
                    if let tag { StatusPill(text: tag, tone: .warning) }
                }
                if !detail.isEmpty {
                    Text(detail).font(.ui(.subheadline)).foregroundStyle(Theme.inkSoft)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// The member's own check-ins at the desk (checkins_self_read), newest first.
struct VisitsView: View {
    @Environment(AppModel.self) var model
    @State var visits: [CheckinRow] = []
    @State var state: AppModel.LoadState = .idle

    var body: some View {
        let today = CentreClock(date: AppClock.now()).today
        List {
            switch state {
            case .idle, .loading:
                HStack {
                    ProgressView()
                    Text("Loading your visits…").foregroundStyle(Theme.inkSoft)
                }
            case .failed:
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your visits could not be loaded.").font(.ui(.body, .semibold))
                    Button("Try again") { Task { await load() } }
                        .buttonStyle(.borderless)
                }
            case .loaded:
                if visits.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No visits yet.").font(.ui(.body, .semibold))
                        Text("Each time the front desk scans your card, the visit shows here.")
                            .foregroundStyle(Theme.inkSoft)
                    }
                } else {
                    Section {
                        ForEach(visits) { visit in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(visit.day.map { DateText.visitDay($0, today: today) } ?? "")
                                        .font(.ui(.body, .semibold))
                                    Spacer()
                                    Text(visit.timeText)
                                        .font(.ui(.body).monospacedDigit())
                                        .foregroundStyle(Theme.inkSoft)
                                }
                                Text(visit.methodText)
                                    .font(.ui(.subheadline))
                                    .foregroundStyle(Theme.inkSoft)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: { SectionLabel {
                        Text(visits.count == 1 ? "Your last visit" : "Your last \(visits.count) visits")
                    } }
                }
            }
        }
        .portalList()
        .listStyle(.insetGrouped)
        .navigationTitle("Your visits")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { if state == .idle { await load() } }
        .refreshable { await load() }
    }

    private func load() async {
        state = .loading
        do {
            visits = try await model.visits()
            state = .loaded
        } catch {
            state = .failed
        }
    }
}
