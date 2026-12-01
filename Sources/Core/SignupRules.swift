import Foundation

// "Become a member": the app's copy of the portal's sign-up rules
// (amcc/demo/signup-rules.js), function for function, so the app says in plain
// words what the server would refuse. The SERVER is the enforcement
// (private.signup_check, migration 042); a rule changed there must change here.
//
// Owner's decisions (2026-11-25) they follow:
//   - only the centre's own forms are signed: the gym waiver and the pool
//     waiver (both required) and the media release (optional);
//   - the person sending the form is 18+ (settings.signup_min_age);
//     teens and children join only inside a parent's form;
//   - a family plan only for two or more people, and the smallest that fits.
// A request is not a login and takes no money: the desk approves it and the
// first payment is made at the desk.

/// `membership_plans`, all the columns the join form shows.
struct JoinPlan: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let price: Double
    let cycle: String
    let seatLimit: Int
    let adultLimit: Int
    let processingFee: Double
    let enhancementFee: Double
    let descr: String

    static let columns = "id,name,price,descr,cycle,processing_fee,enhancement_fee,seat_limit,adult_limit"

    var isFamily: Bool { seatLimit != 1 }
    var isCollege: Bool {
        let n = name.lowercased()
        return n.contains("college") || n.contains("student")
    }
    var firstPayment: Double { price + processingFee }

    enum CodingKeys: String, CodingKey {
        case id, name, price, cycle, descr
        case seatLimit = "seat_limit"
        case adultLimit = "adult_limit"
        case processingFee = "processing_fee"
        case enhancementFee = "enhancement_fee"
    }

    init(id: String, name: String, price: Double, cycle: String, seatLimit: Int, adultLimit: Int,
         processingFee: Double = 0, enhancementFee: Double = 0, descr: String = "") {
        self.id = id
        self.name = name
        self.price = price
        self.cycle = cycle
        self.seatLimit = seatLimit
        self.adultLimit = adultLimit
        self.processingFee = processingFee
        self.enhancementFee = enhancementFee
        self.descr = descr
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        price = (try c.decodeIfPresent(FlexibleNumber.self, forKey: .price))?.value ?? 0
        cycle = (try c.decodeIfPresent(String.self, forKey: .cycle)) ?? "monthly"
        seatLimit = (try c.decodeIfPresent(Int.self, forKey: .seatLimit)) ?? 1
        adultLimit = (try c.decodeIfPresent(Int.self, forKey: .adultLimit)) ?? 0
        processingFee = (try c.decodeIfPresent(FlexibleNumber.self, forKey: .processingFee))?.value ?? 0
        enhancementFee = (try c.decodeIfPresent(FlexibleNumber.self, forKey: .enhancementFee))?.value ?? 0
        descr = (try c.decodeIfPresent(String.self, forKey: .descr)) ?? ""
    }
}

/// `legal_documents_current`: one of the centre's forms, at its published version.
struct LegalDoc: Codable, Equatable, Identifiable {
    let docType: String
    let version: Int
    let title: String
    let bodyHTML: String
    let sha256: String

    var id: String { docType }

    static let columns = "doc_type,version,title,body_html,sha256"
    static let types = ["waiver", "waiver_pool", "photo"]

    enum CodingKeys: String, CodingKey {
        case version, title, sha256
        case docType = "doc_type"
        case bodyHTML = "body_html"
    }
}

/// `signup_config()`: is online sign-up open, and from what age.
struct SignupConfig: Decodable, Equatable {
    let open: Bool
    let minAge: Int

    init(open: Bool, minAge: Int) {
        self.open = open
        self.minAge = minAge
    }

    enum CodingKeys: String, CodingKey { case open, minAge }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        open = (try c.decodeIfPresent(Bool.self, forKey: .open)) ?? false
        minAge = (try c.decodeIfPresent(Int.self, forKey: .minAge)) ?? SignupRules.minAgeDefault
    }
}

/// What `submit_signup_request()` answers: the code to bring to the desk.
struct SignupReceipt: Decodable, Equatable {
    let code: String
    let expires: String?

    /// "AMCC-7K3QXP"
    var label: String { "AMCC-" + code }
}

