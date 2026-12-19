import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Colors") {
                SettingsRow(.accent) {
                    Picker("", selection: $preferences.accent) {
                        ForEach(AccentChoice.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.alertPalette) {
                    Picker("", selection: $preferences.alertPalette) {
                        ForEach(AlertPalette.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }

            SettingsSection(title: "Popover") {
                SettingsRow(.popoverBackground) {
                    Picker("", selection: $preferences.popoverBackground) {
                        ForEach(PopoverBackground.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.popoverDensity) {
                    Picker("", selection: $preferences.popoverDensity) {
                        ForEach(PopoverDensity.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
        }
    }
}
