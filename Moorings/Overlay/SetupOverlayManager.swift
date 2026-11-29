import AppKit
import Foundation

struct TrackedWindowState: Equatable {
    let window: VisibleWindow
    let isLocked: Bool
}

/// Keeps one setup overlay per tracked window in sync with the window's frame.
@MainActor
final class SetupOverlayManager {
    private struct Entry {
        var window: VisibleWindow
        var isLocked: Bool
        let overlay: SetupOverlayHandling
        let observation: WindowObservation?
    }

    private(set) var isRunning = false

    private let propertiesReader: WindowPropertiesReading
    private let changeObserver: WindowChangeObserving
    private let scheduler: MainThreadScheduling
    private let stackReader: WindowStackReading
    private let ownProcessIdentifier: pid_t
    private let pollInterval: TimeInterval
    private let recomputeCoalesceInterval: TimeInterval
    private let activationNotificationCenter: NotificationCenter
    private let makeOverlay: (VisibleWindow, Bool) -> SetupOverlayHandling

    private var entries: [Int: Entry] = [:]
    private var order: [Int] = []
    private var pollHandle: SchedulerCancellable?
    private var coalescedRecomputeHandle: SchedulerCancellable?
    private var activationObserver: NSObjectProtocol?
    // Bumped on every start/stop so callbacks captured by an earlier session
    // (observer notifications, a poll already dispatched) become no-ops.
    private var generation = 0
    private var nextID = 0

    init(
        propertiesReader: WindowPropertiesReading,
        changeObserver: WindowChangeObserving,
        scheduler: MainThreadScheduling,
        stackReader: WindowStackReading,
        ownProcessIdentifier: pid_t,
        pollInterval: TimeInterval = 0.5,
        recomputeCoalesceInterval: TimeInterval = 0.1,
        activationNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        makeOverlay: @escaping (VisibleWindow, Bool) -> SetupOverlayHandling
    ) {
        self.propertiesReader = propertiesReader
        self.changeObserver = changeObserver
        self.scheduler = scheduler
        self.stackReader = stackReader
        self.ownProcessIdentifier = ownProcessIdentifier
        self.pollInterval = pollInterval
        self.recomputeCoalesceInterval = recomputeCoalesceInterval
        self.activationNotificationCenter = activationNotificationCenter
        self.makeOverlay = makeOverlay
    }

    func start(windows: [VisibleWindow], isInitiallyLocked: (VisibleWindow) -> Bool) {
        stop()
        generation += 1
        isRunning = true
        for window in windows {
            track(window, isLocked: isInitiallyLocked(window))
        }
        recomputeRegions()
        observeActivation()
        schedulePoll()
    }

    func stop() {
        generation += 1
        activationObserver.map(activationNotificationCenter.removeObserver)
        activationObserver = nil
        pollHandle?.cancel()
        pollHandle = nil
        coalescedRecomputeHandle?.cancel()
        coalescedRecomputeHandle = nil
        for id in order {
            entries[id].map(teardown)
        }
        entries = [:]
        order = []
        isRunning = false
    }

    func currentStates() -> [TrackedWindowState] {
        order.compactMap { id in
            entries[id].map { TrackedWindowState(window: $0.window, isLocked: $0.isLocked) }
        }
    }

    private func track(_ window: VisibleWindow, isLocked: Bool) {
        let id = nextID
        nextID += 1
        let session = generation

        let overlay = makeOverlay(window, isLocked)
        overlay.onLockToggled = { [weak self] locked in
            guard let self, session == generation else { return }
            entries[id]?.isLocked = locked
        }
        overlay.show()
        let observation = changeObserver.observe(
            window: window.element,
            processIdentifier: window.processIdentifier,
            onChange: { [weak self] in
                guard let self, session == generation else { return }
                refresh(id)
                scheduleCoalescedRecompute()
            },
            onDestroyed: { [weak self] in
                guard let self, session == generation else { return }
                remove(id)
            }
        )
        entries[id] = Entry(window: window, isLocked: isLocked, overlay: overlay, observation: observation)
        order.append(id)
    }

    /// AX move/resize notifications can fire many times per second during a drag.
    /// The window's own frame is refreshed immediately, but the stack read and
    /// occlusion pass are shared work, so a burst collapses into one recompute.
    private func scheduleCoalescedRecompute() {
        guard coalescedRecomputeHandle == nil else { return }
        let session = generation
        coalescedRecomputeHandle = scheduler.schedule(after: recomputeCoalesceInterval) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, session == self.generation else { return }
                self.coalescedRecomputeHandle = nil
                self.recomputeRegions()
            }
        }
    }

    private func schedulePoll() {
        let session = generation
        pollHandle = scheduler.schedule(after: pollInterval) { [weak self] in
            // The scheduler contract is main-queue delivery.
            MainActor.assumeIsolated { self?.pollTick(session) }
        }
    }

    /// Switching apps changes which window is active without moving anything,
    /// so neither the poll nor an AX change would pick it up promptly.
    private func observeActivation() {
        let session = generation
        activationObserver = activationNotificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, session == self.generation else { return }
                self.recomputeRegions()
            }
        }
    }

    private func pollTick(_ session: Int) {
        guard session == generation else { return }
        for id in order {
            refresh(id)
        }
        recomputeRegions()
        schedulePoll()
    }

    private func refresh(_ id: Int) {
        guard let entry = entries[id] else { return }
        guard let properties = propertiesReader.properties(of: entry.window.element), !properties.isMinimized else {
            remove(id)
            return
        }
        guard properties.frame != entry.window.frame else { return }
        entry.overlay.update(windowFrame: properties.frame)
        entries[id]?.window = VisibleWindow(
            bundleIdentifier: entry.window.bundleIdentifier,
            processIdentifier: entry.window.processIdentifier,
            title: entry.window.title,
            frame: properties.frame,
            element: entry.window.element
        )
    }

    /// One stack read serves every tracked window, since the stack is a global snapshot.
    private func recomputeRegions() {
        guard isRunning else { return }
        // Whatever this pass computes supersedes a coalesced one still waiting.
        coalescedRecomputeHandle?.cancel()
        coalescedRecomputeHandle = nil
        let live = order.compactMap { id in entries[id].map { (id, $0) } }
        let targets = live.map { (processIdentifier: $0.1.window.processIdentifier, frame: $0.1.window.frame) }
        let stack = stackReader.frontToBackStack()
        let regions = OcclusionCalculator.visibleRegions(
            targets: targets, stack: stack, ownProcessIdentifier: ownProcessIdentifier
        )
        let front = OcclusionCalculator.frontmostTargetIndex(
            targets: targets, stack: stack, ownProcessIdentifier: ownProcessIdentifier
        )
        for (offset, (item, region)) in zip(live, regions).enumerated() {
            item.1.overlay.applyVisibleRegion(region)
            item.1.overlay.setActive(offset == front)
        }
    }

    private func remove(_ id: Int) {
        guard let entry = entries.removeValue(forKey: id) else { return }
        order.removeAll { $0 == id }
        teardown(entry)
    }

    private func teardown(_ entry: Entry) {
        entry.observation?.invalidate()
        entry.overlay.close()
    }
}
