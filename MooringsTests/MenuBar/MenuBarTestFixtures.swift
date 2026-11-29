import Foundation
@testable import Moorings

@MainActor final class FakeSetupSession: SetupSessionControlling {
    var isActive = false
    var enterResult: SetupSession.EnterResult = .started(windowCount: 1)
    var exitResult: SetupSession.ExitResult = .saved(lockedCount: 1)
    private(set) var enterCallCount = 0
    private(set) var exitCallCount = 0

    func enter() -> SetupSession.EnterResult {
        enterCallCount += 1
        if case .started = enterResult {
            isActive = true
        }
        return enterResult
    }

    func exit() -> SetupSession.ExitResult {
        exitCallCount += 1
        isActive = false
        return exitResult
    }
}

final class FakeDisplayChangeObserver: DisplayChangeObserving {
    var onConfigurationChanged: ((DisplayConfigurationSignature) -> Void)?
    private(set) var startCallCount = 0

    func start() {
        startCallCount += 1
    }
}

@MainActor final class FakeMenuRestorer: WindowRestoring {
    var result: RestoreResult = .noProfile
    private(set) var restoreNowCallCount = 0
    private(set) var restoredSignatures: [DisplayConfigurationSignature] = []
    var onRestoreNow: (() -> Void)?

    func restoreNow() -> RestoreResult {
        restoreNowCallCount += 1
        onRestoreNow?()
        return result
    }

    func restore(for signature: DisplayConfigurationSignature) -> RestoreResult {
        restoredSignatures.append(signature)
        return result
    }
}
