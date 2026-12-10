import SwiftUI
import UIKit

// The five steps of "Become a member", in the website's order and words.

/// A date of birth typed as month/day/year, with what it was read as.
struct DOBField: View {
    @Bindable var join: JoinModel
    let key: String

    var body: some View {
        let person = join.form.people.first { $0.key == key }
        let typed = join.typedDOB[key] ?? ""
        VStack(alignment: .leading, spacing: 4) {
            TextField("Date of birth (MM/DD/YYYY)", text: Binding(
                get: { join.typedDOB[key] ?? "" },
                set: { join.setDOB($0, for: key) }))
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
            if let dob = person?.dob, let age = SignupRules.age(dob, today: join.today) {
                Text("\(DateText.longDay(dob)) · \(age) years old")
                    .font(.ui(.footnote))
                    .foregroundStyle(Theme.inkSoft)
            } else if !typed.isEmpty {
                Text("Type it as month/day/year, for example 3/14/1988.")
                    .font(.ui(.footnote))
                    .foregroundStyle(Theme.live)
            }
        }
    }
}

struct GenderPicker: View {
    @Binding var gender: String

    var body: some View {
        Picker("Gender (optional)", selection: $gender) {
            Text("Prefer not to say").tag("")
            Text("Female").tag("Female")
            Text("Male").tag("Male")
        }
    }
}

// MARK: - 1. About you

struct JoinYouStep: View {
    @Bindable var join: JoinModel

    var body: some View {
        Section {
            TextField("First name", text: $join.form.people[0].first)
                .textContentType(.givenName)
            TextField("Last name", text: $join.form.people[0].last)
                .textContentType(.familyName)
            DOBField(join: join, key: join.holder.key)
            GenderPicker(gender: $join.form.people[0].gender)
        } header: { SectionLabel {
            Text("You")
        } } footer: { SectionNote {
            Text("You are the account holder: the person who pays. You must be \(join.minAge) or older.")
        } }

        Section {
            TextField("Phone", text: $join.form.phone)
                .textContentType(.telephoneNumber)
                .keyboardType(.phonePad)
            TextField("Email (optional)", text: $join.form.email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Home address (optional)", text: $join.form.address, axis: .vertical)
                .textContentType(.fullStreetAddress)
        } header: { SectionLabel {
            Text("How we reach you")
        } }

        Section {
            TextField("Name", text: $join.form.emergencyName)
            TextField("Their phone", text: $join.form.emergencyPhone)
                .keyboardType(.phonePad)
        } header: { SectionLabel("Emergency contact (optional)") }
    }
}

// MARK: - 2. Family

struct JoinFamilyStep: View {
    @Bindable var join: JoinModel

    var body: some View {
        let others = Array(join.form.people.dropFirst())
        if others.isEmpty {
            Section {
                Text("Just you for now.")
                    .foregroundStyle(Theme.inkSoft)
            } footer: { SectionNote {
                Text("Add your family on the same membership. Children and teens join only this way.")
            } }
        }
        // By key, not by position: removing someone cannot leave a field
        // pointing at a place in the list that is gone.
        ForEach(others) { person in
            let position = (join.form.people.firstIndex { $0.key == person.key } ?? 0) + 1
            Section {
                TextField("First name", text: field(person.key, \.first))
                TextField("Last name", text: field(person.key, \.last))
                DOBField(join: join, key: person.key)
                GenderPicker(gender: field(person.key, \.gender))
                Button("Remove \(person.first.isEmpty ? "this person" : person.first)", role: .destructive) {
                    join.removePerson(person.key)
                }
            } header: { SectionLabel {
                HStack {
                    Text("Person \(position)")
                    if let age = join.age(of: person) {
                        Text("· " + SignupRules.ageLabel(age))
                    }
                }
            } }
        }
        if join.form.people.count < SignupRules.maxPeople {
            Section {
                Button {
                    join.addPerson()
                } label: {
                    Label("Add a family member", systemImage: "person.badge.plus")
                }
            } footer: { SectionNote {
                if !others.isEmpty {
                    Text("Children and teens join only this way. Our family plans cover up to 2 adults.")
                }
            } }
        }
    }
}

extension JoinFamilyStep {
    /// A text binding to one person's field, found by key each time.
    func field(_ key: String, _ path: WritableKeyPath<JoinPerson, String>) -> Binding<String> {
        Binding(
            get: { join.form.people.first { $0.key == key }?[keyPath: path] ?? "" },
            set: { value in
                if let i = join.form.people.firstIndex(where: { $0.key == key }) {
                    join.form.people[i][keyPath: path] = value
                }
            })
    }
}

// MARK: - 3. Membership

struct JoinPlanStep: View {
    @Bindable var join: JoinModel

