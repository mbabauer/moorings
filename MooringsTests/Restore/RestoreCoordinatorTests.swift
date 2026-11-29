import CoreGraphics
import XCTest
@testable import Moorings

@MainActor
final class RestoreCoordinatorTests: XCTestCase {
    private typealias Fixture = SetupFixtures

    private var matcher: FakeProfileMatcher!
    private var applier: FakeFrameApplier!
    private var enumerator: CountingWindowEnumerator!
    private var reader: MockDisplayConfigurationReader!
    private var running: StubRunningApplications!
    private var setupActive = false

    override func setUp() {
        super.setUp()
        matcher = FakeProfileMatcher()
        applier = FakeFrameApplier()
        enumerator = CountingWindowEnumerator()
        reader = MockDisplayConfigurationReader()
        running = StubRunningApplications()
        setupActive = false
    }

    private func makeCoordinator(isEnabled: Bool = true,
                                 store: ProfileStoring = FakeProfileStore()) -> RestoreCoordinator {
        RestoreCoordinator(
            store: store,
            profileMatcher: matcher,
            displayReader: reader,
            boundsProvider: StubBoundsProvider(descriptors: [Fixture.display1, Fixture.display2]),
            enumerator: enumerator,
            runningApplications: running,
            applier: applier,
            isSetupActive: { [unowned self] in setupActive },
            isEnabled: isEnabled
        )
    }

    private func rule(_ bundle: String, x: Double = 100) -> WindowRule {
        WindowRule(
            bundleIdentifier: bundle,
            targetDisplayUUID: "D1",
            position: CGPoint(x: x, y: 50),
            size: CGSize(width: 640, height: 480),
            shouldBeRunning: true,
            launchIfMissing: false
        )
    }

    private func profile(rules: [WindowRule],
                         signature: DisplayConfigurationSignature = Fixture.signature()) -> DisplayConfigProfile {
        DisplayConfigProfile(name: "P", signature: signature, windowRules: rules)
    }

    func test_restore_disabled_returnsDisabledAndTouchesNothing() {
        let result = makeCoordinator(isEnabled: false).restore(for: Fixture.signature())

        XCTAssertEqual(result, .disabled)
        XCTAssertEqual(enumerator.counter.calls, 0)
        XCTAssertTrue(applier.calls.isEmpty)
    }

    func test_restore_setupActive_returnsSetupActiveAndAppliesNothing() {
        setupActive = true
        matcher.result = .matched(profile(rules: [rule("com.a")]))
        enumerator.windows = [Fixture.window("com.a")]

        let result = makeCoordinator().restore(for: Fixture.signature())

        XCTAssertEqual(result, .setupActive)
        XCTAssertTrue(applier.calls.isEmpty)
    }

    func test_restore_noMatch_returnsNoProfile() {
        matcher.result = .noMatch

        XCTAssertEqual(makeCoordinator().restore(for: Fixture.signature()), .noProfile)
    }

    func test_restore_loadFails_returnsNoProfileAndAppliesNothing() {
        let store = FakeProfileStore()
        store.loadError = ProfileStoreError.unreadable
        matcher.result = .matched(profile(rules: [rule("com.a")]))
        enumerator.windows = [Fixture.window("com.a")]

        let result = makeCoordinator(store: store).restore(for: Fixture.signature())

        XCTAssertEqual(result, .noProfile)
        XCTAssertTrue(applier.calls.isEmpty)
    }

    func test_restore_ambiguous_returnsCountAndAppliesNothing() {
        let first = profile(rules: [rule("com.a")])
        let second = profile(rules: [rule("com.a")])
        matcher.result = .ambiguous([first, second])
        enumerator.windows = [Fixture.window("com.a")]

        let result = makeCoordinator().restore(for: Fixture.signature())

        XCTAssertEqual(result, .ambiguous(count: 2))
        XCTAssertTrue(applier.calls.isEmpty)
    }

