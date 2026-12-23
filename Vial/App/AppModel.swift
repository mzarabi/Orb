import AppKit

final class AppModel {
    let preferences = Preferences()
    let store = MetricsStore()
    let sampler: Sampler
    private var statusItem: StatusItemController?
    private var settings: SettingsWindowController?
    private var settingsOpen = false
    /// Set by the menu bar item: opens Settings beside the popover and keeps the popover open.
    var openSettingsFromPopover: () -> Void = {}
    /// Called when the Settings window closes.
    var onSettingsClose: () -> Void = {}

    var settingsWindow: NSWindow? { settings?.window }

    init() {
        sampler = Sampler(store: store, preferences: preferences)
        syncStore()
    }

    /// Copies the settings the store needs, and again whenever one of them changes.
    private func syncStore() {
        withObservationTracking {
            store.networkUnit = preferences.networkUnit
            store.attentionConfig = preferences.attentionConfig
            store.appCount = preferences.appCount
            store.accent = preferences.accent
            store.alertPalette = preferences.alertPalette
        } onChange: { [weak self] in
            Task { @MainActor in self?.syncStore() }
        }
    }

    func start() {
        statusItem = StatusItemController(model: self)
        sampler.start()
    }

    /// `avoiding` is a rect on screen (the popover's card) the window should not cover.
    func showSettings(tab: SettingsTab? = nil, avoiding: NSRect? = nil) {
        let controller = settings ?? makeSettings()
        settings = controller
        controller.show(tab: tab, avoiding: avoiding)
    }

    private func makeSettings() -> SettingsWindowController {
        let controller = SettingsWindowController(preferences: preferences)
        controller.onVisibilityChange = { [weak self] open in
            guard let self else { return }
            settingsOpen = open
            applyDockVisibility()
            guard !open else { return }
            onSettingsClose()
            // Let the window finish closing first. It may have been reopened by then.
            DispatchQueue.main.async { [weak self] in
                guard let self, !settingsOpen else { return }
                settings?.window?.contentViewController = nil
                settings = nil
            }
        }
        return controller
    }

    /// Vial lives in the menu bar, but shows a Dock icon while Settings is open, like a normal
    /// window, so it can be found with ⌘Tab.
    private func applyDockVisibility() {
        let policy: NSApplication.ActivationPolicy = settingsOpen ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }
        NSApp.setActivationPolicy(policy)
        // Switching policy deactivates the app and hides the window; bring it back.
        if settingsOpen {
            NSApp.activate()
            settings?.window?.makeKeyAndOrderFront(nil)
        }
    }
}
