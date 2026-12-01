import Foundation

enum AppVersion {
    /// "AMCC 1.0.0 (12)", plus the server on any build that is not the live one.
    static var line: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        var line = "AMCC \(short) (\(build))"
        if let server = AppConfig.serverName(), server.lowercased() != "production" {
            line += " · \(server) server"
        }
        return line
    }
}
