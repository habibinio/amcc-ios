import Foundation
import Network
import Observation

/// Whether the phone has a network path, for the "No connection" bar.
@MainActor
@Observable
final class ConnectivityMonitor {
    private(set) var isOnline = true

    private let monitor = NWPathMonitor()

    /// `forcedOffline` is demo mode's "no signal" screen only.
    init(forcedOffline: Bool = false) {
        if forcedOffline {
            isOnline = false
            return
        }
        monitor.pathUpdateHandler = { path in
            let online = path.status == .satisfied
            Task { @MainActor in
                self.isOnline = online
            }
        }
        monitor.start(queue: DispatchQueue(label: "org.amcc.member.connectivity"))
    }
}
