import Foundation

/// Pure rules for turning setup-mode lock state into saved window rules.
enum SetupProfileBuilder {
    private static let defaultProfileName = "Display setup"

    /// An exact-title regex, or `nil` when the window has no usable title.
    static func titlePattern(for title: String?) -> String? {
        guard let title, !title.isEmpty else { return nil }
        return "^" + NSRegularExpression.escapedPattern(for: title) + "$"
    }

    static func profile(for signature: DisplayConfigurationSignature,
                        in profiles: [DisplayConfigProfile]) -> DisplayConfigProfile? {
        profiles.first { $0.signature.stableID == signature.stableID }
    }

    /// Whether each window (same order as `windows`) is governed by one of `rules`.
    static func lockedFlags(for windows: [VisibleWindow], rules: [WindowRule]) -> [Bool] {
        ruleIndicesClaimed(for: windows, rules: rules).map { $0 != nil }
    }

    static func updatedRules(
        existing: [WindowRule],
        states: [TrackedWindowState],
        displays: [DisplayBoundsDescriptor]
    ) -> [WindowRule] {
        let claims = ruleIndicesClaimed(for: states.map(\.window), rules: existing)
        let claimed = Set(claims.compactMap(\.self))
        var result = existing.indices.filter { !claimed.contains($0) }.map { existing[$0] }

        var bundleCounts: [String: Int] = [:]
        for state in states {
            bundleCounts[state.window.bundleIdentifier, default: 0] += 1
        }

        for (state, claim) in zip(states, claims) where state.isLocked {
            let window = state.window
            let frame = window.frame
            guard let relative = DisplayRelativeFrameConverter.relativeFrame(for: frame, displays: displays) else {
                // No displays to be relative to: keep the old rule rather than lose it.
                if let claim {
                    result.append(existing[claim])
                }
                continue
            }
            let isAmbiguous = bundleCounts[window.bundleIdentifier, default: 0] > 1
            // Setup only edits placement; per-rule options the user chose elsewhere survive.
            let previous = claim.map { existing[$0] }
            result.append(WindowRule(
                bundleIdentifier: window.bundleIdentifier,
                matchTitleRegex: isAmbiguous ? titlePattern(for: window.title) : nil,
                targetDisplayUUID: relative.displayUUID,
                position: relative.offsetFromDisplayOrigin,
                size: relative.size,
                shouldBeRunning: previous?.shouldBeRunning ?? true,
                launchIfMissing: previous?.launchIfMissing ?? false
            ))
        }
        return result
    }

    static func upsert(
        rules: [WindowRule],
        signature: DisplayConfigurationSignature,
        into profiles: [DisplayConfigProfile]
    ) -> [DisplayConfigProfile] {
        var result = profiles
        if let index = result.firstIndex(where: { $0.signature.stableID == signature.stableID }) {
            let old = result[index]
            result[index] = DisplayConfigProfile(id: old.id, name: old.name, signature: signature, windowRules: rules)
        } else if !rules.isEmpty {
            let names = signature.displays.compactMap(\.localizedName)
            let name = names.isEmpty ? defaultProfileName : names.joined(separator: " + ")
            result.append(DisplayConfigProfile(name: name, signature: signature, windowRules: rules))
        }
        return result
    }

    // MARK: Matching

    /// Result is parallel to `windows`: the index into `rules` of the rule each
    /// window claims, or nil. Pattern rules are matched first so a wildcard
    /// never steals a window a pattern rule governs; each rule is claimed at
    /// most once, so extra windows of an app stay unclaimed.
    static func ruleIndicesClaimed(for windows: [VisibleWindow], rules: [WindowRule]) -> [Int?] {
        // An invalid pattern is simply absent, so it never matches.
        let regexes: [Int: NSRegularExpression] = Dictionary(uniqueKeysWithValues: rules.indices.compactMap { index in
            rules[index].matchTitleRegex
                .flatMap { try? NSRegularExpression(pattern: $0) }
                .map { (index, $0) }
        })
        var claims = [Int?](repeating: nil, count: windows.count)
        var taken = Set<Int>()

        for patternPass in [true, false] {
            for (windowIndex, window) in windows.enumerated() where claims[windowIndex] == nil {
                let match = rules.indices.first { ruleIndex in
                    guard !taken.contains(ruleIndex), rules[ruleIndex].bundleIdentifier == window.bundleIdentifier,
                          (rules[ruleIndex].matchTitleRegex != nil) == patternPass else { return false }
                    guard patternPass else { return true }
                    guard let title = window.title, let regex = regexes[ruleIndex] else { return false }
                    return regex.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)) != nil
                }
                if let match {
                    claims[windowIndex] = match
                    taken.insert(match)
                }
            }
        }
        return claims
    }
}
