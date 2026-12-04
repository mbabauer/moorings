import AppKit
import Foundation

/// Builds the production object graph, keeping `MooringsApp` declarative and
/// the wiring in one place.
@MainActor
enum AppComposition {
    private static let accessibilitySettingsURL =
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")

    static func makeMenuBarViewModel(restoresAutomatically: Bool) -> MenuBarViewModel {
        // Construction has no side effects; MenuBarViewModel.start() starts the
        // monitors, so the unit-test host can build this graph without touching AX.
        let permissionMonitor = AccessibilityPermissionMonitor()
        let store = FileProfileStore()
        let displayReader = CGDisplayConfigurationReader()
        let boundsReader = CGDisplayBoundsReader()
        let enumerator = makeEnumerator(permissionMonitor: permissionMonitor)
        let optionsWindow = OptionsWindowController(loginItem: SystemLoginItem())
        let session = SetupSession(
            store: store,
            displayReader: displayReader,
            boundsProvider: boundsReader,
            enumerator: enumerator,
            overlayManager: makeSetupOverlayManager(permissionMonitor: permissionMonitor)
        )
        let restorer = RestoreCoordinator(
            store: store,
            profileMatcher: ProfileMatcher(),
            displayReader: displayReader,
            boundsProvider: boundsReader,
            enumerator: enumerator,
            runningApplications: WorkspaceRunningApplicationProvider(),
            applier: AXWindowFrameApplier(permissionMonitor: permissionMonitor),
            isSetupActive: { [weak session] in session?.isActive ?? false },
            // Automatic restore is gated by MenuBarViewModel: off in the test host,
            // and the launch restore also follows the user's Options setting.
            isEnabled: true
        )
        return MenuBarViewModel(
            permissionMonitor: permissionMonitor,
            setupSession: session,
            restorer: restorer,
            displayMonitor: DisplayChangeMonitor(),
            scheduler: MainQueueScheduler(),
            restoresAutomatically: restoresAutomatically,
            // Read at the moment of restoring, so a change in Options applies at once.
            restoresOnLaunch: { AppPreferences().restoreOnLaunchEnabled },
            openAccessibilitySettings: {
                if let url = accessibilitySettingsURL {
                    NSWorkspace.shared.open(url)
                }
            },
            openOptions: { optionsWindow.show() },
            terminate: { NSApplication.shared.terminate(nil) }
        )
    }

    private static func makeEnumerator(
        permissionMonitor: AccessibilityPermissionMonitoring
    ) -> VisibleWindowEnumerator {
        VisibleWindowEnumerator(
            runningApplicationProvider: WorkspaceRunningApplicationProvider(),
            windowReader: AXApplicationWindowReader(permissionMonitor: permissionMonitor),
            propertiesReader: AXWindowPropertiesReader(permissionMonitor: permissionMonitor),
            permissionMonitor: permissionMonitor
        )
    }

    private static func makeSetupOverlayManager(
        permissionMonitor: AccessibilityPermissionMonitoring
    ) -> SetupOverlayManager {
        SetupOverlayManager(
            propertiesReader: AXWindowPropertiesReader(permissionMonitor: permissionMonitor),
            changeObserver: AXWindowChangeObserver(permissionMonitor: permissionMonitor),
            scheduler: MainQueueScheduler(),
            stackReader: CGWindowStackReader(),
            ownProcessIdentifier: ProcessInfo.processInfo.processIdentifier,
            makeOverlay: { window, isLocked in
                SetupOverlayController(
                    windowFrame: window.frame,
                    isLocked: isLocked,
                    palette: SetupOverlayPalette.from(preferences: AppPreferences()),
                    primaryScreenHeight: { NSScreen.screens.first?.frame.height ?? 0 },
                    border: SetupBorderWindow(),
                    badge: LockBadgePanel()
                )
            }
        )
    }
}
