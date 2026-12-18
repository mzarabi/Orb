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

    var popoverOpen = false { didSet { if popoverOpen != oldValue { restart() } } }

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
        withObservationTracking { _ = (preferences.speed, preferences.metric) } onChange: { [weak self] in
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
        ReadingNeeds(temperature: popoverOpen || preferences.metric == .temperature, disk: popoverOpen,
                     temperatureMaxAge: popoverOpen ? .seconds(2) : .seconds(6))
    }

    private func tick() async {
        let snapshot = await reader.sample(needs)
        guard !Task.isCancelled else { return }
        lastSample = .now
        store.apply(snapshot)
    }
}