/// One person on the form. The first is the account holder.
struct JoinPerson: Equatable, Identifiable {
    var key: String
    var first = ""
    var last = ""
    /// Nil until chosen.
    var dob: CalendarDay?
    /// "", "Female" or "Male".
    var gender = ""

    var id: String { key }
    var name: String { "\(first) \(last)".trimmingCharacters(in: .whitespaces) }
}

/// What one person's forms say: which were ticked, who typed what.
struct JoinSigning: Equatable {
    var docs: Set<String> = []
    /// The typed name. For a child, the holder's typed name is used.
    var name = ""
    /// For a child: "parent" or "guardian".
    var relationship = "parent"
    /// For another adult: signs now (else at the desk later).
    var signsNow = false
}

/// The whole form.
struct JoinForm: Equatable {
    var people: [JoinPerson] = [JoinPerson(key: "p1")]
    var phone = ""
    var email = ""
    var address = ""
    var emergencyName = ""
    var emergencyPhone = ""
    var cycle = "monthly"
    var planID = ""
    var signing: [String: JoinSigning] = [:]

    func signing(for key: String) -> JoinSigning { signing[key] ?? JoinSigning() }
}

enum SignupRules {
    static let required = ["waiver", "waiver_pool"]
    static let optional = ["photo"]
    static let maxPeople = 8
    static let minAgeDefault = 18

    // MARK: - Ages

    /// Whole years on `today`.
    static func age(_ dob: CalendarDay?, today: CalendarDay) -> Int? {
        guard let dob else { return nil }
        var years = today.year - dob.year
        if (today.month, today.day) < (dob.month, dob.day) { years -= 1 }
        return years
    }

    /// "18+", "13–17", "Under 13".
    static func ageLabel(_ age: Int?) -> String {
        guard let age else { return "" }
        if age >= 18 { return "18+" }
        if age >= 13 { return "13–17" }
        return "Under 13"
    }

    /// The server's private.signup_norm: lower case, Latin and Arabic letters only.
    static func normName(_ s: String) -> String {
        let kept = s.lowercased().unicodeScalars.filter { scalar in
            (97...122).contains(scalar.value) || (0x0600...0x06FF).contains(scalar.value)
        }
        return String(String.UnicodeScalarView(kept))
    }

    static func digits(_ s: String) -> String {
        let kept = s.unicodeScalars.filter { (48...57).contains($0.value) }
        return String(String.UnicodeScalarView(kept))
    }

    // MARK: - Plans

    private static func adults(_ people: [JoinPerson], today: CalendarDay) -> Int {
        people.filter { (age($0.dob, today: today) ?? -1) >= 18 }.count
    }

    private static func fits(_ plan: JoinPlan, people n: Int, adults: Int) -> Bool {
        (plan.seatLimit == 0 || plan.seatLimit >= n) && (plan.adultLimit == 0 || plan.adultLimit >= adults)
    }

    /// The plans a person or family may choose for one billing cycle. One
    /// person: every single plan of that cycle, dearest first (as the website
    /// lists them). Two or more: ONLY the smallest family plan that fits (the
    /// server refuses a bigger one). Never the day pass.
    static func planChoices(_ plans: [JoinPlan], people: [JoinPerson], cycle: String,
                            today: CalendarDay) -> [JoinPlan] {
        let list = plans.filter { $0.cycle == cycle && $0.cycle != "day" }
        if people.count <= 1 {
            return list.filter { $0.seatLimit == 1 }.sorted { $0.price > $1.price }
        }
        let grown = adults(people, today: today)
        let family = list
            .filter { $0.isFamily && fits($0, people: people.count, adults: grown) }
            .sorted { a, b in
                let az = a.seatLimit == 0, bz = b.seatLimit == 0
                if az != bz { return !az }
                if a.seatLimit != b.seatLimit { return a.seatLimit < b.seatLimit }
                return a.price < b.price
            }
        return family.first.map { [$0] } ?? []
    }

