import CoreGraphics
import Foundation

/// A single per-app window placement rule within a `DisplayConfigProfile`:
/// which app, optionally which window (disambiguated by title), which
/// display it belongs on, and where/how big it should be.
///
/// `position`/`size` are stored as plain `Double` x/y/w/h fields rather than
/// `CGPoint`/`CGSize` directly — `CGPoint`/`CGSize`'s
/// `Codable` shape is an SDK implementation detail we don't want a persisted
/// on-disk file format to depend on for schema stability/portability.
struct WindowRule: Equatable, Codable {
    let bundleIdentifier: String
    let matchTitleRegex: String?
    let targetDisplayUUID: String
    let positionX: Double
    let positionY: Double
    let width: Double
    let height: Double
    let shouldBeRunning: Bool
    let launchIfMissing: Bool

    /// Convenience view of `positionX`/`positionY` for call sites that work
    /// in `CGPoint`/`CGSize` terms (AX geometry, overlay placement). Not
    /// part of the persisted representation — see the type-level comment.
    var position: CGPoint {
        CGPoint(x: positionX, y: positionY)
    }

    var size: CGSize {
        CGSize(width: width, height: height)
    }

    init(
        bundleIdentifier: String,
        matchTitleRegex: String? = nil,
        targetDisplayUUID: String,
        position: CGPoint,
        size: CGSize,
        shouldBeRunning: Bool,
        launchIfMissing: Bool
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.matchTitleRegex = matchTitleRegex
        self.targetDisplayUUID = targetDisplayUUID
        positionX = position.x
        positionY = position.y
        width = size.width
        height = size.height
        self.shouldBeRunning = shouldBeRunning
        self.launchIfMissing = launchIfMissing
    }
}
