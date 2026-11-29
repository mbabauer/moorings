import Foundation
import os

@MainActor protocol SetupOverlayManaging: AnyObject {
    var isRunning: Bool { get }

    /// `isInitiallyLocked` is called synchronously, once per window, before `start` returns.
    func start(windows: [VisibleWindow], isInitiallyLocked: (VisibleWindow) -> Bool)
    /// Tears the overlays down; `currentStates()` is empty afterwards.
    func stop()
    func currentStates() -> [TrackedWindowState]
}

/// Lets `SetupSession` be tested with a fake manager.
extension SetupOverlayManager: SetupOverlayManaging {}

/// One setup-mode run: enter shows the overlays pre-marked from the saved
/// profile; exit persists the user's lock choices into that profile.
@MainActor final class SetupSession {
    enum EnterResult: Equatable { case started(windowCount: Int), noWindows, alreadyActive }
    enum ExitResult: Equatable { case saved(lockedCount: Int), unchanged, notActive, noDisplays, displaysChanged,
                                      saveFailed, loadFailed
    }

    private(set) var isActive = false
    private var enteredSignature: DisplayConfigurationSignature?

    private let store: ProfileStoring
    private let displayReader: DisplayConfigurationReading
    private let boundsProvider: DisplayBoundsProviding
    private let enumerator: VisibleWindowEnumerating
    private let overlayManager: SetupOverlayManaging
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "SetupSession")

    init(
        store: ProfileStoring,
        displayReader: DisplayConfigurationReading,
        boundsProvider: DisplayBoundsProviding,
        enumerator: VisibleWindowEnumerating,
        overlayManager: SetupOverlayManaging
    ) {
        self.store = store
        self.displayReader = displayReader
        self.boundsProvider = boundsProvider
        self.enumerator = enumerator
        self.overlayManager = overlayManager
    }

    func enter() -> EnterResult {
        guard !isActive else { return .alreadyActive }
        let windows = enumerator.visibleWindows()
        guard !windows.isEmpty else { return .noWindows }

        let signature = DisplayConfigurationSignature(displays: displayReader.currentDisplaySignatures())
        // Best effort: an unreadable store pre-marks nothing, and exit() refuses to save.
        let profiles = (try? store.loadProfiles()) ?? []
        let rules = SetupProfileBuilder.profile(for: signature, in: profiles)?.windowRules ?? []
        let flags = SetupProfileBuilder.lockedFlags(for: windows, rules: rules)
        let lockedWindows = zip(windows, flags).filter(\.1).map(\.0)
        overlayManager.start(windows: windows) { lockedWindows.contains($0) }
        enteredSignature = signature
        isActive = true
        return .started(windowCount: windows.count)
    }

    func exit() -> ExitResult {
        guard isActive else { return .notActive }
        // States must be read first: stop() tears the overlays down.
        let states = overlayManager.currentStates()
        overlayManager.stop()
        isActive = false

        let displaySignatures = displayReader.currentDisplaySignatures()
        guard !displaySignatures.isEmpty else { return .noDisplays }

        let signature = DisplayConfigurationSignature(displays: displaySignatures)
        // macOS rearranges windows when displays change, so the frames no longer
        // describe the layout the user was editing; saving would corrupt a profile.
        guard signature.stableID == enteredSignature?.stableID else { return .displaysChanged }
        let loaded: [DisplayConfigProfile]
        do {
            loaded = try store.loadProfiles()
        } catch {
            // Upserting into an empty list and saving would replace every other profile.
            return .loadFailed
        }
        let existing = SetupProfileBuilder.profile(for: signature, in: loaded)?.windowRules ?? []
        let rules = SetupProfileBuilder.updatedRules(
            existing: existing,
            states: states,
            displays: boundsProvider.currentDisplayBounds()
        )
        let updated = SetupProfileBuilder.upsert(rules: rules, signature: signature, into: loaded)
        guard updated != loaded else { return .unchanged }

        do {
            try store.save(profiles: updated)
            return .saved(lockedCount: states.filter(\.isLocked).count)
        } catch {
            logger.error("Saving setup failed: \(error.localizedDescription, privacy: .public)")
            return .saveFailed
        }
    }
}
