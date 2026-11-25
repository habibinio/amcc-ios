import XCTest
@testable import AMCC

final class CardNumberTests: XCTestCase {
    func testEightDigitsPrintInTwoGroups() {
        XCTAssertEqual(CardNumber.display("30000142"), "3000 0142")
    }

    func testAlreadySpacedNumberIsTheSameNumber() {
        XCTAssertEqual(CardNumber.display("3000 0142"), "3000 0142")
        XCTAssertEqual(CardNumber.payload("3000 0142"), "30000142")
    }

    func testOtherCodesPrintAsStored() {
        XCTAssertEqual(CardNumber.display("12345"), "12345")
        XCTAssertEqual(CardNumber.display("GI-0042"), "GI-0042")
        XCTAssertEqual(CardNumber.display("123456789"), "123456789")
    }

    func testNoCode() {
        XCTAssertNil(CardNumber.payload(nil))
        XCTAssertNil(CardNumber.payload(""))
        XCTAssertNil(CardNumber.payload(" \n"))
        XCTAssertNil(CardNumber.display(nil))
    }

    func testBarcodeEncodesThePrintedNumber() {
        let printed = CardNumber.display("30000142")!
        XCTAssertEqual(printed.replacingOccurrences(of: " ", with: ""), CardNumber.payload("30000142"))
    }
}

/// The same checks as the web app's ?selftest, against the published Code 128 tables.
final class Code128Tests: XCTestCase {
    func testPatternTableIsComplete() {
        XCTAssertEqual(Code128.patterns.count, 107)
        XCTAssertTrue(Code128.patterns.allSatisfy { $0.count == 11 })
        XCTAssertEqual(Set(Code128.patterns).count, 107, "every pattern is distinct")
        XCTAssertEqual(Code128.patterns[104], "11010010000", "Start B")
        XCTAssertEqual(Code128.patterns[105], "11010011100", "Start C")
        XCTAssertEqual(Code128.patterns[106], "11000111010", "Stop")
    }

    /// Every Code 128 character is 3 bars and 3 spaces, starting with a bar,
    /// each 1 to 4 modules, with an even number of bar modules. A typo in the
    /// table almost always breaks one of these.
    func testEveryPatternHasCode128Structure() {
        for (value, pattern) in Code128.patterns.enumerated() {
            var runs: [(bit: Character, length: Int)] = []
            for bit in pattern {
                if let last = runs.last, last.bit == bit {
                    runs[runs.count - 1].length += 1
                } else {
                    runs.append((bit, 1))
                }
            }
            XCTAssertEqual(runs.count, 6, "value \(value): six elements")
            XCTAssertEqual(runs.first?.bit, "1", "value \(value): starts with a bar")
            XCTAssertTrue(runs.allSatisfy { (1...4).contains($0.length) }, "value \(value): widths 1-4")
            let barModules = runs.filter { $0.bit == "1" }.reduce(0) { $0 + $1.length }
            XCTAssertEqual(barModules % 2, 0, "value \(value): even bar parity")
        }
    }

    /// "30000142" -> Start C (105), pairs 30 00 01 42,
    /// check (105 + 30·1 + 0·2 + 1·3 + 42·4) mod 103 = 100.
    func testEightDigitNumberUsesSubsetC() throws {
        let symbol = try XCTUnwrap(Code128.encode("30000142"))
        XCTAssertEqual(symbol.codeSet, .c)
        XCTAssertEqual(symbol.values, [105, 30, 0, 1, 42, 100, 106])
        XCTAssertEqual(symbol.moduleCount, 11 * 6 + 13, "subset C: 79 modules, not 123")
        XCTAssertTrue(symbol.bits.hasPrefix(Code128.patterns[105]))
        let p = Code128.patterns
        XCTAssertEqual(String(symbol.bits.dropFirst(11).prefix(44)), p[30] + p[0] + p[1] + p[42])
        XCTAssertEqual(String(symbol.bits.dropFirst(55).prefix(11)), p[100], "check value 100")
        XCTAssertTrue(symbol.bits.hasSuffix("1100011101011"), "ends with the full stop pattern")
        XCTAssertEqual(symbol.bars.count, 3 * 6 + 4)
    }

    /// A legacy number with an odd length or letters falls back to subset B.
    func testOddLengthUsesSubsetB() throws {
        let symbol = try XCTUnwrap(Code128.encode("12345"))
        XCTAssertEqual(symbol.codeSet, .b)
        XCTAssertTrue(symbol.bits.hasPrefix(Code128.patterns[104]))
        XCTAssertEqual(symbol.moduleCount, 11 * 7 + 13)
        // 104 + 17·1 + 18·2 + 19·3 + 20·4 + 21·5 = 399; 399 mod 103 = 90
        XCTAssertEqual(symbol.values, [104, 17, 18, 19, 20, 21, 90, 106])
    }

    func testLettersUseSubsetB() throws {
        let symbol = try XCTUnwrap(Code128.encode("GI42"))
        XCTAssertEqual(symbol.codeSet, .b)
        XCTAssertEqual(symbol.values.dropFirst().prefix(4).map { $0 }, [39, 41, 20, 18])
    }

    func testUnencodableText() {
        XCTAssertNil(Code128.encode(""))
        XCTAssertNil(Code128.encode("caf\u{E9}"), "é is outside printable ASCII")
        XCTAssertNil(Code128.encode("tab\there"))
    }

    func testBarsCoverExactlyTheDarkModules() throws {
        let symbol = try XCTUnwrap(Code128.encode("30000142"))
        let fromBars = symbol.bars.reduce(0) { $0 + $1.count }
        XCTAssertEqual(fromBars, symbol.bits.filter { $0 == "1" }.count)
        XCTAssertEqual(symbol.bars.first?.lowerBound, 0)
        XCTAssertEqual(symbol.bars.last?.upperBound, symbol.moduleCount)
    }
}
