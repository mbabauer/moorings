import Foundation
import os

/// Real `ProfileStoring` implementation: JSON-encoded profiles under
/// `~/Library/Application Support/<bundle-id>/profiles.json`.
///
/// **Atomicity.** Every write goes to a fresh temp file in the same
/// directory first, then is swapped into place via
/// `FileManager.replaceItemAt` (falling back to a plain move for the
/// first-ever save, when `profiles.json` doesn't exist yet). `profiles.json`
/// itself is never opened for in-place truncation/overwrite, so a crash
/// mid-write can only ever leave the old file intact or the new file fully
/// written — never a half-written one.
///
/// **Corruption recovery.** A JSON decode failure is logged, the bad file is
/// moved to a uniquely named `profiles.json.<UTC timestamp>-<suffix>.bak`
/// (an earlier backup is never overwritten), and `loadProfiles()` returns an
/// empty array rather than crashing or propagating the error further — this
/// is documented graceful degradation, not silent error swallowing (every
/// step is logged). A file with a newer `schemaVersion` than supported gets
/// the same preservation but a distinct log message, since it is not corrupt.
/// A file that exists but can't be read (permissions, I/O) is different: it
/// is left in place and `loadProfiles()` throws `ProfileStoreError.unreadable`,
/// so no caller mistakes it for "no profiles" and saves over it.
///
/// `directoryURL`/`fileManager` are injectable so tests can point this at an
/// isolated temp directory instead of mocking the filesystem — the
/// production default (`defaultDirectoryURL()`) is only ever used by the
/// real app.
///
/// **Concurrency contract.** This type has no internal serialization —
/// see `ProfileStoring`'s doc comment for the full contract callers must
/// uphold.
struct FileProfileStore: ProfileStoring {
    private let directoryURL: URL
    private let fileManager: FileManager
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "FileProfileStore")

    private var profilesFileURL: URL {
        directoryURL.appendingPathComponent("profiles.json")
    }

    /// Unique per call so repeated recoveries never clobber an earlier backup.
    private func makeBackupFileURL() -> URL {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withYear, .withMonth, .withDay, .withTime]
        formatter.timeZone = TimeZone(identifier: "UTC")
        let timestamp = formatter.string(from: Date())
        let suffix = UUID().uuidString.prefix(8)
        return directoryURL.appendingPathComponent("profiles.json.\(timestamp)-\(suffix).bak")
    }

    init(directoryURL: URL = FileProfileStore.defaultDirectoryURL(), fileManager: FileManager = .default) {
        self.directoryURL = directoryURL
        self.fileManager = fileManager
    }

    /// `<bundle-id>` is read from `Bundle.main.bundleIdentifier` rather than
    /// hardcoded, so this can't silently drift from
    /// whatever `PRODUCT_BUNDLE_IDENTIFIER` is actually set to (mirrors
    /// `LoggingSubsystem`'s reasoning).
    static func defaultDirectoryURL(fileManager: FileManager = .default) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let bundleID = Bundle.main.bundleIdentifier ?? "com.moorings.app"
        return base.appendingPathComponent(bundleID, isDirectory: true)
    }

    func loadProfiles() throws -> [DisplayConfigProfile] {
        guard fileManager.fileExists(atPath: profilesFileURL.path) else {
            // Expected first-launch state — nothing to log or recover from.
            return []
        }
        let data: Data
        do {
            data = try Data(contentsOf: profilesFileURL)
        } catch {
            logger.error(
                """
                profiles.json exists but could not be read: \(String(describing: error), privacy: .public). \
                Leaving it in place.
                """
            )
            // Unlike a corrupt file, an unreadable one is not set aside: it may be
            // fine once the I/O or permission problem clears, so callers must not
            // treat this as "no profiles" and save over it.
            throw ProfileStoreError.unreadable
        }
        do {
            return try JSONDecoder().decode(ProfileDocument.self, from: data).profiles
        } catch let ProfileDocumentError.unsupportedSchemaVersion(version) {
            logger.error(
                """
                profiles.json (schemaVersion \(version)) was written by a newer version of the app and was \
                set aside rather than treated as corrupt. Starting empty.
                """
            )
            recoverFromCorruption()
            return []
        } catch {
            logger.error(
                """
                profiles.json failed to decode: \(String(describing: error), privacy: .public). \
                Moving to a profiles.json.*.bak backup and starting empty.
                """
            )
            recoverFromCorruption()
            return []
        }
    }

    func save(profiles: [DisplayConfigProfile]) throws {
        try ensureDirectoryExists()
        let document = ProfileDocument(profiles: profiles)
        let data = try JSONEncoder().encode(document)
        try writeAtomically(data)
    }

    private func ensureDirectoryExists() throws {
        guard !fileManager.fileExists(atPath: directoryURL.path) else { return }
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    /// Write-to-temp-then-replace: `profiles.json` is never truncated in
    /// place. `replaceItemAt` handles the common "file already exists" case;
    /// its documented fallback for a missing destination is a plain move,
    /// but the explicit `moveItem` fallback here covers that path
    /// defensively without depending on that documented-but-unenforced
    /// behavior. On total failure the orphaned temp file is best-effort
    /// cleaned up before re-throwing the real error. A hard crash between the
    /// temp write and the replace can still orphan a `.profiles-<uuid>.tmp`
    /// file (each save uses a fresh UUID, so nothing reclaims it); if that
    /// ever matters, a best-effort sweep of stale temp files at startup is the fix.
    private func writeAtomically(_ data: Data) throws {
        let tempURL = directoryURL.appendingPathComponent(".profiles-\(UUID().uuidString).tmp")
        try data.write(to: tempURL, options: .atomic)
        do {
            _ = try fileManager.replaceItemAt(profilesFileURL, withItemAt: tempURL)
        } catch {
            do {
                try fileManager.moveItem(at: tempURL, to: profilesFileURL)
            } catch {
                try? fileManager.removeItem(at: tempURL)
                throw error
            }
        }
    }

    private func recoverFromCorruption() {
        let backupURL = makeBackupFileURL()
        do {
            try fileManager.moveItem(at: profilesFileURL, to: backupURL)
            logger.notice("profiles.json moved to \(backupURL.lastPathComponent, privacy: .public)")
        } catch {
            logger.error(
                """
                Failed to move profiles.json to \(backupURL.lastPathComponent, privacy: .public): \
                \(String(describing: error), privacy: .public)
                """
            )
        }
    }
}
