import ApplicationServices
import Foundation
@testable import Moorings

final class OrderedAppProvider: RunningApplicationProviding {
    var apps: [RunningApplicationDescriptor] = []

    func runningApplications(withBundleIdentifier bundleIdentifier: String) -> [RunningApplicationDescriptor] {
        apps.filter { $0.bundleIdentifier == bundleIdentifier }
    }

    func allRunningApplications() -> [RunningApplicationDescriptor] {
        apps
    }
}

final class RecordingWindowReader: AXApplicationWindowReading {
    var windowsByPid: [pid_t: [AXUIElement]] = [:]
    private(set) var requestedPids: [pid_t] = []

    func windows(forProcessIdentifier pid: pid_t) -> [AXUIElement] {
        requestedPids.append(pid)
        return windowsByPid[pid] ?? []
    }
}

final class StubPropertiesReader: WindowPropertiesReading {
    /// Keyed by the element's `CFHash`-independent identity: the fake pid it was created from.
    var propertiesByElement: [(element: AXUIElement, properties: WindowProperties?)] = []

    func properties(of window: AXUIElement) -> WindowProperties? {
        propertiesByElement.first { CFEqual($0.element, window) }?.properties
    }
}

enum EnumeratorFixtures {
    static let frame = WindowFrame(origin: CGPoint(x: 10, y: 20), size: CGSize(width: 300, height: 200))

    static func standard(title: String? = "Doc", minimized: Bool = false) -> WindowProperties {
        WindowProperties(
            subrole: kAXStandardWindowSubrole as String,
            isMinimized: minimized,
            title: title,
            frame: frame
        )
    }

    static func element(_ id: pid_t) -> AXUIElement {
        AXUIElementCreateApplication(id)
    }
}
