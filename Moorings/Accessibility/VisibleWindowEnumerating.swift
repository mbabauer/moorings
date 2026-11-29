protocol VisibleWindowEnumerating {
    /// Every visible standard window of every eligible app, apps in provider
    /// order and windows in reader order. `[]` when AX is not permitted.
    func visibleWindows() -> [VisibleWindow]
}
