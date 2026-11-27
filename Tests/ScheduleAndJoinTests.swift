import XCTest
@testable import AMCC

final class ScheduleTests: XCTestCase {
    private let tuesday = CalendarDay(year: 2026, month: 11, day: 24)

    func testTimesFromThePortal() {
        XCTAssertEqual(Schedule.hours("10:00"), 10)
        XCTAssertEqual(Schedule.hours("17:30:00"), 17.5)
        XCTAssertEqual(Schedule.hours(" 06:15 "), 6.25)
        XCTAssertNil(Schedule.hours(""))
        XCTAssertNil(Schedule.hours(nil))
        XCTAssertNil(Schedule.hours("noon"))
        XCTAssertNil(Schedule.hours("25:00"))
    }

    func testWhoAClassIsFor() {
        XCTAssertEqual(Audience(gender: "Sisters only"), .sisters)
        XCTAssertEqual(Audience(gender: "Women"), .sisters)
        XCTAssertEqual(Audience(gender: "Female"), .sisters, "female contains male: sisters are checked first")
        XCTAssertEqual(Audience(gender: "Brothers only"), .brothers)
        XCTAssertEqual(Audience(gender: "Men"), .brothers)
        XCTAssertEqual(Audience(gender: "Co-ed"), .everyone)
        XCTAssertEqual(Audience(gender: nil), .everyone)
    }

    private func session(_ id: String, kind: String, weekday: Int? = nil, weeks: String? = nil,
                         date: String? = nil, from: String? = nil, to: String? = nil) -> ClassSessionRow {
        ClassSessionRow(id: id, classID: "c", kind: kind, weekday: weekday, weeks: weeks, date: date,
                        startTime: "10:00", endTime: "11:00", room: nil, note: nil, startsOn: from, endsOn: to)
    }

    func testWhenASessionRuns() {
        XCTAssertTrue(Schedule.runs(session("a", kind: "date", date: "2026-11-24"), on: tuesday))
        XCTAssertFalse(Schedule.runs(session("a", kind: "date", date: "2026-11-25"), on: tuesday))

        XCTAssertTrue(Schedule.runs(session("w", kind: "weekly", weekday: 2), on: tuesday))
        XCTAssertFalse(Schedule.runs(session("w", kind: "weekly", weekday: 3), on: tuesday))
        XCTAssertTrue(Schedule.runs(session("w", kind: "weekly", weekday: 2, weeks: "all"), on: tuesday))

        // 24 November is in the 4th week of the month (days 22-28).
        XCTAssertTrue(Schedule.runs(session("w", kind: "weekly", weekday: 2, weeks: "2,4"), on: tuesday))
        XCTAssertFalse(Schedule.runs(session("w", kind: "weekly", weekday: 2, weeks: "1,3"), on: tuesday))
        XCTAssertTrue(Schedule.runs(session("w", kind: "weekly", weekday: 0, weeks: "1"),
                                    on: CalendarDay(year: 2026, month: 11, day: 1)), "day 1 is week 1")
        XCTAssertTrue(Schedule.runs(session("w", kind: "weekly", weekday: 6, weeks: "1"),
                                    on: CalendarDay(year: 2026, month: 11, day: 7)), "day 7 is still week 1")
        XCTAssertFalse(Schedule.runs(session("w", kind: "weekly", weekday: 0, weeks: "1"),
                                     on: CalendarDay(year: 2026, month: 11, day: 8)), "day 8 is week 2")

        XCTAssertFalse(Schedule.runs(session("w", kind: "weekly", weekday: 2, from: "2026-11-25"), on: tuesday))
        XCTAssertFalse(Schedule.runs(session("w", kind: "weekly", weekday: 2, to: "2026-11-23"), on: tuesday))
        XCTAssertTrue(Schedule.runs(session("w", kind: "weekly", weekday: 2, from: "2026-11-24", to: "2026-11-24"), on: tuesday))
    }

