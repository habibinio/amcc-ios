import XCTest
@testable import AMCC

/// Decoding rows shaped exactly like PostgREST returns them for the web member
/// app's queries, and building the membership the screens print from them.
final class ModelDecodingTests: XCTestCase {
    private let today = CalendarDay(year: 2026, month: 11, day: 25)

    private func data(_ json: String) -> Data { Data(json.utf8) }

    private let memberJSON = """
    [{"id":"mb_abc123","fob_id":"30000142","first_name":"Aisha","last_name":"Rahman",
      "dob":"1988-03-14","status":"active","expiry":"2026-12-14","balance":0,
      "plan_id":null,"household_id":"hh_1"}]
    """

    private let householdJSON = """
    [{"id":"hh_1","name":"Rahman family","plan_id":"pl_fam4_m","status":"active","expiry":"2026-12-14"}]
    """

    // my_household_roster() returns the caller too; the app filters them out.
    private let rosterJSON = """
    [{"id":"mb_abc123","first_name":"Aisha","last_name":"Rahman","status":"active","expiry":"2026-12-14"},
     {"id":"mb_def456","first_name":"Yusuf","last_name":"Rahman","status":"active","expiry":null}]
    """

    private let planJSON = """
    [{"id":"pl_fam4_m","name":"Family — 2 adults + 1–2 children","price":75,"cycle":"monthly",
      "seat_limit":4,"adult_limit":2}]
    """

    private func member(_ json: String) throws -> MemberRow {
        try XCTUnwrap(Rows.decode([MemberRow].self, from: data(json)).first)
    }

    // MARK: - Decoding

    func testDecodesMemberRow() throws {
        let m = try member(memberJSON)
        XCTAssertEqual(m.id, "mb_abc123")
        XCTAssertEqual(m.fobID, "30000142")
        XCTAssertEqual(m.firstName, "Aisha")
        XCTAssertEqual(m.lastName, "Rahman")
        XCTAssertEqual(m.dob, "1988-03-14")
        XCTAssertEqual(m.balance?.value, 0)
        XCTAssertNil(m.planID)
        XCTAssertEqual(m.householdID, "hh_1")
    }

    func testEmptyResultMeansNotLinked() throws {
        XCTAssertTrue(try Rows.decode([MemberRow].self, from: data("[]")).isEmpty)
    }

