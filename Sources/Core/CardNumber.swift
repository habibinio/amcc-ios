import Foundation

/// The member's card number is `members.fob_id`. The web app prints it as
/// "3000 0142" and both barcodes encode the same digits with no space.
enum CardNumber {
    private static let digits = Set("0123456789")

    /// What the scanner reads: the stored code with all whitespace removed,
    /// or nil when there is no code yet.
    static func payload(_ raw: String?) -> String? {
        let compact = String((raw ?? "").filter { !$0.isWhitespace })
        return compact.isEmpty ? nil : compact
    }

    /// How the number is printed: "3000 0142" for the 8-digit AMCC format,
    /// anything else (a legacy GymInsight code, letters) exactly as stored.
    static func display(_ raw: String?) -> String? {
        guard let code = payload(raw) else { return nil }
        guard code.count == 8, code.allSatisfy({ digits.contains($0) }) else { return code }
        return "\(code.prefix(4)) \(code.suffix(4))"
    }

    static func isAllDigits(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { digits.contains($0) }
    }
}
