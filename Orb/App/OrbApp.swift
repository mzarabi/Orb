import SwiftUI

@main
struct OrbApp: App {
    var body: some Scene {
        MenuBarExtra {
            PopoverView()
        } label: {
            Image(systemName: "circle.bottomhalf.filled")
        }
        .menuBarExtraStyle(.window)

        Settings {
            Text("Settings")
                .padding(40)
        }
    }
}

private struct PopoverView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Orb")
                .font(.headline)
            Text("Nothing to show yet.")
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                SettingsLink { Image(systemName: "gearshape") }
                Button("Quit", systemImage: "power") { NSApp.terminate(nil) }
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
        }
        .padding(16)
        .frame(width: 300)
    }
}