    func test_restore_matched_appliesPlannedTargetsInOrder() {
        let windowA = Fixture.window("com.a", pid: 1)
        let windowB = Fixture.window("com.b", pid: 2)
        matcher.result = .matched(profile(rules: [rule("com.b", x: 200), rule("com.a", x: 100)]))
        enumerator.windows = [windowA, windowB]
        running.descriptors = [
            RunningApplicationDescriptor(bundleIdentifier: "com.a", processIdentifier: 1),
            RunningApplicationDescriptor(bundleIdentifier: "com.b", processIdentifier: 2),
        ]

        let result = makeCoordinator().restore(for: Fixture.signature())

        XCTAssertEqual(applier.calls.map(\.window.processIdentifier), [2, 1])
        XCTAssertEqual(applier.calls.map(\.frame.origin), [CGPoint(x: 200, y: 50), CGPoint(x: 100, y: 50)])
        XCTAssertEqual(result, .restored(RestoreSummary(applied: 2, failed: 0, skipped: [])))
    }

    func test_restore_applierFailure_countsFailureAndContinues() {
        matcher.result = .matched(profile(rules: [rule("com.a"), rule("com.b")]))
        enumerator.windows = [Fixture.window("com.a", pid: 1), Fixture.window("com.b", pid: 2)]
        running.descriptors = [
            RunningApplicationDescriptor(bundleIdentifier: "com.a", processIdentifier: 1),
            RunningApplicationDescriptor(bundleIdentifier: "com.b", processIdentifier: 2),
        ]
        applier.failingProcessIdentifiers = [1]

        let result = makeCoordinator().restore(for: Fixture.signature())

        XCTAssertEqual(applier.calls.count, 2)
        XCTAssertEqual(result, .restored(RestoreSummary(applied: 1, failed: 1, skipped: [])))
    }

    func test_restore_appNotRunning_reportsSkipInSummary() {
        let missing = rule("com.gone")
        matcher.result = .matched(profile(rules: [missing]))
        running.descriptors = [RunningApplicationDescriptor(bundleIdentifier: nil, processIdentifier: 5)]

        let result = makeCoordinator().restore(for: Fixture.signature())

        XCTAssertEqual(result, .restored(RestoreSummary(
            applied: 0, failed: 0, skipped: [RestoreSkip(rule: missing, reason: .appNotRunning)]
        )))
    }

    func test_restore_passesGivenSignatureToMatcher() {
        let signature = Fixture.signature(["D1", "D2"])

        makeCoordinator().restore(for: signature)

        XCTAssertEqual(matcher.matchedSignatures, [signature])
    }

    func test_restoreNow_usesSignatureFromDisplayReader() {
        reader.signaturesToReturn = [Fixture.displaySignature("D1"), Fixture.displaySignature("D2")]

        makeCoordinator().restoreNow()

        XCTAssertEqual(matcher.matchedSignatures, [Fixture.signature(["D1", "D2"])])
    }

    func test_restoreNow_noDisplays_returnsNoProfileWithoutConsultingMatcher() {
        reader.signaturesToReturn = []
        matcher.result = .matched(profile(rules: [rule("com.a")]))

        let result = makeCoordinator().restoreNow()

        XCTAssertEqual(result, .noProfile)
        XCTAssertTrue(matcher.matchedSignatures.isEmpty)
    }

    func test_logSummary_restored_containsOnlyCountsNotRuleData() {
        let secret = rule("com.secret.bundle")
        let result = RestoreResult.restored(RestoreSummary(
            applied: 2, failed: 0, skipped: [RestoreSkip(rule: secret, reason: .noWindow)]
        ))

        XCTAssertEqual(result.logSummary, "restored applied=2 failed=0 skipped=1")
        XCTAssertFalse(result.logSummary.contains("com.secret.bundle"))
    }

    func test_logSummary_otherCases_useCaseNameAndCount() {
        XCTAssertEqual(RestoreResult.noProfile.logSummary, "noProfile")
        XCTAssertEqual(RestoreResult.ambiguous(count: 2).logSummary, "ambiguous count=2")
        XCTAssertEqual(RestoreResult.setupActive.logSummary, "setupActive")
        XCTAssertEqual(RestoreResult.disabled.logSummary, "disabled")
    }
}
