import ApplicationServices
import Foundation

struct VisibleWindowEnumerator: VisibleWindowEnumerating {
    private let runningApplicationProvider: RunningApplicationProviding
    private let windowReader: AXApplicationWindowReading
    private let propertiesReader: WindowPropertiesReading
    private let permissionMonitor: AccessibilityPermissionMonitoring
    private let ownProcessIdentifier: pid_t

    init(
        runningApplicationProvider: RunningApplicationProviding,
        windowReader: AXApplicationWindowReading,
        propertiesReader: WindowPropertiesReading,
        permissionMonitor: AccessibilityPermissionMonitoring,
        ownProcessIdentifier: pid_t = ProcessInfo.processInfo.processIdentifier
    ) {
        self.runningApplicationProvider = runningApplicationProvider
        self.windowReader = windowReader
        self.propertiesReader = propertiesReader
        self.permissionMonitor = permissionMonitor
        self.ownProcessIdentifier = ownProcessIdentifier
    }

    func visibleWindows() -> [VisibleWindow] {
        guard permissionMonitor.status.permitsAccessibilityCalls else { return [] }
        return runningApplicationProvider.allRunningApplications().flatMap { app -> [VisibleWindow] in
            guard isEligible(app), let bundleIdentifier = app.bundleIdentifier else { return [] }
            return windowReader.windows(forProcessIdentifier: app.processIdentifier).compactMap {
                visibleWindow(for: $0, bundleIdentifier: bundleIdentifier, processIdentifier: app.processIdentifier)
            }
        }
    }

    private func isEligible(_ app: RunningApplicationDescriptor) -> Bool {
        app.processIdentifier != ownProcessIdentifier && app.isRegularApp && !app.isHidden
    }

    private func visibleWindow(
        for element: AXUIElement,
        bundleIdentifier: String,
        processIdentifier: pid_t
    ) -> VisibleWindow? {
        guard let properties = propertiesReader.properties(of: element),
              properties.subrole == kAXStandardWindowSubrole,
              !properties.isMinimized else { return nil }
        return VisibleWindow(
            bundleIdentifier: bundleIdentifier,
            processIdentifier: processIdentifier,
            title: properties.title,
            frame: properties.frame,
            element: element
        )
    }
}