    /// Why `plan` cannot be used for these people ("" = it can).
    static func planProblem(_ plan: JoinPlan?, plans: [JoinPlan], people: [JoinPerson],
                            today: CalendarDay) -> String {
        guard let plan else { return "Choose a membership." }
        if plan.cycle != "monthly" && plan.cycle != "annual" {
            return "A day pass is a guest visit, not a membership."
        }
        if people.count <= 1 && plan.isFamily { return "Family plans are for two or more people." }
        if people.count > 1 && !plan.isFamily { return "More than one person needs a family plan." }
        if people.count > 1 {
            guard let best = planChoices(plans, people: people, cycle: plan.cycle, today: today).first else {
                return "Our family plans cover up to 2 adults. Adults beyond that sign up on their own."
            }
            if best.id != plan.id { return "For these people the family plan is \(best.name)." }
        }
        return ""
    }

    // MARK: - Names and checks

    /// An adult's typed name has to be theirs; middle names are fine.
    static func signerMatches(_ signer: String, first: String, last: String) -> Bool {
        let s = normName(signer)
        let f = normName(String(first.split(separator: " ").first ?? ""))
        let l = normName(last)
        return !s.isEmpty && !f.isEmpty && !l.isEmpty && s.contains(f) && s.contains(l)
    }

    private static func badName(_ s: String) -> Bool {
        s.unicodeScalars.contains { "<>{}".unicodeScalars.contains($0) || $0.value < 0x20 }
    }

