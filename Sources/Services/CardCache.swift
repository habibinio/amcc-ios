import Foundation

/// The member's own card, kept on the phone so it still shows, and still
/// scans, in a corridor with no signal: the card, who is on it (names and
/// status only) and the last-known standing. Removed on sign-out: a shared
/// phone must not keep someone's card.
struct CardCache {
    /// Demo mode uses a file of its own.
    var fileName = "my-card.json"

    private var fileURL: URL? {
        guard let folder = try? FileManager.default.url(for: .applicationSupportDirectory,
                                                         in: .userDomainMask,
                                                         appropriateFor: nil,
                                                         create: true) else { return nil }
        return folder.appendingPathComponent(fileName)
    }

    func save(_ snapshot: MembershipSnapshot) {
        guard var url = fileURL,
              let data = try? JSONEncoder().encode(snapshot.offlineCopy) else { return }
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
        } catch {
            // A card that cannot be saved still shows while online.
        }
    }

    func load() -> MembershipSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(MembershipSnapshot.self, from: data)
    }

    func clear() {
        guard let url = fileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
