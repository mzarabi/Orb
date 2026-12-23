import AppKit

/// The borderless window under the menu bar item. It's transparent: the SwiftUI view inside
/// draws the glass card, so the card can change height smoothly without the window resizing
/// on every frame, which looks jittery.
final class VialPanel: NSPanel {
    var onCancel: () -> Void = {}

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        // The glass draws its own edge and shadow.
        hasShadow = false
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        isMovable = false
    }

    override var canBecomeKey: Bool { true }

    /// Esc closes it, like a popover.
    override func cancelOperation(_ sender: Any?) {
        onCancel()
    }
}