    var body: some View {
        let cycles = join.availableCycles
        if cycles.count > 1 {
            Section {
                Picker("How you pay", selection: Binding(get: { join.form.cycle }, set: { join.setCycle($0) })) {
                    ForEach(cycles, id: \.self) { cycle in
                        Text(cycle == "monthly" ? "Monthly" : "Yearly").tag(cycle)
                    }
                }
                .pickerStyle(.segmented)
            }
        }

        let choices = join.planChoices
        Section {
            if choices.isEmpty {
                Text("Our family plans cover up to 2 adults. Other adults sign up on their own form.")
                    .foregroundStyle(Theme.inkSoft)
            }
            ForEach(choices) { plan in
                Button {
                    join.form.planID = plan.id
                    join.problem = nil
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: join.form.planID == plan.id ? "checkmark.circle.fill" : "circle")
                            .font(.ui(.title3))
                            .foregroundStyle(join.form.planID == plan.id ? Theme.action : Theme.inkFaint)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(plan.name)
                                .font(.ui(.body, .semibold))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Text(DateText.money(plan.price) + (plan.cycle == "annual" ? " a year" : " a month"))
                                .font(.ui(.subheadline).monospacedDigit())
                                .foregroundStyle(.primary)
                            let extra = plan.descr + (plan.isCollege ? " · bring your student ID" : "")
                            if !extra.isEmpty {
                                Text(extra)
                                    .font(.ui(.footnote))
                                    .foregroundStyle(Theme.inkSoft)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(join.form.planID == plan.id ? .isSelected : [])
            }
        } header: { SectionLabel {
            Text(join.form.people.count == 1 ? "A single membership" : "The family plan that fits \(join.form.people.count) people")
        } }

        if let plan = join.chosenPlan {
            Section {
                LabeledContent(plan.name, value: DateText.money(plan.price))
                if plan.processingFee > 0 {
                    LabeledContent("One-time processing fee", value: DateText.money(plan.processingFee))
                }
                LabeledContent {
                    Text(DateText.money(plan.firstPayment)).font(.ui(.body, .bold))
                } label: {
                    Text("First payment, at the desk").font(.ui(.body, .semibold))
                }
            } header: { SectionLabel {
                Text("What you pay")
            } } footer: { SectionNote {
                if plan.enhancementFee > 0 {
                    Text("There is also a \(DateText.money(plan.enhancementFee)) center enhancement fee once a year, on June 15.")
                }
            } }
        }
    }
}

// MARK: - 4. The forms

struct JoinFormsStep: View {
    @Bindable var join: JoinModel
    let read: (LegalDoc) -> Void

    var body: some View {
        Section {
            Text("These are the centre's own forms. Open each one to read it. The gym and pool waivers are needed; the media release is up to you.")
                .font(.ui(.subheadline))
                .foregroundStyle(Theme.inkSoft)
        }

        let holder = join.holder
        Section {
            docToggles(key: holder.key, forName: nil)
            TextField("Type your full name to sign", text: Binding(
                get: { join.form.signing(for: holder.key).name },
                set: { value in join.setSigning(holder.key) { $0.name = value } }))
                .textContentType(.name)
        } header: { SectionLabel {
            Text(holder.name.isEmpty ? "You" : "You: \(holder.name)")
        } }

        ForEach(Array(join.form.people.dropFirst())) { person in
            personSection(person)
        }
    }

    @ViewBuilder
    private func personSection(_ person: JoinPerson) -> some View {
        let name = person.name.isEmpty ? "this person" : person.name
        let first = person.first.isEmpty ? "They" : person.first
        if let age = join.age(of: person) {
            if age < 18 {
                Section {
                    Picker("I am their", selection: Binding(
                        get: { join.form.signing(for: person.key).relationship },
                        set: { value in join.setSigning(person.key) { $0.relationship = value } })) {
                        Text("Parent").tag("parent")
                        Text("Legal guardian").tag("guardian")
                    }
                    docToggles(key: person.key, forName: person.first.isEmpty ? "them" : person.first)
                } header: { SectionLabel {
                    Text("\(name) · \(SignupRules.ageLabel(age))")
                } } footer: { SectionNote {
                    Text("Under 18: you sign for them as their parent or legal guardian, with the name you typed above.")
                } }
            } else {
                Section {
                    Toggle("\(first) is here and signs now", isOn: Binding(
                        get: { join.form.signing(for: person.key).signsNow },
                        set: { value in join.setSigning(person.key) { $0.signsNow = value } }))
                    if join.form.signing(for: person.key).signsNow {
                        docToggles(key: person.key, forName: nil)
                        TextField("\(first) types their own full name", text: Binding(
                            get: { join.form.signing(for: person.key).name },
                            set: { value in join.setSigning(person.key) { $0.name = value } }))
                    }
                } header: { SectionLabel {
                    Text("\(name) · 18+")
                } } footer: { SectionNote {
                    if !join.form.signing(for: person.key).signsNow {
                        Text("Otherwise they sign their own forms at the front desk.")
                    }
                } }
            }
        } else {
            Section {
                Text("Add \(name)'s date of birth in step 2 first.")
                    .foregroundStyle(Theme.inkSoft)
            }
        }
    }

