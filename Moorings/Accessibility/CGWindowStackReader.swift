import CoreGraphics
import Foundation

struct WindowStackEntry: Equatable {
    let windowNumber: CGWindowID
    let ownerProcessIdentifier: pid_t
    let layer: Int
    /// 0...1; fully transparent windows are filtered out before they reach the stack.
    let alpha: Double
    /// CG global coordinates, top-left origin (same space as AX frames).
    let bounds: CGRect
}

protocol WindowStackReading {
    /// On-screen windows, frontmost first.
    func frontToBackStack() -> [WindowStackEntry]
}

struct CGWindowStackReader: WindowStackReading {
    /// Only number, pid, layer and bounds are read. kCGWindowName is the one key that
    /// needs Screen Recording permission, so never reading it keeps that permission
    /// out of scope.
    func frontToBackStack() -> [WindowStackEntry] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return Self.entries(from: list)
    }

    private static let minimumVisibleAlpha = 0.01

    static func entries(from infoList: [[String: Any]]) -> [WindowStackEntry] {
        infoList.compactMap { info in
            guard let number = info[kCGWindowNumber as String] as? Int,
                  let pid = info[kCGWindowOwnerPID as String] as? Int,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  let boundsInfo = info[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsInfo as CFDictionary) else { return nil }
            // Missing alpha counts as opaque; a transparent window neither occludes nor is "frontmost".
            let alpha = (info[kCGWindowAlpha as String] as? Double) ?? 1
            guard alpha > Self.minimumVisibleAlpha else { return nil }
            return WindowStackEntry(
                windowNumber: CGWindowID(truncatingIfNeeded: number),
                ownerProcessIdentifier: pid_t(truncatingIfNeeded: pid),
                layer: layer,
                alpha: alpha,
                bounds: bounds
            )
        }
    }
}
