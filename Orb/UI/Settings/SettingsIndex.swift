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

    static let all: [SettingsItem] = [launchAtLogin, displayMode, metric, updateSpeed]
}
