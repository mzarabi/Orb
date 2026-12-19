import SwiftUI

struct SettingsItem: Hashable {
    let tab: SettingsTab
    let section: String
    let title: String
    var subtitle: String?
    var keywords = ""

    func matches(_ query: String) -> Bool {
        SettingsSearch.matches(query, in: [section, title, subtitle ?? "", keywords])
    }
}

enum SettingsSearch {
    /// Every word you typed has to start a word in the text, so "temp" finds "Temperature".
    static func matches(_ query: String, in fields: [String]) -> Bool {
        let wanted = words(query)
        guard !wanted.isEmpty else { return true }
        let available = fields.flatMap(words)
        return wanted.allSatisfy { word in available.contains { $0.hasPrefix(word) } }
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }
}

extension ContainerValues {
    @Entry var settingsItem: SettingsItem?
}

extension EnvironmentValues {
    @Entry var settingsQuery = ""
}

extension SettingsTab {
    func matches(_ query: String) -> Bool {
        titleMatches(query)
            || SettingsSearch.matches(query, in: [keywords])
            || SettingsItem.all.contains { $0.tab == self && $0.matches(query) }
    }

    func titleMatches(_ query: String) -> Bool {
        SettingsSearch.matches(query, in: [title])
    }
}

extension SettingsItem {
    static let launchAtLogin = SettingsItem(
        tab: .general, section: "Startup", title: "Open at login", keywords: "launch startup login item")

    static let displayMode = SettingsItem(
        tab: .menuBar, section: "Menu bar", title: "Show",
        subtitle: "The orb fills up as your CPU gets busier, and turns orange or red when something needs your attention.",
        keywords: "orb only number graph sparkline display mode icon")
    static let metric = SettingsItem(
        tab: .menuBar, section: "Menu bar", title: "Metric",
        subtitle: "What the number or graph next to the orb shows.",
        keywords: "cpu memory temperature network")
    static let updateSpeed = SettingsItem(
        tab: .menuBar, section: "Updates", title: "Update speed",
        subtitle: "How often the menu bar updates. With the popover open, it's always once a second.",
        keywords: "relaxed normal live interval refresh rate seconds battery")

    static let networkUnit = SettingsItem(
        tab: .menuBar, section: "Network", title: "Units",
        subtitle: "How network speeds are shown, in the menu bar and in the popover.",
        keywords: "bytes bits megabits mbps speed download upload")

    static let alertsCPU = SettingsItem(
        tab: .menuBar, section: "Alerts", title: "Busy CPU",
        subtitle: "Turn the orb orange when the CPU stays busy for ten seconds.",
        keywords: "processor warning notify attention")
    static let cpuSensitivity = SettingsItem(
        tab: .menuBar, section: "Alerts", title: "CPU sensitivity",
        subtitle: "How busy the CPU has to stay before the orb reacts.",
        keywords: "threshold percent load")
    static let alertsMemory = SettingsItem(
        tab: .menuBar, section: "Alerts", title: "Memory pressure",
        subtitle: "Turn the orb orange or red when the system is short on memory.",
        keywords: "ram warning notify attention")
    static let alertsThermal = SettingsItem(
        tab: .menuBar, section: "Alerts", title: "Running hot",
        subtitle: "Turn the orb orange or red when the Mac is getting too hot.",
        keywords: "temperature thermal heat warning notify attention")

    static let appCount = SettingsItem(
        tab: .general, section: "Popover", title: "Apps listed",
        subtitle: "How many apps the CPU and Memory pages list.",
        keywords: "processes top using most number")

    static let accent = SettingsItem(
        tab: .appearance, section: "Colors", title: "Accent color",
        subtitle: "The color of the rings, bars and graphs in the popover. The menu bar icon stays monochrome.",
        keywords: "color theme blue purple pink green graphite tint")
    static let alertPalette = SettingsItem(
        tab: .appearance, section: "Colors", title: "Alert colors",
        subtitle: "The colors the orb takes on when something needs your attention. A short label always says what.",
        keywords: "color warning critical orange red yellow magenta contrast color blind accessibility")
    static let popoverBackground = SettingsItem(
        tab: .appearance, section: "Popover", title: "Background",
        keywords: "glass clear frosted blur solid opaque transparent material")

    static let glassTint = SettingsItem(
        tab: .appearance, section: "Popover", title: "Glass tint",
        subtitle: "Dims the clear glass so text is easier to read.",
        keywords: "tint scrim dim contrast readable transparency")

    static let all: [SettingsItem] = [accent, glassTint, alertPalette, popoverBackground,
        launchAtLogin, displayMode, metric, updateSpeed, networkUnit,
        alertsCPU, cpuSensitivity, alertsMemory, alertsThermal, appCount,
    ]
}
