import Foundation
import Observation

/// "Become a member": the join form's state, step by step. The rules are
/// SignupRules (the portal's own, ported); the server checks them again.
@MainActor
@Observable
final class JoinModel {
    enum Load: Equatable {
        case loading
        case failed(String)
        /// settings.signup_open is off: sign up at the desk.
        case closed
        case ready
    }

    enum Step: Int, CaseIterable {
        case you, family, plan, forms, review

        var title: String {
            switch self {
            case .you: return "About you"
            case .family: return "Who else is joining?"
            case .plan: return "Membership"
            case .forms: return "Sign the forms"
            case .review: return "Check and send"
            }
        }

        /// Which of the rules must pass before leaving this step.
        var rules: SignupRules.Step {
            switch self {
            case .you, .family: return .people
            case .plan: return .plan
            case .forms, .review: return .all
            }
        }
    }

    private(set) var load: Load = .loading
    private(set) var options: JoinOptions?
    var form = JoinForm()
    /// What the member typed for each date of birth, by person key.
    var typedDOB: [String: String] = [:]
    var step: Step = .you
    var problem: String?
    private(set) var sending = false
    private(set) var receipt: SignupReceipt?

    var today: CalendarDay { CentreClock(date: AppClock.now()).today }
    var plans: [JoinPlan] { options?.plans ?? [] }
    var minAge: Int { options?.config.minAge ?? SignupRules.minAgeDefault }
    var holder: JoinPerson { form.people[0] }

    // MARK: - Loading

    func start(_ model: AppModel) async {
        load = .loading
        do {
            let options = try await model.joinOptions()
            self.options = options
            if !options.config.open {
                load = .closed
            } else if options.docs["waiver"] == nil || options.docs["waiver_pool"] == nil {
                load = .failed("The centre's forms could not be loaded. Please try again later, or sign up at the front desk.")
            } else if options.plans.isEmpty {
                load = .failed("The memberships could not be loaded. Please try again later, or sign up at the front desk.")
            } else {
                let cycles = availableCycles
                if !cycles.contains(form.cycle) { form.cycle = cycles.first ?? "monthly" }
                syncPlan()
                load = .ready
            }
        } catch {
            load = .failed(NetworkErrors.isOffline(error)
                           ? "No connection. Join when you are online, or at the front desk."
                           : "The form could not load. Please try again later, or sign up at the front desk.")
        }
    }

    // MARK: - People

    var availableCycles: [String] {
        ["monthly", "annual"].filter { c in plans.contains { $0.cycle == c } }
    }

    func age(of person: JoinPerson) -> Int? { SignupRules.age(person.dob, today: today) }

    /// Stores what was typed and, when it is a real date, the date itself.
    func setDOB(_ text: String, for key: String) {
        typedDOB[key] = text
        guard let i = form.people.firstIndex(where: { $0.key == key }) else { return }
        form.people[i].dob = DateText.parseTypedDate(text)
        syncPlan()
    }

    func addPerson() {
        guard form.people.count < SignupRules.maxPeople else { return }
        var n = 2
        while form.people.contains(where: { $0.key == "p\(n)" }) { n += 1 }
        form.people.append(JoinPerson(key: "p\(n)", last: holder.last))
        syncPlan()
    }

    func removePerson(_ key: String) {
        guard key != holder.key else { return }
        form.people.removeAll { $0.key == key }
        form.signing[key] = nil
        typedDOB[key] = nil
        syncPlan()
    }

    // MARK: - Plan

    var planChoices: [JoinPlan] {
        SignupRules.planChoices(plans, people: form.people, cycle: form.cycle, today: today)
    }

    var chosenPlan: JoinPlan? { plans.first { $0.id == form.planID } }

    /// The website's drawPlan(): a family always gets its one fitting plan; a
    /// single person keeps their choice only while it is still on offer.
    func syncPlan() {
        let choices = planChoices
        if form.people.count > 1 {
            form.planID = choices.first?.id ?? ""
        } else if !choices.contains(where: { $0.id == form.planID }) {
            form.planID = ""
        }
    }

    func setCycle(_ cycle: String) {
        form.cycle = cycle
        syncPlan()
    }

    // MARK: - Forms

    var docs: [LegalDoc] {
        LegalDoc.types.compactMap { options?.docs[$0] }
    }

    func signingBinding(_ key: String) -> JoinSigning { form.signing(for: key) }

    func setSigning(_ key: String, _ change: (inout JoinSigning) -> Void) {
        var s = form.signing(for: key)
        change(&s)
        form.signing[key] = s
        problem = nil
    }

    /// "I have read and agree to the Swimming Pool Waiver" (with "For Amina, "
    /// when signing for someone else), the website's own wording.
    static func agreeText(_ docType: String, for name: String?) -> String {
        let base: String
        switch docType {
        case "waiver": base = "I have read and agree to the Membership Authorization Release Form"
        case "waiver_pool": base = "I have read and agree to the Swimming Pool Waiver"
        default: base = "I agree to the Media Release Consent Form (optional)"
        }
        guard let name, !name.isEmpty else { return base }
        return "For \(name), \(base)"
    }

    // MARK: - Moving through the steps

    /// Checks this step (and the ones before it); moves on, or says what is missing.
    func next() {
        let problems = SignupRules.problems(form, plans: plans, minAge: minAge, today: today, step: step.rules)
        if let first = problems.first {
            problem = first
            return
        }
        problem = nil
        if let following = Step(rawValue: step.rawValue + 1) { step = following }
    }

    func back() {
        problem = nil
        if let previous = Step(rawValue: step.rawValue - 1) { step = previous }
    }

    func send(_ model: AppModel) async {
        guard !sending, let options else { return }
        let problems = SignupRules.problems(form, plans: plans, minAge: minAge, today: today)
        if let first = problems.first {
            problem = first
            return
        }
        problem = nil
        sending = true
        defer { sending = false }
        do {
            receipt = try await model.submitSignup(SignupRules.payload(form, docs: options.docs, today: today))
        } catch {
            if NetworkErrors.isOffline(error) {
                problem = "It did not send: no connection. Check your connection and try again."
            } else {
                problem = ErrorText.readableMessage(error) ?? "It did not send. Please try again."
            }
        }
    }
}