    func testNumericBalanceAsStringOrNumber() throws {
        let asString = try member(#"[{"id":"m","balance":"96.5"}]"#)
        XCTAssertEqual(asString.balance?.value, 96.5)
        let asNumber = try member(#"[{"id":"m","balance":12.25}]"#)
        XCTAssertEqual(asNumber.balance?.value, 12.25)
        let asNull = try member(#"[{"id":"m","balance":null}]"#)
        XCTAssertNil(asNull.balance)
    }

    func testBadBalanceFailsLoudly() {
        XCTAssertThrowsError(try Rows.decode([MemberRow].self,
                                             from: data(#"[{"id":"m","balance":"lots"}]"#)))
    }

    func testExtraColumnsAreIgnored() throws {
        let m = try member(#"[{"id":"m","medical":"x","photo_ok":true,"enrolled_classes":[]}]"#)
        XCTAssertEqual(m.id, "m")
    }

    func testDecodesHouseholdRosterAndPlan() throws {
        let household = try XCTUnwrap(Rows.decode([HouseholdRow].self, from: data(householdJSON)).first)
        XCTAssertEqual(household.planID, "pl_fam4_m")
        let roster = try Rows.decode([RosterRow].self, from: data(rosterJSON))
        XCTAssertEqual(roster.count, 2)
        XCTAssertNil(roster[1].expiry)
        let plan = try XCTUnwrap(Rows.decode([PlanRow].self, from: data(planJSON)).first)
        XCTAssertEqual(plan.price?.value, 75)
        XCTAssertEqual(plan.seatLimit, 4)
        XCTAssertEqual(plan.adultLimit, 2)
    }

    func testColumnListsMatchCodingKeys() {
        XCTAssertEqual(MemberRow.columns,
                       "id,fob_id,first_name,last_name,dob,status,expiry,balance,plan_id,household_id")
        XCTAssertEqual(HouseholdRow.columns, "id,name,plan_id,status,expiry")
        XCTAssertEqual(PlanRow.columns, "id,name,price,cycle,seat_limit,adult_limit")
    }

    // MARK: - Building the membership

    private func familySnapshot() throws -> MembershipSnapshot {
        MembershipSnapshot.make(
            member: try member(memberJSON),
            household: try Rows.decode([HouseholdRow].self, from: data(householdJSON)).first,
            roster: try Rows.decode([RosterRow].self, from: data(rosterJSON)),
            plan: try Rows.decode([PlanRow].self, from: data(planJSON)).first)
    }

    func testFamilyMembership() throws {
        let s = try familySnapshot()
        XCTAssertEqual(s.name, "Aisha Rahman")
        XCTAssertEqual(s.cardCode, "30000142")
        XCTAssertEqual(s.cardNumberText, "3000 0142")
        XCTAssertEqual(s.plan?.shortName, "Family")
        XCTAssertEqual(s.plan?.priceText, "$75/mo")
        XCTAssertEqual(s.expiry, CalendarDay(year: 2026, month: 12, day: 14))
        XCTAssertEqual(s.standing, "Paid up")
        XCTAssertTrue(s.isPaidUp)
        XCTAssertEqual(s.others.map(\.name), ["Yusuf Rahman"], "the caller is not listed twice")
        XCTAssertEqual(s.cardPlanLine, "Family · 2 people")
        XCTAssertEqual(s.householdCountText, "2 of 4")
        XCTAssertEqual(s.addPersonRow?.title, "Add someone")
        XCTAssertEqual(s.addPersonRow?.detail, "2 of 4 places free")
        XCTAssertEqual(s.renewalText(today: today), "renews 14 Dec")
        XCTAssertEqual(s.planDetail(today: today), "$75/mo · renews 14 Dec")
        XCTAssertEqual(s.membershipLead, "Family membership")
        XCTAssertEqual(s.paymentTitle, "Nothing owed")
        XCTAssertEqual(s.ownLine(today: today), "Member 3000 0142 · Age 38")
    }

    func testHouseholdWinsOverMemberForPlanExpiryAndStatus() throws {
        let m = try member("""
        [{"id":"m1","first_name":"A","last_name":"B","status":"active","expiry":"2027-01-01",
          "balance":0,"plan_id":"pl_single_m","household_id":"hh_9"}]
        """)
        let h = try Rows.decode([HouseholdRow].self, from: data("""
        [{"id":"hh_9","name":"B","plan_id":"pl_fam2_a","status":"expired","expiry":"2026-10-01"}]
        """)).first
        XCTAssertEqual(MembershipSnapshot.planID(member: m, household: h), "pl_fam2_a")
        let s = MembershipSnapshot.make(member: m, household: h, roster: [], plan: nil)
        XCTAssertEqual(s.expiry, CalendarDay(year: 2026, month: 10, day: 1))
        XCTAssertEqual(s.status, "expired")
        XCTAssertEqual(s.standing, "Expired")
        XCTAssertFalse(s.isPaidUp)
        XCTAssertEqual(s.renewalText(today: today), "expired 1 Oct")
        // The plan row could not be read: the built-in catalogue fills in.
        XCTAssertEqual(s.plan?.priceText, "$600/yr")
    }

    func testEmptyHouseholdValuesFallBackToTheMember() throws {
        let m = try member(#"[{"id":"m1","plan_id":"pl_single_m","status":"pending","expiry":"2026-12-01"}]"#)
        let h = try Rows.decode([HouseholdRow].self,
                                from: data(#"[{"id":"h","plan_id":"","status":"","expiry":""}]"#)).first
        XCTAssertEqual(MembershipSnapshot.planID(member: m, household: h), "pl_single_m")
        let s = MembershipSnapshot.make(member: m, household: h, roster: [], plan: nil)
        XCTAssertEqual(s.status, "pending")
        XCTAssertEqual(s.expiry, CalendarDay(year: 2026, month: 12, day: 1))
    }

    func testBalanceDue() throws {
        let m = try member(#"[{"id":"m","first_name":"A","last_name":"B","status":"active","balance":"96.5"}]"#)
        let s = MembershipSnapshot.make(member: m, household: nil, roster: [], plan: nil)
        XCTAssertEqual(s.standing, "$96.50 due")
        XCTAssertEqual(s.paymentTitle, "$96.50 owed")
    }

    func testSinglePlanIsFull() throws {
        let m = try member(#"[{"id":"m","first_name":"A","last_name":"B","plan_id":"pl_single_m"}]"#)
        let s = MembershipSnapshot.make(member: m, household: nil, roster: [], plan: nil)
        XCTAssertEqual(s.plan?.name, "Single")
        XCTAssertEqual(s.householdCountText, "1 of 1")
        XCTAssertEqual(s.cardPlanLine, "Single · 1 person")
        XCTAssertEqual(s.addPersonRow?.title, "Your card is full")
        XCTAssertEqual(s.addPersonRow?.detail, "Your plan covers 1 — change plan for more")
    }

    func testNoPlanNoCardNoName() throws {
        let m = try member(#"[{"id":"m","first_name":null,"last_name":null,"fob_id":"  "}]"#)
        let s = MembershipSnapshot.make(member: m, household: nil, roster: [], plan: nil)
        XCTAssertEqual(s.name, "Member")
        XCTAssertNil(s.cardCode)
        XCTAssertEqual(s.cardNumberText, "No card yet")
        XCTAssertEqual(s.planTitle, "No plan on file")
        XCTAssertEqual(s.planShortName, "No plan")
        XCTAssertNil(s.addPersonRow)
        XCTAssertNil(s.renewalText(today: today))
        XCTAssertEqual(s.planDetail(today: today), "")
    }

    func testPlanRowFromDatabaseWinsAndUnlimitedSeats() throws {
        let plan = try Rows.decode([PlanRow].self, from: data("""
        [{"id":"pl_fam5_a","name":"Family — 2 adults + 3 or more children (13+)","price":"1010.00",
          "cycle":"annual","seat_limit":0,"adult_limit":null}]
        """)).first
        let m = try member(#"[{"id":"m","first_name":"A","last_name":"B","plan_id":"pl_fam5_a"}]"#)
        let s = MembershipSnapshot.make(member: m, household: nil, roster: [], plan: plan)
        XCTAssertEqual(s.plan?.priceText, "$1010/yr", "the database price, not the built-in 990")
        XCTAssertEqual(s.plan?.shortName, "Family")
        XCTAssertEqual(s.plan?.adultLimit, 2)
        XCTAssertNil(s.plan?.seats)
        XCTAssertEqual(s.householdCountText, "1 person")
        XCTAssertEqual(s.addPersonRow?.detail, "No limit on this plan")
    }

    func testUnknownPlanUsesFirstWordAsShortName() throws {
        let plan = try Rows.decode([PlanRow].self,
                                   from: data(#"[{"id":"pl_day","name":"Day pass","price":10,"cycle":"day"}]"#)).first
        let summary = PlanSummary(row: try XCTUnwrap(plan))
        XCTAssertEqual(summary.shortName, "Day")
        XCTAssertEqual(summary.priceText, "$10/day")
    }

    func testOfflineCopyKeepsTheHouseholdAndRoundTrips() throws {
        let s = try familySnapshot()
        let copy = s.offlineCopy
        XCTAssertEqual(copy.others, s.others, "the saved card reads the same as the live one")
        XCTAssertEqual(copy.cardCode, s.cardCode)
        let decoded = try JSONDecoder().decode(MembershipSnapshot.self,
                                               from: JSONEncoder().encode(copy))
        XCTAssertEqual(decoded, copy)
        XCTAssertEqual(decoded.cardPlanLine, "Family · 2 people")
        XCTAssertEqual(decoded.householdCountText, "2 of 4")
    }

    /// A card saved by the first version of the app has no household in it
    /// (and no householdKnown key): it must not claim "1 person" or "1 of 4".
    func testOlderSavedCardSaysLessAboutTheHousehold() throws {
        var old = try JSONSerialization.jsonObject(
            with: JSONEncoder().encode(try familySnapshot())) as? [String: Any] ?? [:]
        old["others"] = [Any]()
        old.removeValue(forKey: "householdKnown")
        let s = try JSONDecoder().decode(MembershipSnapshot.self,
                                         from: JSONSerialization.data(withJSONObject: old))
        XCTAssertNil(s.householdKnown)
        XCTAssertEqual(s.cardPlanLine, "Family")
        XCTAssertNil(s.householdCountText)
        XCTAssertNil(s.addPersonRow)
        XCTAssertEqual(s.cardNumberText, "3000 0142", "the card itself still shows")
    }

    func testOwnLineWithoutACardShowsStatus() throws {
        let m = try member(#"[{"id":"m","first_name":"A","last_name":"B","status":"pending"}]"#)
        let s = MembershipSnapshot.make(member: m, household: nil, roster: [], plan: nil)
        XCTAssertEqual(s.ownLine(today: today), "Pending")
    }
}