    /// Rows shaped exactly as production's portal returns them (2026-11-27).
    func testThePortalsOwnRows() throws {
        let classes = """
            [{"id":"cl_gi_womensopenswim_81ad1f","name":"Women's Open Swim","instructor":null,"room":"pool","gender":"Sisters only","age":null,"price_member":0},
             {"id":"cl_gi_pilates_710a31","name":"Pilates","instructor":null,"room":"Fitness Studio","gender":"Co-ed","age":null,"price_member":5}]
            """
        let sessions = """
            [{"id":"s1","class_id":"cl_gi_womensopenswim_81ad1f","kind":"date","weekday":2,"weeks":"all","date":"2026-11-24","start_time":"17:00","end_time":"21:00","room":"pool","starts_on":null,"ends_on":null},
             {"id":"s2","class_id":"cl_gi_pilates_710a31","kind":"date","weekday":2,"weeks":"all","date":"2026-11-24","start_time":"10:00","end_time":"11:00","room":null,"starts_on":null,"ends_on":null},
             {"id":"s3","class_id":"cl_gone","kind":"date","weekday":2,"weeks":"all","date":"2026-11-24","start_time":"09:00","end_time":"10:00","room":null,"starts_on":null,"ends_on":null}]
            """
        let events = """
            [{"id":"e1","date":"2026-11-24","title":"LSA Movie Night","type":"event","time":"18:00","end_time":"21:00"},
             {"id":"e2","date":"2026-11-24","title":"All-day fair","type":"event","time":null,"end_time":null}]
            """
        let data = CalendarData(classes: try Rows.decode([ClassRow].self, from: Data(classes.utf8)),
                                sessions: try Rows.decode([ClassSessionRow].self, from: Data(sessions.utf8)),
                                events: try Rows.decode([EventRow].self, from: Data(events.utf8)))
        let items = Schedule.items(on: tuesday, in: data)
        XCTAssertEqual(items.map(\.title), ["All-day fair", "Pilates", "Women's Open Swim", "LSA Movie Night"],
                       "all-day first, then by time; a session of a class that is gone is left out")
        let swim = try XCTUnwrap(items.first { $0.title == "Women's Open Swim" })
        XCTAssertEqual(swim.place, "Pool", "the portal's lower-case room reads properly")
        XCTAssertEqual(swim.category, .pool)
        XCTAssertEqual(swim.audience, .sisters)
        XCTAssertEqual(swim.timeRangeText, "5:00pm – 9:00pm")
        let pilates = try XCTUnwrap(items.first { $0.title == "Pilates" })
        XCTAssertEqual(pilates.place, "Fitness Studio", "the class's room when the session has none")
        XCTAssertEqual(pilates.category, .classes)
        XCTAssertEqual(pilates.detailLine, "Fitness Studio · $5 for members")
        let movie = try XCTUnwrap(items.first { $0.title == "LSA Movie Night" })
        XCTAssertEqual(movie.category, .events)
        XCTAssertEqual(movie.audience, .everyone)
        XCTAssertEqual(items.first?.timeRangeText, "All day")
    }

    func testFilters() {
        let data = DemoService.sampleCalendar(today: tuesday)
        let all = Schedule.items(on: tuesday, in: data)
        XCTAssertFalse(all.isEmpty)

        let sisters = all.filter(ScheduleFilter(who: .sisters).keeps)
        XCTAssertTrue(sisters.allSatisfy { $0.audience != .brothers }, "sisters see sisters-only and open-to-all")
        XCTAssertTrue(sisters.contains { $0.audience == .everyone })
        let brothers = all.filter(ScheduleFilter(who: .brothers).keeps)
        XCTAssertTrue(brothers.allSatisfy { $0.audience != .sisters })

        let pool = all.filter(ScheduleFilter(category: .pool).keeps)
        XCTAssertTrue(pool.allSatisfy { $0.category == .pool })
        let events = all.filter(ScheduleFilter(category: .events).keeps)
        XCTAssertEqual(events.map(\.title), ["Family Movie Night"])
        XCTAssertFalse(ScheduleFilter().isActive)
        XCTAssertTrue(ScheduleFilter(who: .sisters).isActive)
    }

    func testNowAndNextOnTheDemoEvening() {
        let data = DemoService.sampleCalendar(today: tuesday)
        let items = Schedule.nowAndNext(on: tuesday, at: 17.5, in: data, limit: 4)
        XCTAssertEqual(items.first?.state(at: 17.5), .on)
        XCTAssertTrue(items.contains { $0.title == "Family Movie Night" }, "18:30 is next")
        XCTAssertFalse(items.contains { $0.state(at: 17.5) == .past })
        XCTAssertNil(Schedule.nextDayWithItems(after: tuesday, in: CalendarData(), filter: ScheduleFilter()))
        XCTAssertEqual(Schedule.nextDayWithItems(after: tuesday, in: data, filter: ScheduleFilter()),
                       tuesday.adding(days: 1))
    }
}

