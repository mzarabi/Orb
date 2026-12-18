import AppKit
import SwiftUI

/// The Settings window, managed from AppKit so the popover can open it.
final class SettingsWindowController: NSWindowController {
    init(preferences: Preferences) {
        let host = NSHostingController(rootView: SettingsView(preferences: preferences))
        host.sizingOptions = .preferredContentSize
        let window = NSWindow(contentViewController: host)
        window.title = "Orb Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func show() {
        guard let window else { return }
        if !window.isVisible { window.center() }
        showWindow(nil)
        NSApp.activate()
    }
}
