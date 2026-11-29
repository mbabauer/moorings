import ApplicationServices

/// Handle for an active window observation.
protocol WindowObservation: AnyObject {
    /// Stops delivering callbacks. Safe to call more than once.
    func invalidate()
}

@MainActor
protocol WindowChangeObserving {
    /// Observes move/resize (`onChange`) and destruction (`onDestroyed`) of `window`.
    /// Returns `nil` when observation could not be set up; polling still covers
    /// the window in that case.
    func observe(
        window: AXUIElement,
        processIdentifier: pid_t,
        onChange: @escaping @MainActor () -> Void,
        onDestroyed: @escaping @MainActor () -> Void
    ) -> WindowObservation?
}
