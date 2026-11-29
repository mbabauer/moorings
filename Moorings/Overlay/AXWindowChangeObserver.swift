import ApplicationServices
import os

/// Shared by registration and teardown so the two can never drift apart.
private let observedAXNotifications = [
    kAXMovedNotification as String,
    kAXResizedNotification as String,
    kAXUIElementDestroyedNotification as String,
]

/// Production `WindowChangeObserving` backed by one `AXObserver` per window.
@MainActor
struct AXWindowChangeObserver: WindowChangeObserving {
    private let permissionMonitor: AccessibilityPermissionMonitoring
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "AXWindowChangeObserver")

    init(permissionMonitor: AccessibilityPermissionMonitoring) {
        self.permissionMonitor = permissionMonitor
    }

    func observe(
        window: AXUIElement,
        processIdentifier: pid_t,
        onChange: @escaping @MainActor () -> Void,
        onDestroyed: @escaping @MainActor () -> Void
    ) -> WindowObservation? {
        guard permissionMonitor.status.permitsAccessibilityCalls else { return nil }

        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, notification, refcon in
            guard let refcon else { return }
            let box = Unmanaged<AXObservationCallbackBox>.fromOpaque(refcon).takeUnretainedValue()
            let name = notification as String
            Task { @MainActor in
                box.deliver(name)
            }
        }
        guard AXObserverCreate(processIdentifier, callback, &created) == .success, let observer = created else {
            logger.error("AXObserverCreate failed for pid \(processIdentifier)")
            return nil
        }

        let box = AXObservationCallbackBox(onChange: onChange, onDestroyed: onDestroyed)
        // Retained: the run-loop source can outlive this call and the C callback
        // holds only a raw pointer, so the box must stay alive until
        // `invalidate()` releases it.
        let refcon = Unmanaged.passRetained(box).toOpaque()
        for name in observedAXNotifications {
            let result = AXObserverAddNotification(observer, window, name as CFString, refcon)
            if result != .success {
                logger.error("AXObserverAddNotification failed for \(name, privacy: .public): \(result.rawValue)")
            }
        }
        let source = AXObserverGetRunLoopSource(observer)
        // `.commonModes` so notifications still arrive while a menu is tracking.
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        return AXWindowObservation(observer: observer, element: window, source: source, refcon: refcon)
    }
}

/// Holds the callbacks the C trampoline dispatches to.
final class AXObservationCallbackBox: @unchecked Sendable {
    private let onChange: @MainActor () -> Void
    private let onDestroyed: @MainActor () -> Void

    init(onChange: @escaping @MainActor () -> Void, onDestroyed: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        self.onDestroyed = onDestroyed
    }

    @MainActor
    func deliver(_ notification: String) {
        if notification == kAXUIElementDestroyedNotification as String {
            onDestroyed()
        } else {
            onChange()
        }
    }
}

private final class AXWindowObservation: WindowObservation {
    private var observer: AXObserver?
    private let element: AXUIElement
    private let source: CFRunLoopSource
    private var refcon: UnsafeMutableRawPointer?

    init(observer: AXObserver, element: AXUIElement, source: CFRunLoopSource, refcon: UnsafeMutableRawPointer) {
        self.observer = observer
        self.element = element
        self.source = source
        self.refcon = refcon
    }

    /// Safety net: an observation dropped without `invalidate()` would
    /// otherwise leak its retained callback box and leave its source on the
    /// main run loop.
    deinit {
        invalidate()
    }

    func invalidate() {
        guard let observer, let refcon else { return }
        for name in observedAXNotifications {
            AXObserverRemoveNotification(observer, element, name as CFString)
        }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        Unmanaged<AXObservationCallbackBox>.fromOpaque(refcon).release()
        self.observer = nil
        self.refcon = nil
    }
}
