import ApplicationServices
import XCTest
@testable import Moorings

final class VisibleWindowEnumeratorTests: XCTestCase {
    private let ownPid: pid_t = 100
    private var provider: OrderedAppProvider!
    private var windowReader: RecordingWindowReader!
    private var propertiesReader: StubPropertiesReader!
    private var monitor: MockPermissionMonitor!

    override func setUp() {
        super.setUp()
        provider = OrderedAppProvider()
        windowReader = RecordingWindowReader()
        propertiesReader = StubPropertiesReader()
        monitor = MockPermissionMonitor(status: .trusted)
    }

    private func makeEnumerator() -> VisibleWindowEnumerator {
        VisibleWindowEnumerator(
            runningApplicationProvider: provider,
            windowReader: windowReader,
            propertiesReader: propertiesReader,
            permissionMonitor: monitor,
            ownProcessIdentifier: ownPid
        )
    }

    private func app(
        _ bundle: String?,
        pid: pid_t,
        regular: Bool = true,
        hidden: Bool = false
    ) -> RunningApplicationDescriptor {
        RunningApplicationDescriptor(
            bundleIdentifier: bundle,
            processIdentifier: pid,
            isRegularApp: regular,
            isHidden: hidden
        )
    }

    private func addWindow(pid: pid_t, id: pid_t, properties: WindowProperties?) {
        let element = EnumeratorFixtures.element(id)
        windowReader.windowsByPid[pid, default: []].append(element)
        propertiesReader.propertiesByElement.append((element, properties))
    }

    // MARK: - Exclusions

    func test_visibleWindows_withStandardWindow_includesIt() {
        provider.apps = [app("com.a", pid: 1)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard(title: "Doc"))

        let result = makeEnumerator().visibleWindows()

        let expected = VisibleWindow(
            bundleIdentifier: "com.a",
            processIdentifier: 1,
            title: "Doc",
            frame: EnumeratorFixtures.frame,
            element: EnumeratorFixtures.element(501)
        )
        XCTAssertEqual(result, [expected])
    }

    func test_visibleWindows_withNilTitle_stillIncludesWindow() {
        provider.apps = [app("com.a", pid: 1)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard(title: nil))

        let result = makeEnumerator().visibleWindows()

        XCTAssertEqual(result.count, 1)
        XCTAssertNil(result.first?.title)
    }

    func test_visibleWindows_forOwnProcess_excludesIt() {
        provider.apps = [app("com.moorings", pid: ownPid)]
        addWindow(pid: ownPid, id: 501, properties: EnumeratorFixtures.standard())

        XCTAssertEqual(makeEnumerator().visibleWindows(), [])
    }

    func test_visibleWindows_forNonRegularApp_excludesIt() {
        provider.apps = [app("com.agent", pid: 1, regular: false)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard())

        XCTAssertEqual(makeEnumerator().visibleWindows(), [])
    }

    func test_visibleWindows_forHiddenApp_excludesIt() {
        provider.apps = [app("com.hidden", pid: 1, hidden: true)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard())

        XCTAssertEqual(makeEnumerator().visibleWindows(), [])
    }

    func test_visibleWindows_forAppWithNilBundleIdentifier_excludesIt() {
        provider.apps = [app(nil, pid: 1)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard())

        XCTAssertEqual(makeEnumerator().visibleWindows(), [])
    }

    func test_visibleWindows_withNonStandardSubrole_excludesWindow() {
        provider.apps = [app("com.a", pid: 1)]
        let subroles = [kAXDialogSubrole as String, kAXFloatingWindowSubrole as String, ""]
        for (offset, subrole) in subroles.enumerated() {
            addWindow(pid: 1, id: 510 + Int32(offset), properties: WindowProperties(
                subrole: subrole, isMinimized: false, title: "x", frame: EnumeratorFixtures.frame
            ))
        }
        addWindow(pid: 1, id: 502, properties: WindowProperties(
            subrole: nil, isMinimized: false, title: "x", frame: EnumeratorFixtures.frame
        ))

        XCTAssertEqual(makeEnumerator().visibleWindows(), [])
    }

    func test_visibleWindows_withMinimizedWindow_excludesIt() {
        provider.apps = [app("com.a", pid: 1)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard(minimized: true))

        XCTAssertEqual(makeEnumerator().visibleWindows(), [])
    }

    func test_visibleWindows_withUnreadableProperties_excludesWindow() {
        provider.apps = [app("com.a", pid: 1)]
        addWindow(pid: 1, id: 501, properties: nil)

        XCTAssertEqual(makeEnumerator().visibleWindows(), [])
    }

    func test_visibleWindows_withExcludedAndIncludedWindows_keepsOnlyIncluded() {
        provider.apps = [app("com.a", pid: 1)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard(minimized: true))
        addWindow(pid: 1, id: 502, properties: EnumeratorFixtures.standard(title: "Keep"))

        XCTAssertEqual(makeEnumerator().visibleWindows().map(\.title), ["Keep"])
    }

    // MARK: - Permission gate

    func test_visibleWindows_whenMonitorDoesNotPermit_returnsEmptyWithoutReaderCalls() {
        provider.apps = [app("com.a", pid: 1)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard())
        for status in [AccessibilityPermissionStatus.notTrusted, .trustedButNotFunctional] {
            monitor.status = status

            XCTAssertEqual(makeEnumerator().visibleWindows(), [])
        }
        XCTAssertTrue(windowReader.requestedPids.isEmpty)
    }

    // MARK: - Ordering and aggregation

    func test_visibleWindows_withMultipleApps_ordersByProviderThenReader() {
        provider.apps = [app("com.b", pid: 2), app("com.a", pid: 1)]
        addWindow(pid: 2, id: 601, properties: EnumeratorFixtures.standard(title: "b1"))
        addWindow(pid: 2, id: 602, properties: EnumeratorFixtures.standard(title: "b2"))
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard(title: "a1"))

        let result = makeEnumerator().visibleWindows()

        XCTAssertEqual(result.map(\.title), ["b1", "b2", "a1"])
        XCTAssertEqual(result.map(\.bundleIdentifier), ["com.b", "com.b", "com.a"])
        XCTAssertEqual(result.map(\.processIdentifier), [2, 2, 1])
    }

    func test_visibleWindows_withExcludedAppBetweenIncluded_skipsOnlyThatApp() {
        provider.apps = [app("com.a", pid: 1), app("com.hidden", pid: 2, hidden: true), app("com.c", pid: 3)]
        addWindow(pid: 1, id: 501, properties: EnumeratorFixtures.standard(title: "a"))
        addWindow(pid: 2, id: 601, properties: EnumeratorFixtures.standard(title: "h"))
        addWindow(pid: 3, id: 701, properties: EnumeratorFixtures.standard(title: "c"))

        XCTAssertEqual(makeEnumerator().visibleWindows().map(\.title), ["a", "c"])
    }
}
