import AppKit
import SwiftUI

/// A sidebar Settings window, managed from AppKit so it can be opened from the popover or by
/// launching Vial again from Finder.
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let navigation = SettingsNavigation()
    /// Called with `true` when Settings opens and `false` when it closes.
    var onVisibilityChange: (Bool) -> Void = { _ in }

    init(preferences: Preferences) {
        let host = NSHostingController(rootView: SettingsRootView(preferences: preferences, navigation: navigation))
        host.sizingOptions = []
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titleVisibility = .visible
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.setContentSize(NSSize(width: 760, height: 480))
        window.contentMinSize = NSSize(width: 660, height: 400)
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("VialSettings")
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    func show(tab: SettingsTab? = nil, avoiding: NSRect? = nil) {
        if let tab { navigation.selection = tab }
        guard let window else { return }
        if !window.isVisible { window.center() }
        if let avoiding, window.frame.intersects(avoiding) { moveBeside(avoiding, window: window) }
        showWindow(nil)
        NSApp.activate()
        onVisibilityChange(true)
    }

    /// Puts the window to the left of `rect` (or to the right, if there's no room), level with
    /// its top, so the popover stays visible next to it.
    private func moveBeside(_ rect: NSRect, window: NSWindow) {
        let gap: CGFloat = 16
        let visible = (NSScreen.screens.first { $0.frame.intersects(rect) } ?? NSScreen.main)?.visibleFrame ?? .zero
        var origin = NSPoint(x: rect.minX - gap - window.frame.width, y: rect.maxY - window.frame.height)
        if origin.x < visible.minX { origin.x = min(rect.maxX + gap, visible.maxX - window.frame.width) }
        origin.y = max(origin.y, visible.minY)
        window.setFrameOrigin(origin)
    }

    func windowWillClose(_ notification: Notification) {
        onVisibilityChange(false)
    }
}
