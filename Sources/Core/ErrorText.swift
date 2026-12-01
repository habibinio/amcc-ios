import Foundation

/// The words shown when something goes wrong, matching the web app.
enum ErrorText {
    static let offline = "No connection. Try again when you are online."
    static let couldNotLoad = "Could not load your membership. Try again."
    static let badLogin = "Email or password is incorrect."
    static let signInFailed = "Sign-in failed."
    static let needBoth = "Enter your email and password."

    /// The sign-in error line under the form.
    static func signIn(_ error: Error) -> String {
        if NetworkErrors.isOffline(error) { return offline }
        // Supabase answers a wrong password with "Invalid login credentials"
        // (error code invalid_credentials). Look in both the readable message
        // and the raw description, since how the error type prints itself has
        // changed between supabase-swift releases.
        let haystack = (readableMessage(error) ?? "") + " " + String(describing: error)
        if haystack.range(of: "invalid login credentials", options: .caseInsensitive) != nil
            || haystack.contains("invalid_credentials") {
            return badLogin
        }
        return readableMessage(error) ?? signInFailed
    }

    static let resetEmail = "Please enter the email address on your account."
    static let resetLimited = "Too many reset emails were asked for just now. Wait a few minutes, then try again, or ask at the front desk."
    static let resetFailed = "Could not send the reset email. Try again, or ask at the front desk."

    /// The error line on "Reset your password".
    static func passwordReset(_ error: Error) -> String {
        if NetworkErrors.isOffline(error) { return offline }
        switch error as? PasswordReset.Failure {
        case .rateLimited?: return resetLimited
        case .refused(let message?)?: return message
        default: return resetFailed
        }
    }

    /// A message written for people, if the error carries one.
    static func readableMessage(_ error: Error) -> String? {
        if let described = (error as? LocalizedError)?.errorDescription,
           !described.trimmingCharacters(in: .whitespaces).isEmpty {
            return described
        }
        let ns = error as NSError
        if let text = ns.userInfo[NSLocalizedDescriptionKey] as? String, !text.isEmpty {
            return text
        }
        return nil
    }
}

/// Errors the app's own service layer raises.
enum ServiceError: Error, Equatable {
    /// The server has no such function yet (e.g. request_account_deletion()
    /// before its migration is applied). The screen offers another way.
    case notOnServer
}

enum ServerErrors {
    /// PostgREST answers a call to a function it does not know with code
    /// PGRST202 (HTTP 404); Postgres itself says 42883 (undefined function).
    static func isMissingFunction(code: String?, httpStatus: Int?) -> Bool {
        code == "PGRST202" || code == "42883" || httpStatus == 404
    }
}

enum NetworkErrors {
    /// True when the request failed for want of a connection, as opposed to
    /// the server saying no. Looks through wrapped (underlying) errors too.
    static func isOffline(_ error: Error) -> Bool {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut,
                 .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed,
                 .internationalRoamingOff, .dataNotAllowed, .callIsActive,
                 .secureConnectionFailed:
                return true
            default:
                return false
            }
        }
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            return isOffline(URLError(URLError.Code(rawValue: ns.code)))
        }
        if let underlying = ns.userInfo[NSUnderlyingErrorKey] as? Error {
            return isOffline(underlying)
        }
        return false
    }
}
