import XCTest
import UIKit
@testable import AMCC

/// A missing font fails silently on iOS: the text just falls back to Apple's
/// font. These catch that before anyone sees it.
final class FontTests: XCTestCase {
    func testEveryPortalFaceIsRegistered() {
        for face in Fonts.allFaces {
            XCTAssertNotNil(UIFont(name: face, size: 12),
                            "\(face) did not load: check Resources/Fonts and UIAppFonts in Config/Info.plist")
        }
    }

    func testInfoPlistListsEveryFontFile() {
        let listed = Bundle.main.object(forInfoDictionaryKey: "UIAppFonts") as? [String] ?? []
        XCTAssertEqual(listed.count, Fonts.allFaces.count)
        for file in listed {
            XCTAssertNotNil(Bundle.main.url(forResource: file, withExtension: nil), "\(file) is not in the app")
        }
    }

    func testTheLicencesShipWithTheFonts() {
        XCTAssertNotNil(Bundle.main.url(forResource: "InstrumentSans-OFL", withExtension: "txt"))
        XCTAssertNotNil(Bundle.main.url(forResource: "Merriweather-OFL", withExtension: "txt"))
    }

    func testWeightsPickTheirFaces() {
        XCTAssertEqual(Fonts.face(.regular), "InstrumentSans-Regular")
        XCTAssertEqual(Fonts.face(.light), "InstrumentSans-Regular")
        XCTAssertEqual(Fonts.face(.medium), "InstrumentSans-Medium")
        XCTAssertEqual(Fonts.face(.semibold), "InstrumentSans-SemiBold")
        XCTAssertEqual(Fonts.face(.bold), "InstrumentSans-Bold")
        XCTAssertEqual(Fonts.face(.heavy), "InstrumentSans-Bold")
    }

    func testTextStylesKeepApplesSizes() {
        XCTAssertEqual(Fonts.size(.body), 17)
        XCTAssertEqual(Fonts.size(.subheadline), 15)
        XCTAssertEqual(Fonts.size(.footnote), 13)
        XCTAssertEqual(Fonts.size(.caption2), 11)
        XCTAssertEqual(Fonts.size(.title2), 22)
    }
}
