import AppKit
import SwiftUI

/// The menu bar item and its panel. AppKit rather than `MenuBarExtra`, because a
/// `MenuBarExtra` label can't draw a custom shape or keep a fixed width, and it doesn't say
/// when its window opens and closes.
final class StatusItemController: NSObject {
    /// Room around the card for its shadow.
    private static let margin: CGFloat = 24
    /// Space between the menu bar and the card.
    private static let gap: CGFloat = 5

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let model: AppModel
    private var lastState: MenuBarState?
    private let tubes = TubeDriver()
    private var panel: VialPanel?
    private var anchor: NSRect = .zero
    private var resignObserver: NSObjectProtocol?
    private var deactivateObserver: NSObjectProtocol?
    private var outsideClickMonitor: Any?
    private var closedAt: ContinuousClock.Instant?
    private var shrink: DispatchWorkItem?

    init(model: AppModel) {
        self.model = model
        super.init()
        if let button = item.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
            button.setAccessibilityLabel("Vial")
        }
        tubes.onFrame = { [weak self] motion in
            guard let self, let state = lastState else { return }
            show(state, motion: motion)
        }
        model.openSettingsFromPopover = { [weak self] in self?.openSettingsBesidePopover() }
        model.onSettingsClose = { [weak self] in self?.close() }
        render()
    }

    /// Opens Settings next to the card, and leaves the card open so changes show as they're made.
    private func openSettingsBesidePopover() {
        var card: NSRect?
        if let frame = panel?.frame {
            card = NSRect(x: frame.minX + Self.margin, y: frame.minY + Self.margin,
                          width: frame.width - Self.margin * 2, height: frame.height - Self.margin)
        }
        model.showSettings(avoiding: card)
    }

    private func render() {
        let (state, spokenValue) = withObservationTracking {
            (MenuBarState(store: model.store), Self.spokenValue(model.store))
        } onChange: { [weak self] in
            Task { @MainActor in self?.render() }
        }
        item.button?.setAccessibilityValue(spokenValue)
        guard state != lastState else { return }
        lastState = state
        // The tubes glide when a level changes, except with Reduce Motion.
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            tubes.show(cpu: state.cpuLevel, memory: state.memoryLevel)
            return
        }
        tubes.stop()
        show(state)
    }

    private func show(_ state: MenuBarState, motion: TubeMotion? = nil) {
        let image = MenuBarImage.image(for: state, motion: motion)
        // A fixed length (rather than variableLength) stops AppKit re-laying out the menu bar
        // item on every update. The tubes are wide enough on their own, so they get little room
        // around them.
        let length = image.size.width + 4
        if item.length != length { item.length = length }
        item.button?.image = image
    }

    /// What VoiceOver reads for the item.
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

    /// A left click toggles the panel; a right click (or Control-click) shows the menu.
    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            toggle()
        }
    }

    private func showMenu() {
        guard let button = item.button else { return }
        self.close()
        let menu = NSMenu()
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Vial", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        button.highlight(true)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 5), in: button)
        button.highlight(false)
    }

    @objc private func openSettings() {
        model.showSettings()
    }

    private func toggle() {
        if panel != nil {
            self.close()
            return
        }
        // The click on the item that made the panel lose focus already closed it.
        if let closedAt, ContinuousClock.now - closedAt < .milliseconds(300) { return }
        open()
    }

    // MARK: Panel

    private func open() {
        guard let button = item.button, let buttonWindow = button.window else { return }
        anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let panel = VialPanel()
        panel.onCancel = { [weak self] in self?.close() }
        // Built on each open and dropped on close, so a closed panel costs nothing.
        let root = PopoverView(model: model) { [weak self] height in self?.fit(cardHeight: height) }
            .padding([.horizontal, .bottom], Self.margin)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        panel.contentView = host
        self.panel = panel
        // Lay the page out once, so it reports its height and the window opens at that size.
        panel.setFrame(frame(height: 1000), display: false)
        host.layoutSubtreeIfNeeded()

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            // Settings opened from the card takes focus without closing it. Anything else that
            // takes focus (another window, the desktop) does close it.
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, let open = self.panel, !open.isKeyWindow else { return }
                    if let settings = self.model.settingsWindow, settings.isKeyWindow, settings.isVisible { return }
                    self.close()
                }
            }
        }
        deactivateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // Switching the Dock icon on for Settings briefly deactivates the app, so look again
            // once it has settled.
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { if !NSApp.isActive { self?.close() } }
            }
        }
        // With Settings open the card isn't key, so a click elsewhere may not move focus off it.
        // A global monitor only sees clicks in other apps and on the desktop, never in Settings.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                // A click on our own menu bar item is left to `toggle`.
                guard let self, !self.anchor.contains(NSEvent.mouseLocation) else { return }
                self.close()
            }
        }
        model.sampler.popoverOpen = true
        button.highlight(true)
        NSApp.activate()
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        }
    }

    private func close() {
        guard let panel else { return }
        self.panel = nil
        closedAt = .now
        shrink?.cancel()
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        if let deactivateObserver { NotificationCenter.default.removeObserver(deactivateObserver) }
        deactivateObserver = nil
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        outsideClickMonitor = nil
        item.button?.highlight(false)
        model.sampler.popoverOpen = false
        model.sampler.page = nil
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 0
        } completionHandler: {
            panel.orderOut(nil)
            panel.contentView = nil
        }
    }

    /// Makes room for the card. The window is transparent, so it grows at once, before the
    /// card does, and shrinks only once the card has finished shrinking. Nobody sees either.
    private func fit(cardHeight: CGFloat) {
        guard let panel else { return }
        let height = cardHeight + Self.margin
        shrink?.cancel()
        if height >= panel.frame.height {
            panel.setFrame(frame(height: height), display: true)
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self, let panel = self.panel else { return }
            panel.setFrame(frame(height: height), display: true)
        }
        shrink = work
        DispatchQueue.main.asyncAfter(deadline: .now() + PopoverView.pageSpring.settlingDuration + 0.1, execute: work)
    }

    /// Centered under the menu bar item, kept on screen, with its top just under the menu bar.
    private func frame(height: CGFloat) -> NSRect {
        let width = PopoverView.width + Self.margin * 2
        var x = anchor.midX - width / 2
        if let visible = (item.button?.window?.screen ?? NSScreen.main)?.visibleFrame {
            x = min(max(x, visible.minX - Self.margin + 8), visible.maxX - width + Self.margin - 8)
        }
        let top = anchor.minY - Self.gap
        return NSRect(x: x, y: top - height, width: width, height: height)
    }
}
