import Foundation

/// The root JSON object persisted to `profiles.json`: a `schemaVersion`
/// alongside the actual profile data, so a future format change has
/// somewhere obvious to hook in a migration rather than guessing the shape
/// of an un-versioned file.
struct ProfileDocument: Codable {
    /// Bump this whenever `DisplayConfigProfile`/`WindowRule`'s on-disk
    /// shape changes in a way that isn't forward-compatible, and add a
    /// corresponding case to `migrateProfiles` below.
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let profiles: [DisplayConfigProfile]

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case profiles
    }

    init(profiles: [DisplayConfigProfile]) {
        schemaVersion = Self.currentSchemaVersion
        self.profiles = profiles
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let storedVersion = try container.decode(Int.self, forKey: .schemaVersion)
        profiles = try Self.migrateProfiles(storedVersion: storedVersion, container: container)
        schemaVersion = Self.currentSchemaVersion
    }

    /// Single seam for schema migrations. Only version 1 exists today, so
    /// this is a direct decode with no transformation. When the schema
    /// changes, add a `case` here that maps the older shape into today's
    /// `DisplayConfigProfile` array — this switch is the obvious, single
    /// place to add that logic rather than scattering version checks across
    /// call sites.
    private static func migrateProfiles(
        storedVersion: Int,
        container: KeyedDecodingContainer<CodingKeys>
    ) throws -> [DisplayConfigProfile] {
        switch storedVersion {
        case currentSchemaVersion:
            try container.decode([DisplayConfigProfile].self, forKey: .profiles)
        default:
            // No prior schema versions exist yet, so an unrecognized version
            // (a newer app's file being read by an older build, or genuine
            // corruption) can't be migrated. Treat it as a decode failure —
            // `FileProfileStore` routes this through the same
            // corruption-recovery path as a malformed JSON payload.
            throw ProfileDocumentError.unsupportedSchemaVersion(storedVersion)
        }
    }
}

enum ProfileDocumentError: Error, Equatable {
    case unsupportedSchemaVersion(Int)
}
