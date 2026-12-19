import SwiftUI

struct MenuBarSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Menu bar") {
                SettingsRow(.displayMode) {
                    Picker("", selection: $preferences.displayMode) {
                        ForEach(DisplayMode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.metric) {
                    Picker("", selection: $preferences.metric) {
                        ForEach(MetricKind.menuBarCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                .settingsEnabled(preferences.displayMode != .glyph)
            }

            SettingsSection(title: "Network") {
                SettingsRow(.networkUnit) {
                    Picker("", selection: $preferences.networkUnit) {
                        ForEach(NetworkUnit.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }

            SettingsSection(title: "Alerts") {
                SettingsRow(.alertsCPU) { SettingsSwitch(isOn: $preferences.alertsCPU) }
                SettingsRow(.cpuSensitivity) {
                    Picker("", selection: $preferences.cpuSensitivity) {
                        ForEach(CPUSensitivity.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                .settingsEnabled(preferences.alertsCPU)
                SettingsRow(.alertsMemory) { SettingsSwitch(isOn: $preferences.alertsMemory) }
                SettingsRow(.alertsThermal) { SettingsSwitch(isOn: $preferences.alertsThermal) }
            }

            SettingsSection(title: "Updates") {
                SettingsRow(.updateSpeed) {
                    Picker("", selection: $preferences.speed) {
                        ForEach(UpdateSpeed.allCases) { Text($0.menuTitle).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
        }
    }
}

extension UpdateSpeed {
    var menuTitle: String {
        switch self {
        case .relaxed: "Relaxed · every 5 s"
        case .normal: "Normal · every 2 s"
        case .live: "Live · every second"
        }
    }
}