    @ViewBuilder
    private func docToggles(key: String, forName: String?) -> some View {
        ForEach(join.docs) { doc in
            VStack(alignment: .leading, spacing: 6) {
                Toggle(isOn: Binding(
                    get: { join.form.signing(for: key).docs.contains(doc.docType) },
                    set: { on in
                        join.setSigning(key) { s in
                            if on { _ = s.docs.insert(doc.docType) } else { _ = s.docs.remove(doc.docType) }
                        }
                    })) {
                    Text(JoinModel.agreeText(doc.docType, for: forName))
                        .font(.ui(.subheadline))
                }
                Button("Read the \(doc.title)") { read(doc) }
                    .font(.ui(.footnote, .semibold))
                    .buttonStyle(.borderless)
            }
            .padding(.vertical, 2)
        }
    }
}

// MARK: - 5. Check and send

struct JoinReviewStep: View {
    @Bindable var join: JoinModel

    var body: some View {
        Section {
            ForEach(join.form.people) { person in
                LabeledContent(person.name, value: SignupRules.ageLabel(join.age(of: person)))
            }
        } header: { SectionLabel("People") }
        if let plan = join.chosenPlan {
            Section {
                LabeledContent("Plan", value: plan.name)
                LabeledContent("First payment, at the desk", value: DateText.money(plan.firstPayment))
            } header: { SectionLabel("Membership") }
        }
        Section {
            LabeledContent("Phone", value: join.form.phone)
            if !join.form.email.isEmpty { LabeledContent("Email", value: join.form.email) }
            if !join.form.address.isEmpty { LabeledContent("Address", value: join.form.address) }
            if !join.form.emergencyName.isEmpty {
                LabeledContent("Emergency contact", value: "\(join.form.emergencyName) \(join.form.emergencyPhone)")
            }
        } header: { SectionLabel("How we reach you") }
        Section {
            ForEach(SignupRules.signatures(join.form, today: join.today)) { s in
                let person = join.form.people.first { $0.key == s.person }
                LabeledContent(person?.name ?? s.person,
                               value: "\(s.docs.count) form\(s.docs.count == 1 ? "" : "s") · \(s.signerName)")
            }
        } header: { SectionLabel("Signed forms") }
    }
}

// MARK: - Sent

struct JoinDoneView: View {
    let receipt: SignupReceipt
    let firstName: String
    let done: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Theme.open)
                    .accessibilityHidden(true)
                Text(firstName.isEmpty ? "Sent. Thank you." : "Sent. Thank you, \(firstName).")
                    .font(.ui(.title2, .bold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 6) {
                    Text("Your sign-up code")
                        .font(.ui(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                    Text(receipt.label)
                        .font(.system(.largeTitle, design: .monospaced).weight(.bold))
                        .foregroundStyle(Theme.deep)
                        .textSelection(.enabled)
                        .accessibilityLabel("Your sign-up code: \(receipt.label.map { String($0) }.joined(separator: " "))")
                    if let expires = CalendarDay(iso: receipt.expires) {
                        Text("Keep it until \(DateText.longDay(expires)).")
                            .font(.ui(.footnote))
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                .padding(.vertical, 8)

                VStack(alignment: .leading, spacing: 10) {
                    Label("Come to the front desk with photo ID and this code. It takes about 2 minutes.",
                          systemImage: "1.circle.fill")
                    Label("Pay the first payment at the desk.", systemImage: "2.circle.fill")
                    Label("Pick up your fob and you are in.", systemImage: "3.circle.fill")
                }
                .font(.ui(.body))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .portalCard()

                Text("\(Centre.street), \(Centre.cityLine) · \(Centre.phone)")
                    .font(.ui(.footnote))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)

                Button("Done", action: done)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 8)
            }
            .padding(24)
        }
        .background(Theme.paper)
    }
}