final class HoursTests: XCTestCase {
    func testTheCentresPostedHours() {
        let tue11 = Hours.status(weekday: 2, hour: 11)
        XCTAssertEqual(tue11.text, "Open until 2:00pm")
        XCTAssertTrue(tue11.isOpen)
        XCTAssertEqual(tue11.who, "Sisters' hours")

        XCTAssertEqual(Hours.status(weekday: 1, hour: 18).who, "Brothers' hours", "Monday evening")
        XCTAssertEqual(Hours.status(weekday: 2, hour: 18).who, "Sisters' hours", "Tuesday evening")
        XCTAssertEqual(Hours.status(weekday: 2, hour: 15).text, "Opens 5:00pm")
        XCTAssertEqual(Hours.status(weekday: 2, hour: 22).text, "Closed · opens 10:00am tomorrow")
        XCTAssertEqual(Hours.status(weekday: 6, hour: 22).text, "Closed · opens 12:00pm tomorrow")
        XCTAssertNil(Hours.status(weekday: 6, hour: 13).who, "weekends are for everyone")
        XCTAssertEqual(Hours.status(weekday: 0, hour: 17.5).text, "Open until 6:00pm")
        XCTAssertEqual(Hours.blocks(weekday: 3).map(\.text), ["10:00am – 2:00pm", "5:00pm – 9:00pm"])
        XCTAssertEqual(Hours.blocks(weekday: 7), Hours.blocks(weekday: 0), "wraps to Sunday")
    }
}

final class SignupRulesTests: XCTestCase {
    private let today = CalendarDay(year: 2026, month: 11, day: 24)
    private let plans = DemoService.sampleJoinOptions().plans
    private let docs = DemoService.sampleJoinOptions().docs

    private func person(_ key: String, _ first: String, _ last: String, born: String) -> JoinPerson {
        JoinPerson(key: key, first: first, last: last, dob: CalendarDay(iso: born), gender: "")
    }

    func testPlanChoices() {
        let one = [person("p1", "Amina", "Khan", born: "1990-05-01")]
        XCTAssertEqual(SignupRules.planChoices(plans, people: one, cycle: "monthly", today: today).map(\.id),
                       ["demo_single_m", "demo_college_m"], "single plans, dearest first, as on the website")

        let couple = one + [person("p2", "Omar", "Khan", born: "1989-02-01")]
        XCTAssertEqual(SignupRules.planChoices(plans, people: couple, cycle: "monthly", today: today).map(\.id),
                       ["demo_fam2_m"], "the smallest family plan that fits")

        let family = couple + [person("p3", "Sara", "Khan", born: "2016-06-01")]
        XCTAssertEqual(SignupRules.planChoices(plans, people: family, cycle: "monthly", today: today).map(\.id),
                       ["demo_fam4_m"])
        XCTAssertEqual(SignupRules.planChoices(plans, people: family, cycle: "annual", today: today).map(\.id),
                       ["demo_fam4_a"])

        let threeAdults = couple + [person("p3", "Ali", "Khan", born: "1980-01-01")]
        XCTAssertTrue(SignupRules.planChoices(plans, people: threeAdults, cycle: "monthly", today: today).isEmpty)
        XCTAssertEqual(SignupRules.planProblem(plans.first { $0.id == "demo_fam4_m" }, plans: plans,
                                               people: threeAdults, today: today),
                       "Our family plans cover up to 2 adults. Adults beyond that sign up on their own.")

        XCTAssertEqual(SignupRules.planProblem(plans.first { $0.id == "demo_fam2_m" }, plans: plans, people: one, today: today),
                       "Family plans are for two or more people.")
        XCTAssertEqual(SignupRules.planProblem(plans.first { $0.id == "demo_single_m" }, plans: plans, people: couple, today: today),
                       "More than one person needs a family plan.")
        XCTAssertEqual(SignupRules.planProblem(plans.first { $0.id == "demo_fam4_m" }, plans: plans, people: couple, today: today),
                       "For these people the family plan is Family — 2 adults, no children.")
        XCTAssertEqual(SignupRules.planProblem(nil, plans: plans, people: one, today: today), "Choose a membership.")
    }

    func testNamesDigitsAndDates() {
        XCTAssertEqual(SignupRules.normName("Ana-María O'Neil"), "anamaraoneil")
        XCTAssertEqual(SignupRules.normName("محمد Ali"), "محمدali")
        XCTAssertEqual(SignupRules.digits("(419) 776-1933"), "4197761933")
        XCTAssertTrue(SignupRules.signerMatches("Amina B. Khan", first: "Amina", last: "Khan"))
        XCTAssertFalse(SignupRules.signerMatches("Someone Else", first: "Amina", last: "Khan"))
        XCTAssertTrue(SignupRules.emailLooksRight("a@b.co"))
        XCTAssertFalse(SignupRules.emailLooksRight("a@b"))
        XCTAssertFalse(SignupRules.emailLooksRight("a b@c.com"))
        XCTAssertEqual(SignupRules.ageLabel(30), "18+")
        XCTAssertEqual(SignupRules.ageLabel(15), "13–17")
        XCTAssertEqual(SignupRules.ageLabel(8), "Under 13")

        XCTAssertEqual(DateText.parseTypedDate("3/14/1988"), CalendarDay(year: 1988, month: 3, day: 14))
        XCTAssertEqual(DateText.parseTypedDate("03-14-1988"), CalendarDay(year: 1988, month: 3, day: 14))
        XCTAssertEqual(DateText.parseTypedDate("1988-03-14"), CalendarDay(year: 1988, month: 3, day: 14))
        XCTAssertNil(DateText.parseTypedDate("2/30/2000"), "no 30 February")
        XCTAssertNil(DateText.parseTypedDate("14/3/1988"), "US order: month first")
        XCTAssertNil(DateText.parseTypedDate("3/14/88"), "four-digit year")
        XCTAssertNil(DateText.parseTypedDate(""))
    }

