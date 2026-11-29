import Foundation

/// A saved window layout for one display configuration: which display set
/// must be present (`signature`) and where each tracked app's window
/// belongs (`windowRules`).
///
/// `signature` reuses `DisplayConfigurationSignature` (the whole display
/// set) and, through it, the per-display `DisplaySignature`, rather than a
/// profile-specific copy. Parallel types would fork display identity into
/// two drifting representations; one type keeps a single source of truth,
/// per AGENTS.md's "Display identity" hard constraints.
struct DisplayConfigProfile: Equatable, Codable {
    let id: UUID
    let name: String
    let signature: DisplayConfigurationSignature
    let windowRules: [WindowRule]

    init(
        id: UUID = UUID(),
        name: String,
        signature: DisplayConfigurationSignature,
        windowRules: [WindowRule]
    ) {
        self.id = id
        self.name = name
        self.signature = signature
        self.windowRules = windowRules
    }
}
