import ApplicationServices
import Foundation
@testable import Moorings

@MainActor
final class FakeSetupOverlay: SetupOverlayHandling {
    private(set) var isLocked: Bool
    var onLockToggled: ((Bool) -> Void)?
    private(set) var showCount = 0
    private(set) var updates: [WindowFrame] = []
    private(set) var closeCount = 0
    private(set) var regions: [VisibleRegion] = []
    private(set) var activeStates: [Bool] = []

    init(isLocked: Bool) {
        self.isLocked = isLocked
    }

    func show() {
        showCount += 1
    }

    func update(windowFrame: WindowFrame) {
        updates.append(windowFrame)
    }

    func applyVisibleRegion(_ region: VisibleRegion) {
        regions.append(region)
    }

    func setActive(_ active: Bool) {
        activeStates.append(active)
    }

    func close() {
        closeCount += 1
    }

    func simulateToggle() {
        isLocked.toggle()
        onLockToggled?(isLocked)
    }
}

final class FakeWindowStackReader: WindowStackReading {
    var stack: [WindowStackEntry] = []
    private(set) var readCount = 0

    func frontToBackStack() -> [WindowStackEntry] {
        readCount += 1
        return stack
    }
}

final class FakeWindowObservation: WindowObservation {
    private(set) var invalidateCount = 0

    func invalidate() {
        invalidateCount += 1
    }
}

@MainActor
final class FakeWindowChangeObserver: WindowChangeObserving {
    struct Call {
        let window: AXUIElement
        let processIdentifier: pid_t
        let onChange: @MainActor () -> Void
        let onDestroyed: @MainActor () -> Void
    }

    var returnsNil = false
    private(set) var calls: [Call] = []
    private(set) var observations: [FakeWindowObservation] = []

    func observation(_ index: Int) -> FakeWindowObservation {
        observations[safe: index] ?? FakeWindowObservation()
    }

    func observe(
        window: AXUIElement,
        processIdentifier: pid_t,
        onChange: @escaping @MainActor () -> Void,
        onDestroyed: @escaping @MainActor () -> Void
    ) -> WindowObservation? {
        calls.append(Call(
            window: window,
            processIdentifier: processIdentifier,
            onChange: onChange,
            onDestroyed: onDestroyed
        ))
        guard !returnsNil else { return nil }
        let observation = FakeWindowObservation()
        observations.append(observation)
        return observation
    }
}

enum ManagerFixtures {
    static let frameA = WindowFrame(origin: CGPoint(x: 10, y: 20), size: CGSize(width: 300, height: 200))
    static let frameB = WindowFrame(origin: CGPoint(x: 50, y: 60), size: CGSize(width: 400, height: 250))

    static func window(_ pid: pid_t, frame: WindowFrame = frameA) -> VisibleWindow {
        VisibleWindow(
            bundleIdentifier: "com.example.app\(pid)",
            processIdentifier: pid,
            title: "Doc",
            frame: frame,
            element: EnumeratorFixtures.element(pid)
        )
    }

    static func properties(frame: WindowFrame, minimized: Bool = false) -> WindowProperties {
        WindowProperties(
            subrole: kAXStandardWindowSubrole as String,
            isMinimized: minimized,
            title: "Doc",
            frame: frame
        )
    }
}

extension StubPropertiesReader {
    /// Replaces (or adds) what the reader returns for `window`; `nil` simulates an unreadable window.
    func set(_ properties: WindowProperties?, for window: VisibleWindow) {
        propertiesByElement.removeAll { CFEqual($0.element, window.element) }
        propertiesByElement.append((window.element, properties))
    }
}

/// Wires a manager to fakes and records every overlay it creates.
@MainActor
final class ManagerHarness {
    let reader = StubPropertiesReader()
    let observer = FakeWindowChangeObserver()
    let scheduler = ManualScheduler()
    let stackReader = FakeWindowStackReader()
    let notificationCenter = NotificationCenter()
    static let ownPID: pid_t = 999
    private(set) var overlays: [FakeSetupOverlay] = []
    private(set) var madeWith: [(window: VisibleWindow, isLocked: Bool)] = []
    private(set) var manager: SetupOverlayManager!

    init(pollInterval: TimeInterval = 0.5) {
        manager = SetupOverlayManager(
            propertiesReader: reader,
            changeObserver: observer,
            scheduler: scheduler,
            stackReader: stackReader,
            ownProcessIdentifier: Self.ownPID,
            pollInterval: pollInterval,
            activationNotificationCenter: notificationCenter,
            makeOverlay: { [unowned self] window, locked in
                let overlay = FakeSetupOverlay(isLocked: locked)
                overlays.append(overlay)
                madeWith.append((window, locked))
                return overlay
            }
        )
    }

    /// Bounds-safe so a missing overlay fails an assertion instead of crashing the run.
    func overlay(_ index: Int) -> FakeSetupOverlay {
        overlays[safe: index] ?? FakeSetupOverlay(isLocked: false)
    }

    /// Starts tracking `windows`, all unlocked unless listed in `locked`, with matching readable properties.
    func start(_ windows: [VisibleWindow], locked: Set<pid_t> = []) {
        for window in windows {
            reader.set(ManagerFixtures.properties(frame: window.frame), for: window)
        }
        manager.start(windows: windows) { locked.contains($0.processIdentifier) }
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
