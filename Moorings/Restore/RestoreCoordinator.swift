import ApplicationServices
import Foundation
import os

protocol WindowFrameApplying {
    /// `true` when all writes succeeded.
    func apply(_ frame: WindowFrame, to window: VisibleWindow) -> Bool
}

struct RestoreSummary: Equatable {
    let applied: Int
    let failed: Int
    let skipped: [RestoreSkip]
}

enum RestoreResult: Equatable {
    case setupActive, disabled, noProfile, ambiguous(count: Int), restored(RestoreSummary)

    /// Case name and counts only; `String(describing:)` would dump window
    /// rules, including title regexes, into the log.
    var logSummary: String {
        switch self {
        case .setupActive: "setupActive"
        case .disabled: "disabled"
        case .noProfile: "noProfile"
        case let .ambiguous(count): "ambiguous count=\(count)"
        case let .restored(summary):
            "restored applied=\(summary.applied) failed=\(summary.failed) skipped=\(summary.skipped.count)"
        }
    }
}

@MainActor
protocol WindowRestoring: AnyObject {
    @discardableResult func restoreNow() -> RestoreResult
    @discardableResult func restore(for signature: DisplayConfigurationSignature) -> RestoreResult
}

@MainActor
final class RestoreCoordinator: WindowRestoring {
    private let store: ProfileStoring
    private let profileMatcher: ProfileMatching
    private let displayReader: DisplayConfigurationReading
    private let boundsProvider: DisplayBoundsProviding
    private let enumerator: VisibleWindowEnumerating
    private let runningApplications: RunningApplicationProviding
    private let applier: WindowFrameApplying
    private let isSetupActive: () -> Bool
    private let isEnabled: Bool
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "RestoreCoordinator")

    init(
        store: ProfileStoring,
        profileMatcher: ProfileMatching,
        displayReader: DisplayConfigurationReading,
        boundsProvider: DisplayBoundsProviding,
        enumerator: VisibleWindowEnumerating,
        runningApplications: RunningApplicationProviding,
        applier: WindowFrameApplying,
        isSetupActive: @escaping () -> Bool,
        isEnabled: Bool = true
    ) {
        self.store = store
        self.profileMatcher = profileMatcher
        self.displayReader = displayReader
        self.boundsProvider = boundsProvider
        self.enumerator = enumerator
        self.runningApplications = runningApplications
        self.applier = applier
        self.isSetupActive = isSetupActive
        self.isEnabled = isEnabled
    }

    @discardableResult
    func restoreNow() -> RestoreResult {
        guard isEnabled else { return .disabled }
        let displays = displayReader.currentDisplaySignatures()
        // An empty display list has no meaningful signature to match against.
        guard !displays.isEmpty else { return .noProfile }
        return restore(for: DisplayConfigurationSignature(displays: displays))
    }

    @discardableResult
    func restore(for signature: DisplayConfigurationSignature) -> RestoreResult {
        guard isEnabled else { return .disabled }
        // Restoring mid-setup would fight the user's own window edits.
        guard !isSetupActive() else { return .setupActive }
        // An unreadable store has nothing usable to restore from; treat it as no profile.
        guard let profiles = try? store.loadProfiles() else { return .noProfile }
        switch profileMatcher.match(signature: signature, against: profiles) {
        case .noMatch:
            return .noProfile
        case let .ambiguous(profiles):
            return .ambiguous(count: profiles.count)
        case let .matched(profile):
            return .restored(apply(profile, currentSignature: signature))
        }
    }

    private func apply(_ profile: DisplayConfigProfile,
                       currentSignature: DisplayConfigurationSignature) -> RestoreSummary {
        let running = Set(runningApplications.allRunningApplications().compactMap(\.bundleIdentifier))
        let plan = RestorePlanner.plan(
            rules: profile.windowRules,
            context: RestoreContext(
                profileSignature: profile.signature,
                currentSignature: currentSignature,
                displays: boundsProvider.currentDisplayBounds(),
                windows: enumerator.visibleWindows(),
                runningBundleIdentifiers: running
            )
        )
        for skip in plan.skipped {
            let reason = String(describing: skip.reason)
            logger.notice("Skipped \(skip.rule.bundleIdentifier, privacy: .public): \(reason, privacy: .public)")
        }
        var applied = 0
        var failed = 0
        for action in plan.actions {
            if applier.apply(action.target, to: action.window) {
                applied += 1
            } else {
                failed += 1
                logger.error("Restore failed for \(action.rule.bundleIdentifier, privacy: .public)")
            }
        }
        logger.notice(
            """
            Restore finished: applied \(applied, privacy: .public), failed \(failed, privacy: .public), \
            skipped \(plan.skipped.count, privacy: .public)
            """
        )
        return RestoreSummary(applied: applied, failed: failed, skipped: plan.skipped)
    }
}

struct AXWindowFrameApplier: WindowFrameApplying {
    private let makeController: (AXUIElement) -> WindowGeometryControlling

    init(makeController: @escaping (AXUIElement) -> WindowGeometryControlling) {
        self.makeController = makeController
    }

    init(permissionMonitor: AccessibilityPermissionMonitoring) {
        self.init { AXWindowGeometryController(element: $0, permissionMonitor: permissionMonitor) }
    }

    func apply(_ frame: WindowFrame, to window: VisibleWindow) -> Bool {
        WindowGeometrySequencer.apply(frame, using: makeController(window.element)).allWritesSucceeded
    }
}
