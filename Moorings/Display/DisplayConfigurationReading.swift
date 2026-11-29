/// Abstracts reading the current display configuration so change-detection
/// and debounce logic (`DisplayChangeMonitor`) can be unit tested without
/// touching CoreGraphics directly.
protocol DisplayConfigurationReading {
    func currentDisplaySignatures() -> [DisplaySignature]
}
