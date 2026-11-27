import XCTest
@testable import AMCC

final class DemoModeTests: XCTestCase {
    func testNormalLaunchIsNeverDemo() {
        XCTAssertNil(DemoLaunch(arguments: ["/app/AMCC"]))
        XCTAssertNil(DemoLaunch(arguments: ["/app/AMCC", "-AMCCDemo"]))
        XCTAssertNil(DemoLaunch(arguments: ["/app/AMCC", "-AMCCDemo", "NO"]))
        XCTAssertNil(DemoLaunch(arguments: ["/app/AMCC", "-AMCCDemoScreen", "notLinked"]))
    }

    func testDemoScreensFromArguments() {
        XCTAssertEqual(DemoLaunch(arguments: ["x", "-AMCCDemo", "YES"])?.screen, .home)
        XCTAssertEqual(DemoLaunch(arguments: ["x", "-AMCCDemo", "1", "-AMCCDemoScreen", "notLinked"])?.screen, .notLinked)
        XCTAssertEqual(DemoLaunch(arguments: ["x", "-AMCCDemo", "true", "-AMCCDemoScreen", "signin"])?.screen, .signIn)
        XCTAssertEqual(DemoLaunch(arguments: ["x", "-AMCCDemo", "YES", "-AMCCDemoScreen", "nonsense"])?.screen, .home)
        XCTAssertEqual(DemoLaunch(arguments: ["x", "-AMCCDemo", "YES", "-AMCCDemoScreen", "loadfailed"])?.screen, .loadFailed)
    }

    func testTheSampleTagIsOnUnlessTurnedOff() {
        XCTAssertEqual(DemoLaunch(arguments: ["x", "-AMCCDemo", "YES"])?.showsTag, true)
        XCTAssertEqual(DemoLaunch(arguments: ["x", "-AMCCDemo", "YES", "-AMCCDemoTag", "YES"])?.showsTag, true)
        XCTAssertEqual(DemoLaunch(arguments: ["x", "-AMCCDemo", "YES", "-AMCCDemoTag", "NO"])?.showsTag, false)
        XCTAssertNil(DemoLaunch(arguments: ["x", "-AMCCDemoTag", "NO"]), "the tag flag alone is not a demo")
    }

    /// The could-not-load screen: the first load fails, "Try again" works.
    @MainActor
    func testTheLoadFailedDemoRecovers() async throws {
        let demo = try XCTUnwrap(DemoLaunch(arguments: ["x", "-AMCCDemo", "YES", "-AMCCDemoScreen", "loadFailed"]))
        let service = DemoService(demo, savedCard: CardCache(fileName: "demo-test-card.json"))
        do {
            _ = try await service.loadMembership()
            XCTFail("the first load fails")
        } catch {}
        let second = try await service.loadMembership()
        if case .linked = second {} else { XCTFail("the second load works") }
        CardCache(fileName: "demo-test-card.json").clear()
    }

    /// The unit tests' host app is launched without the demo arguments, so
    /// the real clock and the real sign-in are in use.
    func testTheTestHostIsNotInDemo() {
        XCTAssertNil(DemoLaunch.current)
        XCTAssertNil(AppClock.pinned)
    }

    func testDemoClockIsTuesdayEveningInToledo() {
        let clock = CentreClock(date: DemoLaunch.pinnedNow)
        XCTAssertEqual(clock.today, CalendarDay(year: 2026, month: 11, day: 24))
        XCTAssertEqual(clock.weekday, 2)
        XCTAssertEqual(clock.hour, 17.5)
        XCTAssertFalse(Schedule.nowAndNext(on: clock.today, at: clock.hour, in: DemoService.sampleCalendar(today: clock.today)).isEmpty, "something is on in the demo")
    }

    func testSampleHouseholdIsObviouslySample() throws {
        let m = try DemoService.sampleMembership(cardIssued: true)
        XCTAssertEqual(m.name, "Sample Member")
        XCTAssertEqual(m.others.map(\.name), ["Sample Partner", "Sample Child"])
        XCTAssertEqual(m.peopleCount, 3)
        XCTAssertEqual(m.householdCountText, "3 of 4")
        XCTAssertEqual(m.cardNumberText, "1234 5678")
        XCTAssertNotNil(Code128.encode(m.cardCode ?? ""))
        XCTAssertEqual(m.standing, "Paid up")
        XCTAssertEqual(m.planShortName, "Family")

        XCTAssertNil(try DemoService.sampleMembership(cardIssued: false).cardCode)
    }
}