    private func readyForm() -> JoinForm {
        var form = JoinForm()
        form.people = [person("p1", "Amina", "Khan", born: "1990-05-01"),
                       person("p2", "Omar", "Khan", born: "1989-02-01"),
                       person("p3", "Sara", "Khan", born: "2016-06-01")]
        form.phone = "(419) 555-0100"
        form.planID = "demo_fam4_m"
        form.signing["p1"] = JoinSigning(docs: ["waiver", "waiver_pool", "photo"], name: "Amina Khan")
        form.signing["p3"] = JoinSigning(docs: ["waiver", "waiver_pool"], relationship: "guardian")
        return form
    }

    func testAFormTheServerWouldTake() {
        XCTAssertEqual(SignupRules.problems(readyForm(), plans: plans, minAge: 18, today: today), [])
    }

    func testWhatTheServerWouldRefuse() {
        var form = readyForm()
        form.people[0].dob = CalendarDay(year: 2010, month: 1, day: 1)
        XCTAssertTrue(SignupRules.problems(form, plans: plans, minAge: 18, today: today, step: .people).contains(
            "The person filling in this form must be 18 or older. A parent or guardian can add you to their own sign-up."))

        form = readyForm()
        form.phone = "123"
        XCTAssertEqual(SignupRules.problems(form, plans: plans, minAge: 18, today: today, step: .people),
                       ["Add a phone number we can reach you on."])

        form = readyForm()
        form.people[1].dob = nil
        XCTAssertTrue(SignupRules.problems(form, plans: plans, minAge: 18, today: today, step: .people)
            .contains("Add a date of birth for Omar."))

        form = readyForm()
        form.signing["p1"]?.docs = ["waiver"]
        XCTAssertEqual(SignupRules.problems(form, plans: plans, minAge: 18, today: today),
                       ["Tick the Swimming Pool Waiver for Amina Khan."])

        form = readyForm()
        form.signing["p1"]?.name = "Someone Else"
        let problems = SignupRules.problems(form, plans: plans, minAge: 18, today: today)
        XCTAssertTrue(problems.contains("The typed name does not match Amina Khan. Each adult types their own full name."))
        XCTAssertTrue(problems.contains("For Sara Khan, the parent or guardian sending this form types their own name."))

        form = readyForm()
        form.signing["p3"] = nil
        XCTAssertTrue(SignupRules.problems(form, plans: plans, minAge: 18, today: today)
            .contains("Tick the Membership Authorization Release Form for Sara Khan."),
                      "a child is always signed for")
    }

    func testThePayloadIsInTheServersShape() throws {
        let payload = SignupRules.payload(readyForm(), docs: docs, today: today)
        XCTAssertEqual(payload.source, "ios")
        XCTAssertEqual(payload.plan_id, "demo_fam4_m")
        XCTAssertEqual(payload.people.map(\.key), ["p1", "p2", "p3"])
        XCTAssertEqual(payload.people[0].dob, "1990-05-01")
        XCTAssertEqual(payload.contact.phone, "(419) 555-0100")

        XCTAssertEqual(payload.signatures.map(\.person), ["p1", "p3"], "Omar signs at the desk later")
        XCTAssertEqual(payload.signatures[0].relationship, "self")
        XCTAssertEqual(payload.signatures[0].docs.map(\.doc_type), ["waiver", "waiver_pool", "photo"])
        XCTAssertEqual(payload.signatures[1].signer_name, "Amina Khan", "the parent signs for the child")
        XCTAssertEqual(payload.signatures[1].relationship, "guardian")
        XCTAssertEqual(payload.signatures[1].docs.first?.version, 1)

        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(payload)) as? [String: Any]
        XCTAssertEqual(Set(json?.keys ?? [:].keys),
                       ["source", "people", "contact", "emergency", "plan_id", "signatures"])
        let firstDoc = ((json?["signatures"] as? [[String: Any]])?.first?["docs"] as? [[String: Any]])?.first
        XCTAssertEqual(Set(firstDoc?.keys ?? [:].keys), ["doc_type", "version", "sha256"])
    }
}
