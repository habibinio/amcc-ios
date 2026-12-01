import Foundation

/// "Forgot password?": the same reset email the staff portal sends.
///
/// The app asks the server (`POST /auth/v1/recover`) without a PKCE code
/// challenge, so the email's link carries the reset in the address itself and
/// works in any browser, as the portal's own reset link does. The link opens
/// the portal, which asks for the new password; the member then signs in
/// here with it. Nothing new is needed on the server.
enum PasswordReset {
    /// The live portal: where the production server's reset link lands, the
    /// same address the portal's own "Forgot password?" asks for.
    static let portal = "https://amcc-portal.netlify.app/"
    static let productionRef = "mnfphphvplzlhgcoincb"

    /// The portal for the production server; nil (the server's own Site URL)
    /// for staging, which has no public portal of its own.
    static func redirect(for server: URL) -> String? {
        guard let host = server.host?.lowercased() else { return nil }
        return host.hasPrefix(productionRef + ".") ? portal : nil
    }

    /// The request, built apart from sending it so the tests can read it.
    static func request(server: URL, anonKey: String, email: String) throws -> URLRequest {
        guard var parts = URLComponents(url: server.appendingPathComponent("auth/v1/recover"),
                                        resolvingAgainstBaseURL: false) else { throw URLError(.badURL) }
        if let target = redirect(for: server) {
            parts.queryItems = [URLQueryItem(name: "redirect_to", value: target)]
        }
        guard let url = parts.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        // A legacy anon key is a JWT and goes in Authorization too, as
        // supabase-js sends it; a new-style publishable key does not.
        if !anonKey.hasPrefix("sb_") {
            request.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(["email": email])
        return request
    }

    enum Failure: Error, Equatable {
        /// HTTP 429: the server's limit on reset emails.
        case rateLimited
        /// Any other refusal, with the server's own words when it gave some.
        case refused(String?)
    }

    /// Throws unless the server accepted the request. The server answers 200
    /// whether or not an account has that email, so nobody can use this to
    /// find out who has one.
    static func check(status: Int, body: Data) throws {
        if (200..<300).contains(status) { return }
        if status == 429 { throw Failure.rateLimited }
        var message: String?
        if let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
            for key in ["msg", "message", "error_description"] {
                if let text = object[key] as? String,
                   !text.trimmingCharacters(in: .whitespaces).isEmpty {
                    message = text
                    break
                }
            }
        }
        throw Failure.refused(message)
    }
}
