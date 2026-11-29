import ApplicationServices
import CoreGraphics
import Foundation
@testable import Moorings

final class FakeProfileStore: ProfileStoring {
    struct SaveError: Error {}

    var profiles: [DisplayConfigProfile] = []
    var saveError: Error?
    var loadError: Error?
    private(set) var saved: [[DisplayConfigProfile]] = []

    func loadProfiles() throws -> [DisplayConfigProfile] {
        if let loadError {
            throw loadError
        }
        return profiles
    }

    func save(profiles: [DisplayConfigProfile]) throws {
        if let saveError {
            throw saveError
        }
        saved.append(profiles)
    }
}

@MainActor
final class FakeSetupOverlayManager: SetupOverlayManaging {
    private(set) var isRunning = false
    var states: [TrackedWindowState] = []
    private(set) var calls: [String] = []
    private(set) var startedWindows: [VisibleWindow] = []
    private(set) var initialLocks: [Bool] = []

    func start(windows: [VisibleWindow], isInitiallyLocked: (VisibleWindow) -> Bool) {
        calls.append("start")
        startedWindows = windows
        initialLocks = windows.map(isInitiallyLocked)
        isRunning = true
    }

    func stop() {
        calls.append("stop")
        isRunning = false
    }

    func currentStates() -> [TrackedWindowState] {
        calls.append("currentStates")
        return states
    }
}

struct StubWindowEnumerator: VisibleWindowEnumerating {
    var windows: [VisibleWindow] = []

    func visibleWindows() -> [VisibleWindow] {
        windows
    }
}

struct StubBoundsProvider: DisplayBoundsProviding {
    var descriptors: [DisplayBoundsDescriptor] = []

    func currentDisplayBounds() -> [DisplayBoundsDescriptor] {
        descriptors
    }
}

enum SetupFixtures {
    static func window(
        _ bundle: String = "com.a",
        pid: pid_t = 100,
        title: String? = "Doc",
        origin: CGPoint = CGPoint(x: 10, y: 20),
        size: CGSize = CGSize(width: 300, height: 200)
    ) -> VisibleWindow {
        VisibleWindow(
            bundleIdentifier: bundle,
            processIdentifier: pid,
            title: title,
            frame: WindowFrame(origin: origin, size: size),
            element: AXUIElementCreateApplication(pid)
        )
    }

    static func rule(_ bundle: String = "com.a", regex: String? = nil, display: String = "D1") -> WindowRule {
        WindowRule(
            bundleIdentifier: bundle,
            matchTitleRegex: regex,
            targetDisplayUUID: display,
            position: CGPoint(x: 1, y: 2),
            size: CGSize(width: 3, height: 4),
            shouldBeRunning: true,
            launchIfMissing: false
        )
    }

    static func displaySignature(_ uuid: String = "D1", name: String? = nil) -> DisplaySignature {
        DisplaySignature(uuidString: uuid, vendorNumber: 1, modelNumber: 2, serialNumber: 3, localizedName: name)
    }

    static func signature(_ uuids: [String] = ["D1"]) -> DisplayConfigurationSignature {
        DisplayConfigurationSignature(displays: uuids.map { displaySignature($0) })
    }

    static let display1 = DisplayBoundsDescriptor(
        uuidString: "D1",
        bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )
    static let display2 = DisplayBoundsDescriptor(
        uuidString: "D2",
        bounds: CGRect(x: 1920, y: 0, width: 1920, height: 1080)
    )
}
