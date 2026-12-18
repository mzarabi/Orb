import AppKit

final class AppModel {
    let preferences = Preferences()
    let store = MetricsStore()
    let sampler: Sampler
    private var statusItem: StatusItemController?
    private lazy var settingsWindow = SettingsWindowController(preferences: preferences)

    init() {
        sampler = Sampler(store: store, preferences: preferences)
    }

    func start() {
        statusItem = StatusItemController(model: self)
        sampler.start()
    }

    func showSettings() {
        settingsWindow.show()
    }
}
