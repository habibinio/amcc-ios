import Foundation

/// One Codable value kept in a file in Application Support: protected until
/// the phone is first unlocked, and left out of iCloud and computer backups.
struct SavedFile<Value: Codable> {
    let fileName: String

    private var fileURL: URL? {
        guard let folder = try? FileManager.default.url(for: .applicationSupportDirectory,
                                                         in: .userDomainMask,
                                                         appropriateFor: nil,
                                                         create: true) else { return nil }
        return folder.appendingPathComponent(fileName)
    }

    func save(_ value: Value) {
        guard var url = fileURL, let data = try? JSONEncoder().encode(value) else { return }
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
        } catch {
            // Nothing saved: the screen still shows while online.
        }
    }

    func load() -> Value? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    func clear() {
        guard let url = fileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// The member's own card, kept on the phone so it still shows, and still
/// scans, in a corridor with no signal: the card, who is on it (names and
/// status only) and the last-known standing. Removed on sign-out: a shared
/// phone must not keep someone's card.
struct CardCache {
    /// Demo mode uses a file of its own.
    var fileName = "my-card.json"

    private var file: SavedFile<MembershipSnapshot> { SavedFile(fileName: fileName) }

    func save(_ snapshot: MembershipSnapshot) { file.save(snapshot.offlineCopy) }
    func load() -> MembershipSnapshot? { file.load() }
    func clear() { file.clear() }
}

/// The centre's calendar as last loaded, so Schedule still shows with no
/// signal. Public information, so it is kept across sign-out.
struct CalendarCache {
    var fileName = "calendar.json"

    private var file: SavedFile<CalendarData> { SavedFile(fileName: fileName) }

    func save(_ data: CalendarData) { file.save(data) }
    func load() -> CalendarData? { file.load() }
    func clear() { file.clear() }
}

/// The notices last shown, so the Notices tab is not empty with no signal.
/// Removed on sign-out with the card.
struct NoticeCache {
    var fileName = "my-notices.json"

    private var file: SavedFile<[Notice]> { SavedFile(fileName: fileName) }

    func save(_ notices: [Notice]) { file.save(notices) }
    func load() -> [Notice]? { file.load() }
    func clear() { file.clear() }
}
