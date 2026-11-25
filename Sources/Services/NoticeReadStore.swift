import Foundation
import Observation

/// Which notices this phone has opened, so the unread dot clears once read.
@MainActor
@Observable
final class NoticeReadStore {
    private(set) var readIDs: Set<String>

    private let defaults: UserDefaults
    private static let key = "amcc-read"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.readIDs = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    func isRead(_ notice: Notice) -> Bool { readIDs.contains(notice.id) }

    func markRead(_ notice: Notice) {
        guard !readIDs.contains(notice.id) else { return }
        readIDs.insert(notice.id)
        defaults.set(Array(readIDs).sorted(), forKey: Self.key)
    }

    var unreadCount: Int {
        NoticeBoard.all.filter { !readIDs.contains($0.id) }.count
    }
}
