import AppKit
import SwiftUI

/// The menu bar item and its popover. AppKit rather than `MenuBarExtra`, because a
/// `MenuBarExtra` label can't draw a custom shape or keep a fixed width, and it doesn't say
/// when its window opens and closes.
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let model: AppModel
    private var lastState: MenuBarState?

    init(model: AppModel) {
        self.model = model
        super.init()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        if let button = item.button {
            button.target = self
            button.action = #selector(toggle)
            button.imagePosition = .imageOnly
            button.setAccessibilityLabel("Orb")
        }
        render()
    }

    private func render() {
        let (state, spokenValue) = withObservationTracking {
            (MenuBarState(store: model.store, preferences: model.preferences), Self.spokenValue(model.store))
        } onChange: { [weak self] in
            Task { @MainActor in self?.render() }
        }
        item.button?.setAccessibilityValue(spokenValue)
        guard state != lastState else { return }
        lastState = state
        let image = MenuBarImage.image(for: state)
        // A fixed length (rather than variableLength) stops AppKit re-laying out the menu bar
        // item on every update; it only changes when the display mode does.
        let length = image.size.width + 10
        if item.length != length { item.length = length }
        item.button?.image = image
    }

    /// What VoiceOver reads for the item, whatever the display mode shows.
    private static func spokenValue(_ store: MetricsStore) -> String {
        let cpu = store.smoothedCPU.map { "CPU \(Format.percent($0))" } ?? ""
        guard let attention = store.attention else { return cpu }
        let reason = switch attention.reason {
        case .cpu: "CPU is busy"
        case .memory: "memory is under pressure"
        case .thermal: "your Mac is running hot"
        }
        return "\(cpu), needs attention: \(reason)"
    }

    @objc private func toggle() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        guard let button = item.button else { return }
        // Built on each open and dropped on close, so a closed popover costs nothing.
        let host = NSHostingController(rootView: PopoverView(model: model))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func popoverWillShow(_ notification: Notification) {
        model.sampler.popoverOpen = true
    }

    func popoverDidClose(_ notification: Notification) {
        model.sampler.popoverOpen = false
        model.sampler.page = nil
        popover.contentViewController = nil
    }
}
