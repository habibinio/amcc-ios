import Foundation

/// The centre's live web pages the app links to (all on the member portal).
/// They open in an in-app browser sheet, so the member stays in the app.
enum WebPage: String, CaseIterable, Identifiable {
    case help, contact, privacy, terms, privacyChoices

    static let site = "https://amcc-portal.netlify.app"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .help: return "Help"
        case .contact: return "Contact"
        case .privacy: return "Privacy Policy"
        case .terms: return "Terms"
        case .privacyChoices: return "Your privacy choices"
        }
    }

    var path: String {
        switch self {
        case .help: return "/help/"
        case .contact: return "/contact/"
        case .privacy: return "/legal/privacy/"
        case .terms: return "/legal/terms/"
        case .privacyChoices: return "/privacy-choices/"
        }
    }

    var url: URL { URL(string: Self.site + path)! }
}

/// A web page shown in the in-app browser sheet.
struct OpenPage: Identifiable, Equatable {
    let url: URL
    var id: String { url.absoluteString }

    init(_ page: WebPage) { url = page.url }
    init(url: URL) { self.url = url }
}

/// A mailto: link with every character outside the unreserved set
/// percent-encoded, so "&", "+" or "=" in a name cannot break the subject or
/// body (URLComponents leaves those alone in query values).
enum MailLink {
    static func url(to address: String, subject: String, body: String) -> URL? {
        URL(string: "mailto:\(address)?subject=\(encode(subject))&body=\(encode(body))")
    }

    static func encode(_ text: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        // alphanumerics includes non-ASCII letters; keep only ASCII unencoded.
        return text.unicodeScalars.map { scalar -> String in
            if scalar.isASCII && allowed.contains(scalar) { return String(scalar) }
            return String(scalar).utf8.map { String(format: "%%%02X", $0) }.joined()
        }.joined()
    }

    /// The fallback when the app cannot file a deletion request itself: an
    /// email to the centre that says who is asking.
    static func deletionRequest(name: String?, cardNumber: String?) -> URL? {
        var lines = ["Please delete my AMCC account (my app login and my membership record).", ""]
        if let name = nonEmpty(name) { lines.append("Name: \(name)") }
        if let cardNumber = nonEmpty(cardNumber) { lines.append("Member number: \(cardNumber)") }
        lines.append("")
        lines.append("Sent from the AMCC iPhone app.")
        return url(to: Centre.email,
                   subject: "Please delete my AMCC account",
                   body: lines.joined(separator: "\n"))
    }
}
