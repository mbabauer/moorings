import Foundation

enum ProfileStoreError: Error, Equatable {
    /// profiles.json exists but its bytes could not be read.
    case unreadable
}
