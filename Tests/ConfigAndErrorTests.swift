import XCTest
@testable import AMCC

final class AppConfigTests: XCTestCase {
    /// A fake JWT carrying only a role claim. Not a real key.
    private func fakeJWT(role: String) -> String {
        let payload = Data(#"{"role":"\#(role)"}"#.utf8).base64EncodedString()
            .replacingOccurrences(of: "=", with: "")
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
        return "eyJhbGciOiJIUzI1NiJ9.\(payload).not-a-signature"
    }

    func testFullURL() throws {
        let config = try AppConfig.parse(url: "https://abc.supabase.co", key: fakeJWT(role: "anon")).get()
        XCTAssertEqual(config.supabaseURL.absoluteString, "https://abc.supabase.co")
    }

    func testBareHostGetsHTTPS() throws {
        let config = try AppConfig.parse(url: " abc.supabase.co ", key: " key ").get()
        XCTAssertEqual(config.supabaseURL.absoluteString, "https://abc.supabase.co")
        XCTAssertEqual(config.anonKey, "key")
    }

    func testMissingOrUnexpandedValues() {
        XCTAssertEqual(AppConfig.parse(url: nil, key: "k"), .failure(.missingURL))
        XCTAssertEqual(AppConfig.parse(url: "", key: "k"), .failure(.missingURL))
        XCTAssertEqual(AppConfig.parse(url: "$(SUPABASE_URL)", key: "k"), .failure(.missingURL))
        XCTAssertEqual(AppConfig.parse(url: "abc.supabase.co", key: ""), .failure(.missingKey))
        XCTAssertEqual(AppConfig.parse(url: "abc.supabase.co", key: "$(SUPABASE_ANON_KEY)"), .failure(.missingKey))
    }

    func testPlainHTTPIsRefused() {
        XCTAssertEqual(AppConfig.parse(url: "http://abc.supabase.co", key: "k"), .failure(.badURL))
    }

    func testSecretKeysAreRefused() {
        XCTAssertEqual(AppConfig.parse(url: "abc.supabase.co", key: fakeJWT(role: "service_role")),
                       .failure(.secretKey))
        XCTAssertEqual(AppConfig.parse(url: "abc.supabase.co", key: "sb_secret_abc123"),
                       .failure(.secretKey))
        XCTAssertNoThrow(try AppConfig.parse(url: "abc.supabase.co", key: "sb_publishable_abc123").get())
        XCTAssertFalse(AppConfig.isSecretKey(fakeJWT(role: "anon")))
        XCTAssertFalse(AppConfig.isSecretKey("not.a.jwt"))
    }
}

final class ErrorTextTests: XCTestCase {
    private struct Localized: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Prints its message only through String(describing:), like an enum error.
    private enum APIError: Error {
        case api(message: String)
    }

    private struct Opaque: Error {}

    func testOfflineErrors() {
        XCTAssertTrue(NetworkErrors.isOffline(URLError(.notConnectedToInternet)))
        XCTAssertTrue(NetworkErrors.isOffline(URLError(.timedOut)))
        XCTAssertTrue(NetworkErrors.isOffline(NSError(domain: NSURLErrorDomain, code: NSURLErrorNetworkConnectionLost)))
        let wrapped = NSError(domain: "Auth", code: 1,
                              userInfo: [NSUnderlyingErrorKey: URLError(.cannotFindHost)])
        XCTAssertTrue(NetworkErrors.isOffline(wrapped))
        XCTAssertFalse(NetworkErrors.isOffline(URLError(.badServerResponse)))
        XCTAssertFalse(NetworkErrors.isOffline(Opaque()))
    }

    func testSignInMessages() {
        XCTAssertEqual(ErrorText.signIn(URLError(.notConnectedToInternet)),
                       "No connection. Try again when you are online.")
        XCTAssertEqual(ErrorText.signIn(Localized(message: "Invalid login credentials")),
                       "Email or password is incorrect.")
        XCTAssertEqual(ErrorText.signIn(APIError.api(message: "Invalid login credentials")),
                       "Email or password is incorrect.")
        XCTAssertEqual(ErrorText.signIn(Localized(message: "Email not confirmed")), "Email not confirmed")
        XCTAssertEqual(ErrorText.signIn(Opaque()), "Sign-in failed.")
    }
}

final class PasswordResetTests: XCTestCase {
    private let production = URL(string: "https://mnfphphvplzlhgcoincb.supabase.co")!
    private let staging = URL(string: "https://prmqhjnjflqfixdtfdak.supabase.co")!

    func testProductionLinkLandsOnThePortal() {
        XCTAssertEqual(PasswordReset.redirect(for: production), "https://amcc-portal.netlify.app/")
        XCTAssertNil(PasswordReset.redirect(for: staging), "staging uses its own Site URL")
    }

    func testRequestIsTheServersRecoverCallWithoutPKCE() throws {
        let request = try PasswordReset.request(server: production, anonKey: "eyJ.test.key", email: "a@b.co")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.absoluteString,
                       "https://mnfphphvplzlhgcoincb.supabase.co/auth/v1/recover?redirect_to=https://amcc-portal.netlify.app/")
        XCTAssertEqual(request.value(forHTTPHeaderField: "apikey"), "eyJ.test.key")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer eyJ.test.key")
        let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
        XCTAssertEqual(body?["email"] as? String, "a@b.co")
        XCTAssertNil(body?["code_challenge"], "no PKCE: the link must work in any browser")

        let stagingRequest = try PasswordReset.request(server: staging, anonKey: "sb_publishable_x", email: "a@b.co")
        XCTAssertEqual(stagingRequest.url?.absoluteString, "https://prmqhjnjflqfixdtfdak.supabase.co/auth/v1/recover")
        XCTAssertNil(stagingRequest.value(forHTTPHeaderField: "Authorization"), "a publishable key is not a JWT")
    }

    func testServerAnswers() {
        XCTAssertNoThrow(try PasswordReset.check(status: 200, body: Data("{}".utf8)))
        XCTAssertThrowsError(try PasswordReset.check(status: 429, body: Data())) { error in
            XCTAssertEqual(error as? PasswordReset.Failure, .rateLimited)
            XCTAssertEqual(ErrorText.passwordReset(error), ErrorText.resetLimited)
        }
        XCTAssertThrowsError(try PasswordReset.check(status: 400, body: Data(#"{"msg":"Unable to validate email address: invalid format"}"#.utf8))) { error in
            XCTAssertEqual(ErrorText.passwordReset(error), "Unable to validate email address: invalid format")
        }
        XCTAssertThrowsError(try PasswordReset.check(status: 500, body: Data("oops".utf8))) { error in
            XCTAssertEqual(error as? PasswordReset.Failure, .refused(nil))
            XCTAssertEqual(ErrorText.passwordReset(error), ErrorText.resetFailed)
        }
        XCTAssertEqual(ErrorText.passwordReset(URLError(.notConnectedToInternet)), ErrorText.offline)
    }
}