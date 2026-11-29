import Darwin

/// A minimal, value-type view of a running app — just enough to key the
/// `AppWindowRegistry` map and look up its AX windows. Deliberately not
/// `NSRunningApplication` itself: that type has no public initializer, so a
/// value type here is what makes `RunningApplicationProviding` and
/// `RunningApplicationNotificationDecoding` mockable with fabricated data in
/// tests instead of real running processes.
struct RunningApplicationDescriptor: Equatable {
    let bundleIdentifier: String?
    let processIdentifier: pid_t
    /// `NSRunningApplication.activationPolicy == .regular`.
    let isRegularApp: Bool
    let isHidden: Bool

    /// The permissive defaults serve call sites that never filter on these
    /// flags (the window registry and launcher). Production descriptors are
    /// always built by the `NSWorkspace` mappers, which set both explicitly,
    /// so only the setup-mode enumerator reads them.
    init(
        bundleIdentifier: String?,
        processIdentifier: pid_t,
        isRegularApp: Bool = true,
        isHidden: Bool = false
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.processIdentifier = processIdentifier
        self.isRegularApp = isRegularApp
        self.isHidden = isHidden
    }
}
