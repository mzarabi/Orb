import SwiftUI

@main
struct VialApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // The menu bar item, popover and Settings window are managed from AppKit (see AppModel).
        Settings { EmptyView() }
    }
}
