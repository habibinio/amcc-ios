import Foundation

/// The two server values, read from Info.plist (which gets them from
/// Config/Config.local.xcconfig at build time).
struct AppConfig: Equatable {
    let supabaseURL: URL
    let anonKey: String

    enum Problem: Error, Equatable {
        case missingURL
        case badURL
        case missingKey
        case secretKey

        /// Shown on the launch screen of a build that cannot reach the server.
        var message: String {
            switch self {
            case .missingURL, .missingKey:
                return "This build has no server settings. Add Config/Config.local.xcconfig (see Config.example.xcconfig) and build again."
            case .badURL:
                return "The server address in this build is not a valid https address."
            case .secretKey:
                return "This build carries a secret server key, which must never ship in an app. Use the public anon key."
            }
        }
    }

    /// "Staging" or "Production", from AMCC_SERVER_NAME in Config/Debug.xcconfig
    /// or Config/Release.xcconfig. About shows it unless it is Production, so
    /// nobody mistakes a test build for the live one.
    static func serverName(_ bundle: Bundle = .main) -> String? {
        guard let name = (bundle.object(forInfoDictionaryKey: "AMCCServerName") as? String)?
            .trimmingCharacters(in: .whitespaces),
              !name.isEmpty, !name.contains("$(") else { return nil }
        return name
    }

    static func fromBundle(_ bundle: Bundle = .main) -> Result<AppConfig, Problem> {
        parse(url: bundle.object(forInfoDictionaryKey: "AMCCSupabaseURL") as? String,
              key: bundle.object(forInfoDictionaryKey: "AMCCSupabaseAnonKey") as? String)
    }

    /// Accepts "https://ref.supabase.co" or a bare "ref.supabase.co". Refuses
    /// an empty or unexpanded "$(SUPABASE_URL)" value, plain http, and any key
    /// that is a service_role or secret key.
    static func parse(url rawURL: String?, key rawKey: String?) -> Result<AppConfig, Problem> {
        let urlText = (rawURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let key = (rawKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        guard !urlText.isEmpty, !urlText.contains("$(") else { return .failure(.missingURL) }
        let withScheme = urlText.contains("://") ? urlText : "https://" + urlText
        guard let parts = URLComponents(string: withScheme),
              parts.scheme?.lowercased() == "https",
              let host = parts.host, !host.isEmpty,
              let url = parts.url else { return .failure(.badURL) }

        guard !key.isEmpty, !key.contains("$(") else { return .failure(.missingKey) }
        if isSecretKey(key) { return .failure(.secretKey) }

        return .success(AppConfig(supabaseURL: url, anonKey: key))
    }

    /// True for a new-style secret key, or a JWT whose role claim is service_role.
    static func isSecretKey(_ key: String) -> Bool {
        if key.hasPrefix("sb_secret_") { return true }
        let parts = key.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return false }
        var base64 = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        guard let data = Data(base64Encoded: base64),
              let object = try? JSONSerialization.jsonObject(with: data),
              let claims = object as? [String: Any] else { return false }
        return (claims["role"] as? String) == "service_role"
    }
}
