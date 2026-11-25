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
