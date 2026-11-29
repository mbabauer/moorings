import CoreGraphics
import Foundation
@testable import Moorings

final class FakeProfileMatcher: ProfileMatching {
    var result: ProfileMatch = .noMatch
    private(set) var matchedSignatures: [DisplayConfigurationSignature] = []

    func match(signature: DisplayConfigurationSignature, against _: [DisplayConfigProfile]) -> ProfileMatch {
        matchedSignatures.append(signature)
        return result
    }

    func recordOverride(profileID _: UUID, for _: DisplayConfigurationSignature) {}
}

final class FakeFrameApplier: WindowFrameApplying {
    private(set) var calls: [(frame: WindowFrame, window: VisibleWindow)] = []
    var failingProcessIdentifiers: Set<pid_t> = []

    func apply(_ frame: WindowFrame, to window: VisibleWindow) -> Bool {
        calls.append((frame, window))
        return !failingProcessIdentifiers.contains(window.processIdentifier)
    }
}

struct CountingWindowEnumerator: VisibleWindowEnumerating {
    final class Counter { var calls = 0 }

    let counter = Counter()
    var windows: [VisibleWindow] = []

    func visibleWindows() -> [VisibleWindow] {
        counter.calls += 1
        return windows
    }
}

struct StubRunningApplications: RunningApplicationProviding {
    var descriptors: [RunningApplicationDescriptor] = []

    func runningApplications(withBundleIdentifier bundleIdentifier: String) -> [RunningApplicationDescriptor] {
        descriptors.filter { $0.bundleIdentifier == bundleIdentifier }
    }

    func allRunningApplications() -> [RunningApplicationDescriptor] {
        descriptors
    }
}

final class FakeGeometryController: WindowGeometryControlling {
    private(set) var writes: [String] = []
    var succeeds = true

    func readFrame() -> WindowFrame? {
        nil
    }

    func writeSize(_ size: CGSize) -> Bool {
        writes.append("size \(size.width)x\(size.height)")
        return succeeds
    }

    func writePosition(_ origin: CGPoint) -> Bool {
        writes.append("position \(origin.x),\(origin.y)")
        return succeeds
    }
}
