import os
import ServiceManagement
import SwiftUI

/// The whole of Orb's settings, on one pane.
struct SettingsView: View {
    @Bindable var preferences: Preferences
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section {
                Picker("Show", selection: $preferences.displayMode) {
                    ForEach(DisplayMode.allCases) { Text($0.title).tag($0) }
                }
                Picker("Metric", selection: $preferences.metric) {
                    ForEach(MetricKind.menuBarCases) { Text($0.title).tag($0) }
                }
                .disabled(preferences.displayMode == .glyph)
            } header: {
                Text("Menu bar")
            } footer: {
                Text("The orb fills up as your CPU gets busier, and turns orange or red when something needs your attention.")
                    .foregroundStyle(.secondary)
            }

            Section {
                Picker("Update speed", selection: $preferences.speed) {
                    ForEach(UpdateSpeed.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("How often the menu bar updates. With the popover open, it's always once a second.")
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                if let loginError {
                    Text(loginError).font(.callout).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            Logger().error("Open at login failed: \(error.localizedDescription)")
            loginError = "Couldn't change this: \(error.localizedDescription)"
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
