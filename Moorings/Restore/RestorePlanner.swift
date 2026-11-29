import CoreGraphics
import Foundation

struct RestoreAction: Equatable {
    let rule: WindowRule
    let window: VisibleWindow
    let target: WindowFrame
}

enum RestoreSkipReason: Equatable {
    case appNotRunning, noWindow, displayMissing, alreadyInPlace
}

struct RestoreSkip: Equatable {
    let rule: WindowRule
    let reason: RestoreSkipReason
}

struct RestorePlan: Equatable {
    let actions: [RestoreAction]
    let skipped: [RestoreSkip]
}

/// Everything the planner needs besides the rules: the profile's saved
/// display signature, the live displays and windows, and the running apps.
struct RestoreContext {
    let profileSignature: DisplayConfigurationSignature
    let currentSignature: DisplayConfigurationSignature
    let displays: [DisplayBoundsDescriptor]
    let windows: [VisibleWindow]
    let runningBundleIdentifiers: Set<String>
}

enum RestorePlanner {
    /// A window already this close (points, per component) to its target is
    /// left alone so a restore on an unchanged layout is a no-op.
    private static let tolerance: CGFloat = 1

    static func plan(rules: [WindowRule], context: RestoreContext) -> RestorePlan {
        let matched = matchWindows(to: rules, from: context.windows)
        var actions: [RestoreAction] = []
        var skipped: [RestoreSkip] = []

        for (index, rule) in rules.enumerated() {
            func skip(_ reason: RestoreSkipReason) {
                skipped.append(RestoreSkip(rule: rule, reason: reason))
            }
            guard context.runningBundleIdentifiers.contains(rule.bundleIdentifier) else {
                skip(.appNotRunning)
                continue
            }
            guard let window = matched[index] else {
                skip(.noWindow)
                continue
            }
            guard let target = targetFrame(for: rule, context: context) else {
                skip(.displayMissing)
                continue
            }
            if isWithinTolerance(window.frame, of: target) {
                skip(.alreadyInPlace)
            } else {
                actions.append(RestoreAction(rule: rule, window: window, target: target))
            }
        }
        return RestorePlan(actions: actions, skipped: skipped)
    }

    /// Rule index to window, from the shared matcher only. There is
    /// deliberately no title fallback: pattern rules exist only for apps that
    /// had several windows, so guessing could resize the wrong one, and
    /// wildcard rules already match any window of their app.
    private static func matchWindows(to rules: [WindowRule], from windows: [VisibleWindow]) -> [Int: VisibleWindow] {
        var result: [Int: VisibleWindow] = [:]
        let claims = SetupProfileBuilder.ruleIndicesClaimed(for: windows, rules: rules)
        for (windowIndex, ruleIndex) in claims.enumerated() {
            guard let ruleIndex else { continue }
            result[ruleIndex] = windows[windowIndex]
        }
        return result
    }

    private static func targetFrame(for rule: WindowRule, context: RestoreContext) -> WindowFrame? {
        guard let uuid = resolveDisplayUUID(for: rule, context: context) else { return nil }
        return DisplayRelativeFrameConverter.absoluteFrame(
            for: DisplayRelativeFrame(displayUUID: uuid, offsetFromDisplayOrigin: rule.position, size: rule.size),
            displays: context.displays
        )
    }

    /// The display UUID can change between sessions while the hardware stays
    /// the same, so a missing UUID is re-resolved through vendor/model/serial.
    /// Only a unique match counts: identical monitors often all report serial
    /// 0, and picking one would stack every screen's windows on it.
    private static func resolveDisplayUUID(for rule: WindowRule, context: RestoreContext) -> String? {
        func isConnected(_ uuid: String) -> Bool {
            context.displays.contains { $0.uuidString == uuid }
        }
        if isConnected(rule.targetDisplayUUID) {
            return rule.targetDisplayUUID
        }
        let savedDisplays = context.profileSignature.displays
        guard let saved = savedDisplays.first(where: { $0.uuidString == rule.targetDisplayUUID }) else {
            return nil
        }
        let candidates = context.currentSignature.displays.filter {
            $0.vendorNumber == saved.vendorNumber && $0.modelNumber == saved.modelNumber
                && $0.serialNumber == saved.serialNumber && isConnected($0.uuidString)
        }
        return candidates.count == 1 ? candidates[0].uuidString : nil
    }

    private static func isWithinTolerance(_ current: WindowFrame, of target: WindowFrame) -> Bool {
        abs(current.origin.x - target.origin.x) <= tolerance
            && abs(current.origin.y - target.origin.y) <= tolerance
            && abs(current.size.width - target.size.width) <= tolerance
            && abs(current.size.height - target.size.height) <= tolerance
    }
}
