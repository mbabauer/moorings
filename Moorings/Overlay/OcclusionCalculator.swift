import CoreGraphics

enum VisibleRegion: Equatable {
    case unknown
    case visible([CGRect])
}

enum OcclusionCalculator {
    /// CG layer of the setup overlays (`.floating`). Windows at or above it (Dock,
    /// menu bar, Control Center) already draw over the overlay, and the Dock keeps
    /// a full-screen alpha-1 window at layer 20, so only lower layers can occlude.
    static let overlayLayer = Int(CGWindowLevelForKey(.floatingWindow))

    static func visibleRegions(
        targets: [(processIdentifier: pid_t, frame: WindowFrame)],
        stack: [WindowStackEntry],
        ownProcessIdentifier: pid_t,
        matchTolerance: CGFloat = 2
    ) -> [VisibleRegion] {
        let matches = matchedStackIndices(targets: targets, stack: stack, tolerance: matchTolerance)
        return zip(targets, matches).map { target, match in
            guard let match else { return .unknown }
            let frame = CGRect(origin: target.frame.origin, size: target.frame.size)
            let occluders = stack[..<match].filter {
                $0.ownerProcessIdentifier != ownProcessIdentifier
                    && (0..<overlayLayer).contains($0.layer) && !$0.bounds.isEmpty
            }
            let visible = occluders.reduce([frame]) { RectRegion.subtracting($1.bounds, from: $0) }
            return .visible(visible)
        }
    }

    /// Index into `targets` of the frontmost tracked window, or nil when the
    /// frontmost eligible stack entry (layer 0, not ours) matches no target.
    static func frontmostTargetIndex(
        targets: [(processIdentifier: pid_t, frame: WindowFrame)],
        stack: [WindowStackEntry],
        ownProcessIdentifier: pid_t,
        matchTolerance: CGFloat = 2
    ) -> Int? {
        guard let front = stack.firstIndex(where: {
            $0.layer == 0 && $0.ownerProcessIdentifier != ownProcessIdentifier
        }) else { return nil }
        let matches = matchedStackIndices(targets: targets, stack: stack, tolerance: matchTolerance)
        return matches.firstIndex { $0 == front }
    }

    /// Stack index matched to each target (nil when none). Each stack entry is
    /// claimed once so two windows of one process resolve to distinct entries.
    /// The closest entry wins (ties go to the frontmost) so near-identical sibling
    /// windows don't swap entries just because of stack order.
    private static func matchedStackIndices(
        targets: [(processIdentifier: pid_t, frame: WindowFrame)],
        stack: [WindowStackEntry],
        tolerance: CGFloat
    ) -> [Int?] {
        var claimed = Set<Int>()
        return targets.map { target in
            let frame = CGRect(origin: target.frame.origin, size: target.frame.size)
            var best: (index: Int, distance: CGFloat)?
            for index in stack.indices where !claimed.contains(index)
                && stack[index].ownerProcessIdentifier == target.processIdentifier
                && isClose(stack[index].bounds, frame, tolerance: tolerance) {
                let distance = distance(stack[index].bounds, frame)
                // Strict comparison keeps the earlier (frontmost) entry on ties.
                if distance < (best?.distance ?? .infinity) {
                    best = (index, distance)
                }
            }
            if let best {
                claimed.insert(best.index)
            }
            return best?.index
        }
    }

    private static func distance(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
        abs(lhs.origin.x - rhs.origin.x) + abs(lhs.origin.y - rhs.origin.y)
            + abs(lhs.width - rhs.width) + abs(lhs.height - rhs.height)
    }

    private static func isClose(_ lhs: CGRect, _ rhs: CGRect, tolerance: CGFloat) -> Bool {
        abs(lhs.origin.x - rhs.origin.x) <= tolerance
            && abs(lhs.origin.y - rhs.origin.y) <= tolerance
            && abs(lhs.width - rhs.width) <= tolerance
            && abs(lhs.height - rhs.height) <= tolerance
    }
}