    static func emailLooksRight(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespaces)
        guard t.count <= 254, !t.contains(where: \.isWhitespace) else { return false }
        let parts = t.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        return domain.count >= 2 && domain.allSatisfy { !$0.isEmpty }
    }

    enum Step { case people, plan, forms, all }

    /// Everything the server would refuse, as plain sentences, for `step` and
    /// the steps before it.
    static func problems(_ form: JoinForm, plans: [JoinPlan], minAge: Int, today: CalendarDay,
                         step: Step = .all) -> [String] {
        var out: [String] = []
        let people = form.people
        guard let holder = people.first else { return ["Add at least one person."] }
        if people.count > maxPeople { out.append("One sign-up can hold up to \(maxPeople) people.") }

        for (i, p) in people.enumerated() {
            let first = p.first.trimmingCharacters(in: .whitespaces)
            let last = p.last.trimmingCharacters(in: .whitespaces)
            let who = first.isEmpty ? (i == 0 ? "the account holder" : "person \(i + 1)") : first
            if first.isEmpty || last.isEmpty {
                out.append("Add a first and last name for \(i == 0 ? "the account holder" : "person \(i + 1)").")
            } else if first.count > 80 || last.count > 80 || badName(first + last) {
                out.append("Please check the name of \(who).")
            }
            if let a = age(p.dob, today: today) {
                if a < 0 || a > 120 {
                    out.append("Please check the date of birth for \(who).")
                } else if i == 0 && a < minAge {
                    out.append("The person filling in this form must be \(minAge) or older. A parent or guardian can add you to their own sign-up.")
                }
            } else {
                out.append("Add a date of birth for \(who).")
            }
        }
        let phoneDigits = digits(form.phone)
        if phoneDigits.count < 7 || phoneDigits.count > 15 { out.append("Add a phone number we can reach you on.") }
        let email = form.email.trimmingCharacters(in: .whitespaces)
        if !email.isEmpty && !emailLooksRight(email) { out.append("Please check the email address.") }
        if badName(form.address) || form.address.count > 200 { out.append("Please check the address.") }
        if form.emergencyName.count > 80 || form.emergencyPhone.count > 40 || badName(form.emergencyName) {
            out.append("Please check the emergency contact.")
        }
        if step == .people { return out }

        let plan = plans.first { $0.id == form.planID }
        let problem = planProblem(plan, plans: plans, people: people, today: today)
        if !problem.isEmpty { out.append(problem) }
        if step == .plan { return out }

        for s in signatures(form, today: today) {
            guard let p = people.first(where: { $0.key == s.person }) else { continue }
            let a = age(p.dob, today: today)
            for t in required where !s.docs.contains(t) {
                out.append("Tick \(t == "waiver" ? "the Membership Authorization Release Form" : "the Swimming Pool Waiver") for \(p.name).")
            }
            let typed = s.signerName
            if typed.count < 3 {
                out.append("Type the full name of the person signing for \(p.name).")
            } else if let a, a >= 18, !signerMatches(typed, first: p.first, last: p.last) {
                out.append("The typed name does not match \(p.name). Each adult types their own full name.")
            } else if let a, a < 18, !signerMatches(typed, first: holder.first, last: holder.last) {
                out.append("For \(p.name), the parent or guardian sending this form types their own name.")
            }
        }
        return out
    }

    /// The holder signs; every child is signed for by the holder; another
    /// adult signs only when they are here now (else at the desk later).
    /// One person's signed forms, as the request carries them.
    struct Signature: Equatable, Identifiable {
        let person: String
        let signerName: String
        let relationship: String
        let docs: [String]

        var id: String { person }
    }

    static func signatures(_ form: JoinForm, today: CalendarDay) -> [Signature] {
        guard let holder = form.people.first else { return [] }
        let holderSigning = form.signing(for: holder.key)
        let holderName = holderSigning.name.trimmingCharacters(in: .whitespaces)
        let order = required + optional
        func docs(_ s: JoinSigning) -> [String] { order.filter { s.docs.contains($0) } }

        var out = [Signature(person: holder.key, signerName: holderName, relationship: "self",
                             docs: docs(holderSigning))]
        for p in form.people.dropFirst() {
            let s = form.signing(for: p.key)
            if let a = age(p.dob, today: today), a < 18 {
                out.append(Signature(person: p.key, signerName: holderName,
                                     relationship: s.relationship == "guardian" ? "guardian" : "parent",
                                     docs: docs(s)))
            } else if s.signsNow {
                out.append(Signature(person: p.key, signerName: s.name.trimmingCharacters(in: .whitespaces),
                                     relationship: "self", docs: docs(s)))
            }
        }
        return out
    }

    // MARK: - The request

    /// The JSON `submit_signup_request(p)` takes (signupPayload in the portal).
    static func payload(_ form: JoinForm, docs: [String: LegalDoc], today: CalendarDay) -> SignupPayload {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        return SignupPayload(
            people: form.people.map { p in
                SignupPayload.Person(key: p.key, first: trim(p.first), last: trim(p.last),
                                     dob: p.dob?.iso ?? "", gender: p.gender, email: "", phone: "")
            },
            contact: SignupPayload.Contact(phone: trim(form.phone), email: trim(form.email),
                                           address: trim(form.address)),
            emergency: SignupPayload.Emergency(name: trim(form.emergencyName), phone: trim(form.emergencyPhone)),
            plan_id: form.planID,
            signatures: signatures(form, today: today).map { s in
                SignupPayload.Signature(
                    person: s.person, signer_name: s.signerName, relationship: s.relationship,
                    docs: s.docs.compactMap { t in
                        docs[t].map { SignupPayload.Doc(doc_type: t, version: $0.version, sha256: $0.sha256) }
                    })
            })
    }
}

/// The request body, in the server's own field names (private.signup_check).
struct SignupPayload: Encodable, Equatable {
    struct Person: Encodable, Equatable {
        let key: String
        let first: String
        let last: String
        let dob: String
        let gender: String
        let email: String
        let phone: String
    }

    struct Contact: Encodable, Equatable {
        let phone: String
        let email: String
        let address: String
    }

    struct Emergency: Encodable, Equatable {
        let name: String
        let phone: String
    }

    struct Doc: Encodable, Equatable {
        let doc_type: String
        let version: Int
        let sha256: String
    }

    struct Signature: Encodable, Equatable {
        let person: String
        let signer_name: String
        let relationship: String
        let docs: [Doc]
    }

    var source = "ios"
    let people: [Person]
    let contact: Contact
    let emergency: Emergency
    let plan_id: String
    let signatures: [Signature]

    init(people: [Person], contact: Contact, emergency: Emergency, plan_id: String, signatures: [Signature]) {
        self.people = people
        self.contact = contact
        self.emergency = emergency
        self.plan_id = plan_id
        self.signatures = signatures
    }
}
