import AppKit
import os

/// The single clock behind every reading. It samples slowly while only the menu bar is
/// visible, once a second while the popover is open, and not at all while the displays sleep.
final class Sampler {
    private let reader = SystemReader()
    private let store: MetricsStore
    private let preferences: Preferences
    private var task: Task<Void, Never>?
    private var lastSample: ContinuousClock.Instant?
    private var displaysAsleep = false

    /// While the popover is open it lists processes for the CPU and Memory towers, which costs a
    /// `ps` run every 2 s, so it's only done then.
    var popoverOpen = false {
        didSet {
            guard popoverOpen != oldValue else { return }
            if !popoverOpen { store.processes = nil }
            restart()
            refreshProcesses()
        }
    }

    private var processTask: Task<Void, Never>?
    private var lastProcessRead: ContinuousClock.Instant?
    private var showsProcesses: Bool { popoverOpen }

    init(store: MetricsStore, preferences: Preferences) {
        self.store = store
        self.preferences = preferences
    }

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.setDisplaysAsleep(true) }
        }
        center.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.setDisplaysAsleep(false) }
        }
        observeSpeed()
        restart()
    }

    private func setDisplaysAsleep(_ asleep: Bool) {
        displaysAsleep = asleep
        restart()
    }

    private func observeSpeed() {
        withObservationTracking { _ = preferences.speed } onChange: { [weak self] in
            Task { @MainActor in
                self?.restart()
                self?.observeSpeed()
            }
        }
    }

    private var interval: Duration {
        popoverOpen ? .seconds(1) : preferences.speed.interval
    }

    private func restart() {
        task?.cancel()
        task = nil
        guard !displaysAsleep else { return }
        let interval = interval
        task = Task { [weak self] in
            // Sample right away unless the last one was very recent: a tiny window makes CPU noisy.
            if let last = self?.lastSample, ContinuousClock.now - last < .milliseconds(500) {
                try? await Task.sleep(for: interval, tolerance: interval / 5)
            }
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(for: interval, tolerance: interval / 5)
            }
        }
    }

    /// Temperature and disk are only read when something on screen shows them.
    private var needs: ReadingNeeds {
        ReadingNeeds(temperature: popoverOpen, disk: popoverOpen,
                     temperatureMaxAge: popoverOpen ? .seconds(2) : .seconds(6))
    }

    private func tick() async {
        let snapshot = await reader.sample(needs)
        guard !Task.isCancelled else { return }
        lastSample = .now
        store.apply(snapshot)
        refreshProcesses()
    }

    /// Lists processes at most every 2 s, never two runs at once. With no list to show yet it
    /// reads at once, so a popover opened right after another one isn't left waiting.
    private func refreshProcesses() {
        guard showsProcesses, processTask == nil else { return }
        if store.processes != nil, let last = lastProcessRead, ContinuousClock.now - last < .milliseconds(1900) { return }
        lastProcessRead = .now
        processTask = Task { [weak self] in
            let entries = await ProcessReader.read()
            guard let self else { return }
            processTask = nil
            if entries == nil { lastProcessRead = nil }
            if showsProcesses, let entries { store.processes = entries }
        }
    }
}
