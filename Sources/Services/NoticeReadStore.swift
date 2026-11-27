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

    /// Whether a notice gets the "new" look: recent and not opened yet.
    func isUnread(_ notice: Notice, today: CalendarDay) -> Bool {
        notice.isNew(today: today) && !isRead(notice)
    }

    /// The count on the Notices tab: shown notices that still look new.
    func unreadCount(_ notices: [Notice], today: CalendarDay) -> Int {
        NoticeBoard.current(notices, today: today).filter { isUnread($0, today: today) }.count
    }
}
