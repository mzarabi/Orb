import AppKit
import Observation
import SwiftUI

enum DisplayMode: String, CaseIterable, Identifiable {
    case glyph, number, spark
    var id: Self { self }
    var title: String {
        switch self {
        case .glyph: "Orb only"
        case .number: "Orb and number"
        case .spark: "Orb and graph"
        }
    }
}

enum MetricKind: String, CaseIterable, Identifiable {
    case cpu, memory, temperature, network, disk
    var id: Self { self }
    var title: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "Memory"
        case .temperature: "Temperature"
        case .network: "Network"
        case .disk: "Disk"
        }
    }

    /// The metrics that can be shown next to the orb. Free disk space barely changes, so it
    /// isn't one of them.
    static let menuBarCases: [MetricKind] = [.cpu, .memory, .temperature, .network]
}

enum UpdateSpeed: String, CaseIterable, Identifiable {
    case relaxed, normal, live
    var id: Self { self }
    var title: String {
        switch self {
        case .relaxed: "Relaxed"
        case .normal: "Normal"
        case .live: "Live"
        }
    }

    /// How often to sample while the popover is closed. It's always 1 s while it's open.
    var interval: Duration {
        switch self {
        case .relaxed: .seconds(5)
        case .normal: .seconds(2)
        case .live: .seconds(1)
        }
    }
}

enum NetworkUnit: String, CaseIterable, Identifiable {
    case bytes, bits
    var id: Self { self }
    var title: String {
        switch self {
        case .bytes: "Bytes per second (MB/s)"
        case .bits: "Bits per second (Mb/s)"
        }
    }
}

/// How busy the CPU has to stay before the orb asks for attention.
enum CPUSensitivity: String, CaseIterable, Identifiable {
    case relaxed, normal, sensitive
    var id: Self { self }
    var title: String {
        switch self {
        case .relaxed: "Relaxed · above 95%"
        case .normal: "Normal · above 85%"
        case .sensitive: "Sensitive · above 75%"
        }
    }

    var threshold: Double {
        switch self {
        case .relaxed: 0.95
        case .normal: 0.85
        case .sensitive: 0.75
        }
    }
}

enum AccentChoice: String, CaseIterable, Identifiable {
    case system, blue, purple, pink, green, graphite
    var id: Self { self }
    var title: String { self == .system ? "System" : rawValue.capitalized }

    var color: Color {
        switch self {
        case .system: .accentColor
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .green: .green
        case .graphite: .gray
        }
    }
}

/// The two colors the orb uses when something needs attention.
enum AlertPalette: String, CaseIterable, Identifiable {
    case standard, highContrast
    var id: Self { self }
    var title: String { self == .standard ? "Orange and red" : "Yellow and magenta" }

    var warning: Color { self == .standard ? .orange : .yellow }
    var critical: Color { self == .standard ? .red : .pink }
    var warningNS: NSColor { self == .standard ? .systemOrange : .systemYellow }
    var criticalNS: NSColor { self == .standard ? .systemRed : .systemPink }
}

enum PopoverBackground: String, CaseIterable, Identifiable {
    case glass, solid
    var id: Self { self }
    var title: String { self == .glass ? "Glass" : "Solid" }
}

enum PopoverDensity: String, CaseIterable, Identifiable {
    case comfortable, compact
    var id: Self { self }
    var title: String { rawValue.capitalized }
    var padding: CGFloat { self == .comfortable ? 16 : 12 }
    var spacing: CGFloat { self == .comfortable ? 16 : 10 }
}

@Observable
final class Preferences {
    private let defaults: UserDefaults

    var displayMode: DisplayMode { didSet { defaults.set(displayMode.rawValue, forKey: "displayMode") } }
    var metric: MetricKind { didSet { defaults.set(metric.rawValue, forKey: "metric") } }
    var speed: UpdateSpeed { didSet { defaults.set(speed.rawValue, forKey: "speed") } }
    var networkUnit: NetworkUnit { didSet { defaults.set(networkUnit.rawValue, forKey: "networkUnit") } }
    var cpuSensitivity: CPUSensitivity { didSet { defaults.set(cpuSensitivity.rawValue, forKey: "cpuSensitivity") } }
    var alertsCPU: Bool { didSet { defaults.set(alertsCPU, forKey: "alertsCPU") } }
    var alertsMemory: Bool { didSet { defaults.set(alertsMemory, forKey: "alertsMemory") } }
    var alertsThermal: Bool { didSet { defaults.set(alertsThermal, forKey: "alertsThermal") } }
    /// How many apps the CPU and Memory pages list.
    var appCount: Int { didSet { defaults.set(appCount, forKey: "appCount") } }

    var accent: AccentChoice { didSet { defaults.set(accent.rawValue, forKey: "accent") } }
    var alertPalette: AlertPalette { didSet { defaults.set(alertPalette.rawValue, forKey: "alertPalette") } }
    var popoverBackground: PopoverBackground { didSet { defaults.set(popoverBackground.rawValue, forKey: "popoverBackground") } }
    var popoverDensity: PopoverDensity { didSet { defaults.set(popoverDensity.rawValue, forKey: "popoverDensity") } }

    static let appCounts = [3, 5, 10]

    var attentionConfig: AttentionConfig {
        AttentionConfig(cpuEnter: cpuSensitivity.threshold, cpu: alertsCPU, memory: alertsMemory, thermal: alertsThermal)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        displayMode = defaults.string(forKey: "displayMode").flatMap(DisplayMode.init) ?? .glyph
        metric = defaults.string(forKey: "metric").flatMap(MetricKind.init).flatMap { MetricKind.menuBarCases.contains($0) ? $0 : nil } ?? .cpu
        speed = defaults.string(forKey: "speed").flatMap(UpdateSpeed.init) ?? .normal
        networkUnit = defaults.string(forKey: "networkUnit").flatMap(NetworkUnit.init) ?? .bytes
        cpuSensitivity = defaults.string(forKey: "cpuSensitivity").flatMap(CPUSensitivity.init) ?? .normal
        alertsCPU = defaults.object(forKey: "alertsCPU") as? Bool ?? true
        alertsMemory = defaults.object(forKey: "alertsMemory") as? Bool ?? true
        alertsThermal = defaults.object(forKey: "alertsThermal") as? Bool ?? true
        accent = defaults.string(forKey: "accent").flatMap(AccentChoice.init) ?? .system
        alertPalette = defaults.string(forKey: "alertPalette").flatMap(AlertPalette.init) ?? .standard
        popoverBackground = defaults.string(forKey: "popoverBackground").flatMap(PopoverBackground.init) ?? .glass
        popoverDensity = defaults.string(forKey: "popoverDensity").flatMap(PopoverDensity.init) ?? .comfortable
        let count = defaults.integer(forKey: "appCount")
        appCount = Self.appCounts.contains(count) ? count : 5
    }
}
