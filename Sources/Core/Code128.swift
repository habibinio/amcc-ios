import Foundation

/// Code 128, ported line for line from the web member app's encoder, so the
/// phone app prints exactly the symbol the front-desk scanner already reads.
///
/// An even-length, all-digit number (the 8-digit AMCC card) uses subset C,
/// two digits per symbol: 79 modules wide instead of 123, so the bars are
/// wider on the same screen. Anything else (odd length, letters, a legacy
/// code) uses subset B.
///
/// Why not CICode128BarcodeGenerator: Core Image does not document which
/// subset it picks, and the desk is set up for what the web app prints. Doing
/// it here also makes the symbol testable bit for bit. The QR code does use
/// Core Image (see BarcodeImages).
enum Code128 {
    enum CodeSet: Equatable { case b, c }

    struct Symbol: Equatable {
        let codeSet: CodeSet
        /// Start, data values, check value, stop.
        let values: [Int]
        /// "1" = bar module, "0" = space module, including the stop pattern's
        /// two final bar modules. No quiet zone.
        let bits: String

        var moduleCount: Int { bits.count }

        /// Each bar as a range of module indexes, for drawing.
        var bars: [Range<Int>] {
            var result: [Range<Int>] = []
            var start: Int?
            for (i, bit) in bits.enumerated() {
                if bit == "1" {
                    if start == nil { start = i }
                } else if let s = start {
                    result.append(s..<i)
                    start = nil
                }
            }
            if let s = start { result.append(s..<bits.count) }
            return result
        }
    }

    static let startB = 104
    static let startC = 105
    static let stop = 106

    /// The 107 symbol patterns (values 0...106), 11 modules each.
    static let patterns: [String] = """
    11011001100 11001101100 11001100110 10010011000 10010001100 10001001100
    10011001000 10011000100 10001100100 11001001000 11001000100 11000100100
    10110011100 10011011100 10011001110 10111001100 10011101100 10011100110
    11001110010 11001011100 11001001110 11011100100 11001110100 11101101110
    11101001100 11100101100 11100100110 11101100100 11100110100 11100110010
    11011011000 11011000110 11000110110 10100011000 10001011000 10001000110
    10110001000 10001101000 10001100010 11010001000 11000101000 11000100010
    10110111000 10110001110 10001101110 10111011000 10111000110 10001110110
    11101110110 11010001110 11000101110 11011101000 11011100010 11011101110
    11101011000 11101000110 11100010110 11101101000 11101100010 11100011010
    11101111010 11001000010 11110001010 10100110000 10100001100 10010110000
    10010000110 10000101100 10000100110 10110010000 10110000100 10011010000
    10011000010 10000110100 10000110010 11000010010 11001010000 11110111010
    11000010100 10001111010 10100111100 10010111100 10010011110 10111100100
    10011110100 10011110010 11110100100 11110010100 11110010010 11011011110
    11011110110 11110110110 10101111000 10100011110 10001011110 10111101000
    10111100010 11110101000 11110100010 10111011110 10111101110 11101011110
    11110101110 11010000100 11010010000 11010011100 11000111010
    """.split(whereSeparator: { $0.isWhitespace }).map(String.init)

    /// Encodes `text`, or returns nil when it is empty or has a character
    /// subset B cannot carry (outside printable ASCII).
    static func encode(_ text: String) -> Symbol? {
        guard !text.isEmpty else { return nil }
        let chars = Array(text)
        let useC = chars.count % 2 == 0 && CardNumber.isAllDigits(text)

        var data: [Int] = []
        if useC {
            var i = 0
            while i < chars.count {
                guard let pair = Int(String(chars[i...(i + 1)])) else { return nil }
                data.append(pair)
                i += 2
            }
        } else {
            for scalar in text.unicodeScalars {
                let value = Int(scalar.value) - 32
                guard (0...95).contains(value) else { return nil }
                data.append(value)
            }
        }

        let start = useC ? startC : startB
        var sum = start
        for (i, value) in data.enumerated() { sum += value * (i + 1) }
        let values = [start] + data + [sum % 103, stop]
        let bits = values.map { patterns[$0] }.joined() + "11"   // + the stop's two end bars
        return Symbol(codeSet: useC ? .c : .b, values: values, bits: bits)
    }
}
