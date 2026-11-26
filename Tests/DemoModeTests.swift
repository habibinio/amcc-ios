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
        XCTAssertNotNil(Timetable.day(weekday: clock.weekday, hour: clock.hour).live)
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
