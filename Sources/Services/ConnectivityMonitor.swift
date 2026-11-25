import Foundation
import Network
import Observation

/// Whether the phone has a network path, for the "No connection" bar.
@MainActor
@Observable
final class ConnectivityMonitor {
    private(set) var isOnline = true

    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { path in
            let online = path.status == .satisfied
            Task { @MainActor in
                self.isOnline = online
            }
        }
        monitor.start(queue: DispatchQueue(label: "org.amcc.member.connectivity"))
    }
}
